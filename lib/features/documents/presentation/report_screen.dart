import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../expenses/data/expense_repository.dart';
import '../../garage/data/vehicle_repository.dart';
import '../../garage/presentation/vehicle_photo.dart';
import '../../maintenance/data/maintenance_repository.dart';
import '../../maintenance/domain/maintenance_schedule.dart';
import '../../settings/data/settings_controller.dart';
import '../data/document_device.dart';
import '../data/document_repository.dart';
import 'document_labels.dart';
import 'documents_screen.dart';
import 'vehicle_report.dart';

/// Auswahl und Erstellung der Verkaufsmappe.
class ReportScreen extends ConsumerStatefulWidget {
  const ReportScreen({super.key, required this.vehicleId});
  final String vehicleId;

  @override
  ConsumerState<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends ConsumerState<ReportScreen> {
  ReportOptions _options = const ReportOptions();

  /// Vom Nutzer umgeschaltete Dokumente, sonst gilt die Vorauswahl.
  final Map<String, bool> _chosen = {};
  bool _busy = false;

  bool _isChosen(Document d) => _chosen[d.id] ?? d.kind.suggestedForSale;

  Future<void> _create(Vehicle vehicle, List<Document> documents) async {
    setState(() => _busy = true);
    final l = context.l;
    final fmt = ref.read(formattersProvider);
    final device = ref.read(documentDeviceProvider);
    final origin = shareOrigin(context);
    final id = vehicle.id;
    await guarded(context, () async {
      final store = ref.read(documentStoreProvider);
      final attachments = <ReportAttachment>[];
      final pdfs = <File>[];
      for (final d in documents) {
        final file = store.file(d.fileName);
        if (!_isChosen(d) || !await file.exists()) continue;
        attachments.add((
          document: d,
          image: d.isPdf ? null : await file.readAsBytes(),
        ));
        if (d.isPdf) pdfs.add(file);
      }
      final photo = vehicle.photoFile == null
          ? null
          : ref.read(photoStoreProvider).file(vehicle.photoFile!);
      final bytes = await VehicleReport(
        l: l,
        fmt: fmt,
        fonts: (
          regular: await rootBundle.load('assets/fonts/Barlow-Regular.ttf'),
          bold: await rootBundle.load('assets/fonts/Barlow-Bold.ttf'),
        ),
        now: ref.read(clockProvider)(),
        options: _options,
        vehicle: vehicle,
        photo: photo != null && await photo.exists()
            ? await photo.readAsBytes()
            : null,
        odometer: ref.read(odometerProvider(id)),
        inspectionDue: ref
            .read(vehicleTasksProvider(id))
            .where((t) => t.type == MaintenanceType.tuv)
            .firstOrNull
            ?.due
            .dueDate,
        readings: await ref.read(readingsProvider(id).future),
        records: await ref.read(maintenanceRecordsProvider(id).future),
        expenses: ref.read(vehicleExpensesProvider(id)),
        attachments: attachments,
      ).build();

      // Fester Name: Die nächste Mappe ersetzt die vorige.
      final report = File(
        p.join(Directory.systemTemp.path, 'autobuddy-verkaufsmappe.pdf'),
      );
      await report.writeAsBytes(bytes);
      final separate = await device.append(report, pdfs);
      if (separate.isEmpty && device.canPreview) {
        await device.preview(report, title: l.report);
        return;
      }
      if (separate.isNotEmpty && mounted) {
        showMessage(context, l.reportSeparate);
      }
      await shareFiles([report, ...separate], origin: origin);
    });
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final id = widget.vehicleId;
    final fmt = ref.watch(formattersProvider);
    final vehicle = ref.watch(vehicleByIdProvider(id)).value;
    final documents = ref.watch(documentsProvider(id)).value;
    // Hält die Daten bereit, die beim Erstellen nur noch gelesen werden.
    ref
      ..watch(odometerProvider(id))
      ..watch(vehicleTasksProvider(id))
      ..watch(maintenanceRecordsProvider(id))
      ..watch(vehicleExpensesProvider(id));
    if (vehicle == null || documents == null) {
      return AppScaffold(
        appBar: GlassAppBar(title: Text(l.report)),
        body: const SkeletonList(),
      );
    }

    Widget option(String label, bool value, ReportOptions Function(bool) set) =>
        SwitchListTile.adaptive(
          title: Text(label),
          value: value,
          onChanged: (v) => setState(() => _options = set(v)),
        );

    return AppScaffold(
      appBar: GlassAppBar(title: Text(l.report)),
      body: PageBody(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
            child: Text(l.reportBody),
          ),
          PanelGroup(
            children: [
              if (vehicle.photoFile != null)
                option(
                  l.vehiclePhoto,
                  _options.photo,
                  (v) => _options.copyWith(photo: v),
                ),
              option(
                l.reportIds,
                _options.ids,
                (v) => _options.copyWith(ids: v),
              ),
              option(
                l.reportCosts,
                _options.costs,
                (v) => _options.copyWith(costs: v),
              ),
              option(
                l.reportNotes,
                _options.notes,
                (v) => _options.copyWith(notes: v),
              ),
            ],
          ),
          if (documents.isNotEmpty) ...[
            SectionTitle(l.reportDocuments),
            PanelGroup(
              children: [
                for (final d in documents)
                  CheckboxListTile.adaptive(
                    title: Text(d.title),
                    subtitle: Text(
                      [
                        documentLabel(l, d.kind),
                        if (d.issuedAt case final at?) fmt.date(at),
                      ].join(' · '),
                    ),
                    value: _isChosen(d),
                    onChanged: (v) =>
                        setState(() => _chosen[d.id] = v ?? false),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: Text(l.reportPrivacy, style: context.text.bodySmall),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: FilledButton(
          onPressed: _busy ? null : () => _create(vehicle, documents),
          child: _busy
              ? const SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : Text(l.reportCreate),
        ),
      ),
    );
  }
}

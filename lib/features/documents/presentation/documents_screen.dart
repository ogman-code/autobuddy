import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../../core/database/app_database.dart';
import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/form_fields.dart';
import '../../settings/data/settings_controller.dart';
import '../data/document_device.dart';
import '../data/document_repository.dart';
import '../domain/document_types.dart';
import 'document_labels.dart';

/// Teilt Dateien. Das iPad braucht einen Ankerpunkt für das Menü.
Future<void> shareFiles(
  List<File> files, {
  List<String>? names,
  Rect? origin,
}) => SharePlus.instance.share(
  ShareParams(
    files: [for (final f in files) XFile(f.path)],
    fileNameOverrides: names,
    sharePositionOrigin: origin,
  ),
);

Rect? shareOrigin(BuildContext context) {
  final box = context.findRenderObject() as RenderBox?;
  return box == null ? null : box.localToGlobal(Offset.zero) & const Size(1, 1);
}

class DocumentsScreen extends ConsumerWidget {
  const DocumentsScreen({super.key, required this.vehicleId});
  final String vehicleId;

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final l = context.l;
    final device = ref.read(documentDeviceProvider);
    final source = await showModalBottomSheet<DocumentSource>(
      context: context,
      useRootNavigator: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final s in device.sources)
              ListTile(
                leading: IconBadge(switch (s) {
                  DocumentSource.scan => Icons.document_scanner_rounded,
                  DocumentSource.camera => Icons.photo_camera_rounded,
                  DocumentSource.gallery => Icons.photo_library_rounded,
                  DocumentSource.file => Icons.folder_open_rounded,
                }),
                title: Text(switch (s) {
                  DocumentSource.scan => l.documentScan,
                  DocumentSource.camera => l.photoCamera,
                  DocumentSource.gallery => l.photoGallery,
                  DocumentSource.file => l.documentFile,
                }),
                onTap: () => Navigator.pop(context, s),
              ),
          ],
        ),
      ),
    );
    if (source == null || !context.mounted) return;
    try {
      final file = await device.pick(source);
      if (file == null) return;
      await DocumentStore.check(file);
      if (!context.mounted) return;
      await context.push('/vehicle/$vehicleId/documents/new', extra: file);
    } on UnsupportedDocument {
      if (context.mounted) showMessage(context, l.documentUnsupported);
    } catch (_) {
      // Zugriff verweigert, keine Kamera oder Datei nicht lesbar.
      if (context.mounted) showMessage(context, l.errorGeneric);
    }
  }

  Future<void> _open(
    BuildContext context,
    WidgetRef ref,
    Document document,
  ) async {
    final file = ref.read(documentStoreProvider).file(document.fileName);
    final device = ref.read(documentDeviceProvider);
    final origin = shareOrigin(context);
    if (!file.existsSync()) {
      return showMessage(context, context.l.documentMissing);
    }
    await guarded(
      context,
      () => device.canPreview
          ? device.preview(file, title: document.title)
          : shareFiles([file], origin: origin),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final fmt = ref.watch(formattersProvider);
    final documents = ref.watch(documentsProvider(vehicleId));
    final list = documents.value ?? const <Document>[];

    return AppScaffold(
      appBar: GlassAppBar(
        title: Text(l.documents),
        actions: [
          BarButton(
            icon: Icons.add_rounded,
            primary: true,
            tooltip: l.addDocument,
            onPressed: () => _add(context, ref),
          ),
        ],
      ),
      body: documents.hasError
          ? ErrorState(
              onRetry: () => ref.invalidate(documentsProvider(vehicleId)),
            )
          : !documents.hasValue
          ? const SkeletonList()
          : PageBody(
              children: [
                // Die Mappe lohnt sich auch ohne Dokumente: Wartungen und
                // Kilometerverlauf stehen schon in der App.
                PanelGroup(
                  children: [
                    ListTile(
                      leading: const IconBadge(Icons.picture_as_pdf_rounded),
                      title: Text(l.report),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push('/vehicle/$vehicleId/report'),
                    ),
                  ],
                ),
                if (list.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 24),
                    child: EmptyState(
                      icon: Icons.folder_open_rounded,
                      title: l.documentsEmptyTitle,
                      body: l.documentsEmptyBody,
                      action: FilledButton(
                        onPressed: () => _add(context, ref),
                        child: Text(l.addDocument),
                      ),
                    ),
                  ),
                for (final c in DocumentCategory.values)
                  if (list.any((d) => d.kind == c)) ...[
                    SectionTitle(documentLabel(l, c)),
                    PanelGroup(
                      children: [
                        for (final d in list)
                          if (d.kind == c)
                            Builder(
                              builder: (context) => ListTile(
                                leading: IconBadge(documentIcon(c)),
                                title: Text(d.title),
                                subtitle: Text(
                                  [
                                    if (d.issuedAt case final at?) fmt.date(at),
                                    fileSize(fmt, d.sizeBytes),
                                  ].join(' · '),
                                ),
                                trailing: IconButton(
                                  icon: const Icon(
                                    Icons.edit_rounded,
                                    size: 20,
                                  ),
                                  tooltip: l.editDocument,
                                  onPressed: () => context.push(
                                    '/vehicle/$vehicleId/documents/${d.id}',
                                  ),
                                ),
                                onTap: () => _open(context, ref, d),
                              ),
                            ),
                      ],
                    ),
                  ],
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 16, 4, 0),
                  child: Text(l.documentsLocal, style: context.text.bodySmall),
                ),
              ],
            ),
    );
  }
}

String fileSize(Formatters fmt, int bytes) => bytes < 1000000
    ? '${(bytes / 1000).ceil()} KB'
    : '${fmt.decimal(bytes / 1000000)} MB';

/// Angaben zu einem neuen ([file]) oder abgelegten ([document]) Dokument.
class DocumentFormScreen extends ConsumerStatefulWidget {
  const DocumentFormScreen({
    super.key,
    required this.vehicleId,
    this.file,
    this.document,
  }) : assert((file == null) != (document == null));
  final String vehicleId;
  final File? file;
  final Document? document;

  @override
  ConsumerState<DocumentFormScreen> createState() => _DocumentFormState();
}

class _DocumentFormState extends ConsumerState<DocumentFormScreen> {
  late final _old = widget.document;
  late final _title = TextEditingController(text: _old?.title);
  late DocumentCategory _category = _old?.kind ?? DocumentCategory.invoice;
  late DateTime? _date = _old?.issuedAt?.toLocal();

  @override
  void dispose() {
    _title.dispose();
    // Scans und Auswahl liegen als Kopie im temporären Ordner.
    if (widget.file case final f?
        when p.isWithin(Directory.systemTemp.path, f.path)) {
      try {
        f.deleteSync();
      } on FileSystemException catch (_) {}
    }
    super.dispose();
  }

  Future<void> _save() async {
    final repo = ref.read(documentRepositoryProvider);
    final title = _title.value0 ?? documentLabel(context.l, _category);
    final ok = await guarded(
      context,
      () => _old == null
          ? repo.add(
              widget.file!,
              vehicleId: widget.vehicleId,
              category: _category,
              title: title,
              issuedAt: _date,
            )
          : repo.update(
              _old.id,
              category: _category,
              title: title,
              issuedAt: _date,
            ),
    );
    if (ok && mounted) context.pop();
  }

  Future<void> _delete() async {
    if (!await confirmDelete(context) || !mounted) return;
    final ok = await guarded(
      context,
      () => ref.read(documentRepositoryProvider).delete(_old!),
    );
    if (ok && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return FormPage(
      title: _old == null ? l.addDocument : l.editDocument,
      onSave: _save,
      onDelete: _old == null ? null : _delete,
      children: [
        ChoiceField(
          label: l.category,
          value: _category,
          options: DocumentCategory.values,
          labelOf: (c) => documentLabel(l, c),
          onChanged: (c) => setState(() => _category = c),
        ),
        fieldGap,
        AppTextField(
          controller: _title,
          label: l.taskTitle,
          // Leer gelassen gilt die Kategorie.
          helper: documentLabel(l, _category),
        ),
        fieldGap,
        DateField(
          label: l.date,
          value: _date,
          format: ref.watch(formattersProvider),
          last: DateTime.now(),
          onChanged: (d) => setState(() => _date = d),
        ),
      ],
    );
  }
}

import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../garage/data/vehicle_repository.dart';
import '../../garage/presentation/vehicle_image.dart';
import '../../garage/presentation/vehicle_photo.dart';
import '../../maintenance/data/maintenance_repository.dart';
import '../../maintenance/domain/maintenance_schedule.dart';
import '../../maintenance/presentation/maintenance_labels.dart';
import '../../mileage/presentation/odometer_sheet.dart';
import '../../settings/data/settings_controller.dart';

/// Kopf des Dashboards: Das Fahrzeug füllt den Hintergrund bis unter die
/// Statusleiste und läuft nach unten in die Seite aus.
class VehicleHero extends ConsumerWidget {
  const VehicleHero({super.key, required this.vehicle, required this.service});
  final Vehicle vehicle;
  final TaskWithDue? service;

  /// Auf dem Bild gilt in beiden Designs helle Schrift auf dunklem Verlauf.
  static const _onImage = Color(0xFFFFFFFF);

  Future<void> _changePhoto(BuildContext context, WidgetRef ref) async {
    final old = vehicle.photoFile;
    final picked = await choosePhoto(context, ref, canRemove: old != null);
    if (picked == null || !context.mounted) return;
    await guarded(context, () async {
      await ref
          .read(vehicleRepositoryProvider)
          .update(
            vehicle.id,
            VehiclesCompanion(photoFile: Value(picked.isEmpty ? null : picked)),
          );
      if (old != null) await ref.read(photoStoreProvider).delete(old);
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l = context.l;
    final screen = MediaQuery.sizeOf(context);
    final top = MediaQuery.paddingOf(context).top;
    final image = top + (screen.height * .42).clamp(230.0, 440.0);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: image,
            child: ExcludeSemantics(child: VehicleImage(vehicle: vehicle)),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            // Ein Pixel mehr gegen eine Haarlinie durch Rundung.
            height: image + 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xB3000000),
                    const Color(0x00000000),
                    c.background.withValues(alpha: 0),
                    c.background,
                  ],
                  stops: const [0, .4, .66, 1],
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, top + 12, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(minHeight: image - top - 72),
                  child: Align(
                    alignment: Alignment.topCenter,
                    heightFactor: 1,
                    child: _Title(vehicle: vehicle, color: _onImage),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0x99000000),
                      foregroundColor: _onImage,
                    ),
                    tooltip: l.vehiclePhoto,
                    icon: const Icon(Icons.add_a_photo_rounded, size: 20),
                    onPressed: () => _changePhoto(context, ref),
                  ),
                ),
                _Odometer(vehicleId: vehicle.id),
                if (service case final s?) _ServiceScale(service: s),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Title extends ConsumerWidget {
  const _Title({required this.vehicle, required this.color});
  final Vehicle vehicle;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(vehiclesProvider).value ?? const <Vehicle>[];
    final name = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            vehicle.displayName,
            style: context.text.headlineMedium!.copyWith(color: color),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (all.length > 1) Icon(Icons.expand_more_rounded, color: color),
      ],
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            heightFactor: 1,
            child: all.length < 2
                ? name
                : PopupMenuButton<String>(
                    tooltip: context.l.selectVehicle,
                    padding: EdgeInsets.zero,
                    onSelected: (id) =>
                        ref.read(settingsProvider.notifier).selectVehicle(id),
                    itemBuilder: (_) => [
                      for (final v in all)
                        CheckedPopupMenuItem(
                          value: v.id,
                          checked: v.id == vehicle.id,
                          child: Text(v.displayName),
                        ),
                    ],
                    child: name,
                  ),
          ),
        ),
        if (vehicle.plate case final plate?) ...[
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0x66000000),
              border: Border.all(color: color, width: 1.5),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              plate,
              style: AppTheme.figures.copyWith(fontSize: 18, color: color),
            ),
          ),
        ],
      ],
    );
  }
}

class _Odometer extends ConsumerWidget {
  const _Odometer({required this.vehicleId});
  final String vehicleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final c = context.colors;
    final fmt = ref.watch(formattersProvider);
    final odo = ref.watch(odometerProvider(vehicleId));
    final status = odo == null
        ? ''
        : odo.isEstimated
        ? l.odometerEstimated
        : l.odometerConfirmed;
    void edit() => showOdometerSheet(context, vehicleId);
    return Semantics(
      label:
          '${l.odometer}: ${odo == null ? l.noValue : fmt.odometer(odo.estimatedM)}, '
          '$status. ${l.correctOdometer}',
      button: true,
      excludeSemantics: true,
      onTap: edit,
      child: InkWell(
        onTap: edit,
        borderRadius: BorderRadius.circular(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    odo == null ? '–' : fmt.odometerValue(odo.estimatedM),
                    style: AppTheme.figures.copyWith(
                      fontSize: 58,
                      color: c.text,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    fmt.distanceUnit,
                    style: AppTheme.figures.copyWith(
                      fontSize: 24,
                      color: c.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            Row(
              children: [
                Flexible(child: Text(status, style: context.text.bodySmall)),
                const SizedBox(width: 6),
                Icon(Icons.edit_rounded, size: 15, color: c.accent),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Verbrauchter Anteil des Wartungsintervalls als Skala.
class _ServiceScale extends ConsumerWidget {
  const _ServiceScale({required this.service});
  final TaskWithDue service;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = service.due.progress;
    if (progress == null) return const SizedBox.shrink();
    final c = context.colors;
    final color = service.due.status == DueStatus.ok
        ? c.accent
        : statusColor(c, service.due.status);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${service.task.label(context.l)}: '
            '${dueText(context.l, ref.watch(formattersProvider), service.due)}',
            style: context.text.bodySmall!.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          CustomPaint(
            size: const Size(double.infinity, 14),
            painter: _ScalePainter(progress, color, c.line),
          ),
        ],
      ),
    );
  }
}

class _ScalePainter extends CustomPainter {
  const _ScalePainter(this.progress, this.color, this.track);
  final double progress;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const ticks = 48;
    for (var i = 0; i <= ticks; i++) {
      final major = i % 12 == 0;
      final x = 1.5 + (size.width - 3) * i / ticks;
      canvas.drawLine(
        Offset(x, major ? 1.5 : 5),
        Offset(x, size.height - 1.5),
        Paint()
          ..color = i <= progress * ticks ? color : track
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_ScalePainter old) =>
      old.progress != progress || old.color != color || old.track != track;
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../detection/data/trip_detector.dart';
import '../../expenses/data/expense_repository.dart';
import '../../expenses/domain/expense_stats.dart';
import '../../garage/data/vehicle_repository.dart';
import '../../maintenance/data/maintenance_repository.dart';
import '../../maintenance/domain/maintenance_schedule.dart';
import '../../maintenance/presentation/maintenance_labels.dart';
import '../../mileage/domain/odometer_calculator.dart';
import '../../settings/data/settings_controller.dart';
import '../../tracking/data/trip_recorder.dart';
import '../../trips/data/trip_repository.dart';
import 'vehicle_hero.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppScaffold(
    // Das Fahrzeugbild läuft in die einfarbige Seite aus.
    glow: false,
    body: switch (ref.watch(activeVehicleProvider)) {
      AsyncData(value: final v?) => VehicleDashboard(vehicle: v),
      AsyncData() => EmptyState(
        icon: Icons.garage_rounded,
        title: context.l.garageEmptyTitle,
        body: context.l.garageEmptyBody,
        action: FilledButton(
          onPressed: () => context.push('/vehicle/new'),
          child: Text(context.l.addVehicle),
        ),
      ),
      AsyncError() => ErrorState(
        onRetry: () => ref.invalidate(vehiclesProvider),
      ),
      _ => const SafeArea(child: SkeletonList()),
    },
  );
}

class VehicleDashboard extends ConsumerWidget {
  const VehicleDashboard({super.key, required this.vehicle});
  final Vehicle vehicle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final c = context.colors;
    final fmt = ref.watch(formattersProvider);
    final now = ref.watch(clockProvider)();
    final id = vehicle.id;

    final trips = ref.watch(confirmedTripsProvider(id));
    final counted = trips.map(toCountedTrip);
    final today = OdometerCalculator.distanceBetween(
      counted,
      from: DateTime(now.year, now.month, now.day),
    );
    final month = OdometerCalculator.distanceBetween(
      counted,
      from: DateTime(now.year, now.month),
    );
    final costs = ExpenseStats.total(
      ref
          .watch(vehicleExpensesProvider(id))
          .where((e) => e.currency == fmt.currency)
          .map((e) => e.entry),
      from: DateTime(now.year, now.month),
      now: now,
    );
    final pending = ref.watch(pendingTripsProvider).length;

    final tasks = ref.watch(vehicleTasksProvider(id));
    final tuv = tasks.where((t) => t.type == MaintenanceType.tuv).firstOrNull;
    final service = tasks
        .where(
          (t) =>
              t.type != MaintenanceType.tuv &&
              t.due.status != DueStatus.unplanned,
        )
        .firstOrNull;
    final open = tasks
        .where(
          (t) =>
              t.due.status == DueStatus.soon ||
              t.due.status == DueStatus.overdue,
        )
        .length;
    // Ohne geplante Wartung lässt sich kein Zustand behaupten.
    final planned = tasks.where((t) => t.due.status != DueStatus.unplanned);
    final status = planned.isEmpty
        ? DueStatus.unplanned
        : planned.first.due.status;
    void maintenance() => context.push('/vehicle/$id/maintenance');

    return PageBody(
      header: VehicleHero(vehicle: vehicle),
      children: [
        const _RecordButton(),
        if (pending > 0) ...[
          const SizedBox(height: 12),
          Panel(
            onTap: () => context.go('/trips'),
            child: Row(
              children: [
                IconBadge(Icons.help_rounded, color: c.warning),
                const SizedBox(width: 12),
                Expanded(child: Text(l.pendingTripsBanner(pending))),
                Icon(Icons.chevron_right_rounded, color: c.textMuted),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        _TileRow(
          _Tile(label: l.today, value: fmt.distance(today)),
          _Tile(label: l.thisMonth, value: fmt.distance(month)),
        ),
        SectionTitle(l.maintenance),
        _TileRow(
          _Tile(
            leading: RingIcon(
              icon: service == null
                  ? Icons.build_rounded
                  : maintenanceIcon(service.type),
              color: service == null
                  ? c.textMuted
                  : statusColor(c, service.due.status),
              progress: service?.due.progress,
            ),
            label: service?.task.label(l) ?? l.nextService,
            value: service == null
                ? l.notPlanned
                : dueText(l, fmt, service.due),
            figure: false,
            onTap: maintenance,
          ),
          _Tile(
            leading: RingIcon(
              icon: Icons.verified_rounded,
              color: tuv == null ? c.textMuted : statusColor(c, tuv.due.status),
              progress: tuv?.due.progress,
            ),
            label: l.nextTuv,
            value: tuv?.due.dueDate == null
                ? l.notPlanned
                : dueText(l, fmt, tuv!.due),
            figure: false,
            onTap: maintenance,
          ),
        ),
        const SizedBox(height: 12),
        PanelGroup(
          children: [
            _Line(
              icon: statusIcon(status),
              iconColor: statusColor(c, status),
              label: l.vehicleStatus,
              value: planned.isEmpty
                  ? l.notPlanned
                  : open > 0
                  ? '${statusLabel(l, status)} · ${l.openTasks}: $open'
                  : statusLabel(l, status),
              onTap: maintenance,
            ),
            _Line(
              icon: Icons.receipt_long_rounded,
              iconColor: c.accent,
              label: l.monthlyCosts,
              value: fmt.money(costs),
              onTap: () => context.go('/costs'),
            ),
            _Line(
              icon: Icons.route_rounded,
              iconColor: c.accent,
              label: l.lastTrip,
              value: trips.isEmpty
                  ? l.noTripYet
                  : '${fmt.distance(trips.first.distanceM)} · '
                        '${fmt.weekday(trips.first.startedAt)}',
              onTap: () => context.go('/trips'),
            ),
            _Line(
              icon: Icons.auto_awesome_rounded,
              iconColor: c.accent,
              label: l.recap,
              value: l.recapTeaser,
              onTap: () => context.push('/recap'),
            ),
            const _TrackingLine(),
          ],
        ),
      ],
    );
  }
}

class _RecordButton extends ConsumerWidget {
  const _RecordButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rec = ref.watch(tripRecorderProvider);
    final fmt = ref.watch(formattersProvider);
    return FilledButton.icon(
      onPressed: () => context.push('/record'),
      icon: Icon(
        rec.isActive
            ? Icons.radio_button_checked_rounded
            : Icons.play_arrow_rounded,
      ),
      label: Text(
        rec.isActive
            ? '${context.l.trackingRunning} · ${fmt.distance(rec.distanceM)}'
            : context.l.startTrip,
      ),
    );
  }
}

class _TrackingLine extends ConsumerWidget {
  const _TrackingLine();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(tripRecorderProvider.select((r) => r.isActive));
    final supported = ref.watch(tripDetectorProvider).isSupported;
    final auto =
        supported && ref.watch(settingsProvider.select((s) => s.autoDetect));
    return _Line(
      icon: Icons.sensors_rounded,
      iconColor: active || auto
          ? context.colors.good
          : context.colors.textMuted,
      label: context.l.trackingStatus,
      value: active
          ? context.l.trackingRunning
          : auto
          ? context.l.trackingAuto
          : context.l.trackingManual,
      onTap: () => context.push(
        supported && !active ? '/settings/detection' : '/record',
      ),
    );
  }
}

/// Zwei Kacheln nebeneinander, bei sehr großer Schrift untereinander.
class _TileRow extends StatelessWidget {
  const _TileRow(this.first, this.second);
  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.textScalerOf(context).scale(10) > 13) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [first, const SizedBox(height: 12), second],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: first),
          const SizedBox(width: 12),
          Expanded(child: second),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.label,
    required this.value,
    this.leading,
    this.figure = true,
    this.onTap,
  });
  final String label;
  final String value;
  final Widget? leading;

  /// Große Zahl statt Text, der umbrechen darf.
  final bool figure;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Panel(
      onTap: onTap,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (leading != null) ...[leading!, const SizedBox(height: 16)],
          Text(label, style: context.text.bodySmall),
          const SizedBox(height: 4),
          if (figure)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: AppTheme.figures.copyWith(
                  fontSize: 28,
                  color: context.colors.text,
                ),
              ),
            )
          else
            Text(value, style: context.text.titleMedium),
        ],
      ),
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.onTap,
  });
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            IconBadge(icon, color: iconColor),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: context.text.bodySmall),
                  const SizedBox(height: 1),
                  Text(
                    value,
                    style: context.text.bodyLarge!.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: context.colors.textMuted,
            ),
          ],
        ),
      ),
    ),
  );
}

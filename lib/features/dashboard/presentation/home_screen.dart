import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../expenses/data/expense_repository.dart';
import '../../expenses/domain/expense_stats.dart';
import '../../garage/data/vehicle_repository.dart';
import '../../garage/presentation/vehicle_photo.dart';
import '../../maintenance/data/maintenance_repository.dart';
import '../../maintenance/domain/maintenance_schedule.dart';
import '../../maintenance/presentation/maintenance_labels.dart';
import '../../mileage/domain/odometer_calculator.dart';
import '../../mileage/presentation/odometer_sheet.dart';
import '../../settings/data/settings_controller.dart';
import '../../tracking/data/trip_recorder.dart';
import '../../trips/data/trip_repository.dart';
import 'cluster_gauge.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: switch (ref.watch(activeVehicleProvider)) {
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
        _ => const SkeletonList(),
      },
    ),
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

    return PageBody(
      children: [
        _Header(vehicle: vehicle),
        const SizedBox(height: 8),
        if (vehicle.photoFile != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppTheme.radius),
              child: AspectRatio(
                aspectRatio: 2.1,
                child: VehiclePhoto(name: vehicle.photoFile),
              ),
            ),
          ),
        _OdometerCluster(vehicle: vehicle, service: service),
        const SizedBox(height: 12),
        const _RecordButton(),
        if (pending > 0) ...[
          const SizedBox(height: 12),
          Panel(
            onTap: () => context.go('/trips'),
            child: Row(
              children: [
                Icon(Icons.help_rounded, color: c.warning),
                const SizedBox(width: 12),
                Expanded(child: Text(l.pendingTripsBanner(pending))),
                Icon(Icons.chevron_right_rounded, color: c.textMuted),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _Figure(label: l.today, value: fmt.distance(today)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Figure(label: l.thisMonth, value: fmt.distance(month)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        PanelGroup(
          children: [
            _Line(
              icon: statusIcon(status),
              iconColor: statusColor(c, status),
              label: l.vehicleStatus,
              value: planned.isEmpty ? l.notPlanned : statusLabel(l, status),
              onTap: () => context.push('/vehicle/$id/maintenance'),
            ),
            _Line(
              icon: service == null
                  ? Icons.build_rounded
                  : maintenanceIcon(service.type),
              iconColor: service == null
                  ? c.textMuted
                  : statusColor(c, service.due.status),
              label: service?.task.label(l) ?? l.nextService,
              value: service == null
                  ? l.notPlanned
                  : dueText(l, fmt, service.due),
              onTap: () => context.push('/vehicle/$id/maintenance'),
            ),
            _Line(
              icon: Icons.verified_rounded,
              iconColor: tuv == null
                  ? c.textMuted
                  : statusColor(c, tuv.due.status),
              label: l.nextTuv,
              value: tuv?.due.dueDate == null
                  ? l.notPlanned
                  : dueText(l, fmt, tuv!.due),
              onTap: () => context.push('/vehicle/$id/maintenance'),
            ),
            if (open > 0)
              _Line(
                icon: Icons.checklist_rounded,
                iconColor: c.warning,
                label: l.openTasks,
                value: '$open',
                onTap: () => context.push('/vehicle/$id/maintenance'),
              ),
            _Line(
              icon: Icons.receipt_long_rounded,
              iconColor: c.textMuted,
              label: l.monthlyCosts,
              value: fmt.money(costs),
              onTap: () => context.go('/costs'),
            ),
            _Line(
              icon: Icons.route_rounded,
              iconColor: c.textMuted,
              label: l.lastTrip,
              value: trips.isEmpty
                  ? l.noTripYet
                  : '${fmt.distance(trips.first.distanceM)} · '
                        '${fmt.weekday(trips.first.startedAt)}',
              onTap: () => context.go('/trips'),
            ),
            const _TrackingLine(),
          ],
        ),
      ],
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.vehicle});
  final Vehicle vehicle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(vehiclesProvider).value ?? const [];
    final title = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            vehicle.displayName,
            style: context.text.headlineMedium,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (all.length > 1)
          Icon(Icons.expand_more_rounded, color: context.colors.textMuted),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: all.length < 2
                  ? title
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
                      child: title,
                    ),
            ),
          ),
          if (vehicle.plate case final plate?) ...[
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                border: Border.all(color: context.colors.textMuted, width: 1.5),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                plate,
                style: AppTheme.figures.copyWith(
                  fontSize: 18,
                  color: context.colors.text,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OdometerCluster extends ConsumerWidget {
  const _OdometerCluster({required this.vehicle, required this.service});
  final Vehicle vehicle;
  final TaskWithDue? service;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final c = context.colors;
    final fmt = ref.watch(formattersProvider);
    final odo = ref.watch(odometerProvider(vehicle.id));
    final status = odo == null
        ? ''
        : odo.isEstimated
        ? l.odometerEstimated
        : l.odometerConfirmed;

    return Center(
      child: ClusterGauge(
        value: odo == null ? '–' : fmt.odometerValue(odo.estimatedM),
        unit: fmt.distanceUnit,
        progress: service?.due.progress,
        progressColor: switch (service?.due.status) {
          DueStatus.soon => c.warning,
          DueStatus.overdue => c.critical,
          _ => c.accent,
        },
        semanticLabel:
            '${l.odometer}: ${odo == null ? l.noValue : fmt.odometer(odo.estimatedM)}, '
            '$status. ${l.correctOdometer}',
        onTap: () => showOdometerSheet(context, vehicle.id),
        caption: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    status,
                    textAlign: TextAlign.center,
                    style: context.text.bodySmall,
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.edit_rounded, size: 15, color: c.accent),
              ],
            ),
            if (service != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  service!.task.label(l),
                  textAlign: TextAlign.center,
                  style: context.text.bodySmall!.copyWith(
                    fontWeight: FontWeight.w600,
                    color: switch (service!.due.status) {
                      DueStatus.soon => c.warning,
                      DueStatus.overdue => c.critical,
                      _ => c.accent,
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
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
    return _Line(
      icon: Icons.sensors_rounded,
      iconColor: active ? context.colors.good : context.colors.textMuted,
      label: context.l.trackingStatus,
      value: active ? context.l.trackingRunning : context.l.trackingManual,
      onTap: () => context.push('/record'),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: context.text.bodySmall),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: AppTheme.figures.copyWith(
              fontSize: 28,
              color: context.colors.text,
            ),
          ),
        ),
      ],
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
            Icon(icon, size: 22, color: iconColor),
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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../l10n/app_localizations.dart';
import '../../expenses/domain/expense_stats.dart' show MonthKey;
import '../../garage/data/vehicle_repository.dart';
import '../../mileage/domain/odometer_calculator.dart';
import '../../settings/data/settings_controller.dart';
import '../data/trip_repository.dart';

String tripCategoryLabel(AppLocalizations l, TripCategory c) => switch (c) {
  TripCategory.private => l.catPrivate,
  TripCategory.business => l.catBusiness,
  TripCategory.commute => l.catCommute,
  TripCategory.other => l.catOther,
};

IconData tripCategoryIcon(TripCategory c) => switch (c) {
  TripCategory.private => Icons.person_rounded,
  TripCategory.business => Icons.work_rounded,
  TripCategory.commute => Icons.apartment_rounded,
  TripCategory.other => Icons.route_rounded,
};

class TripsScreen extends ConsumerStatefulWidget {
  const TripsScreen({super.key});

  @override
  ConsumerState<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends ConsumerState<TripsScreen> {
  TripCategory? _category;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final vehicle = ref.watch(activeVehicleProvider).value;
    final trips = ref.watch(tripsProvider);
    return AppScaffold(
      appBar: GlassAppBar(
        large: true,
        title: Text(l.navTrips),
        actions: [
          if (vehicle != null) ...[
            BarButton(
              icon: Icons.radio_button_checked_rounded,
              tooltip: l.recordingTitle,
              onPressed: () => context.push('/record'),
            ),
            BarButton(
              icon: Icons.add_rounded,
              primary: true,
              tooltip: l.addTrip,
              onPressed: () => context.push('/trip/new'),
            ),
          ],
        ],
      ),
      body: switch (trips) {
        AsyncData(:final value) => _content(value, vehicle),
        AsyncError() => ErrorState(
          onRetry: () => ref.invalidate(tripsProvider),
        ),
        _ => const SkeletonList(heights: [90, 72, 72, 72]),
      },
    );
  }

  Widget _content(List<Trip> all, Vehicle? vehicle) {
    final l = context.l;
    final fmt = ref.watch(formattersProvider);
    final now = ref.watch(clockProvider)();

    if (vehicle == null) {
      return EmptyState(
        icon: Icons.garage_rounded,
        title: l.garageEmptyTitle,
        body: l.garageEmptyBody,
        action: FilledButton(
          onPressed: () => context.push('/vehicle/new'),
          child: Text(l.addVehicle),
        ),
      );
    }
    final pending = ref.watch(pendingTripsProvider);
    // Abgelehnte Fahrten haben kein Fahrzeug und bleiben sichtbar, damit sich
    // eine versehentliche Antwort korrigieren lässt.
    final mine = [
      for (final t in all)
        if (t.status != TripStatus.pending.name &&
            (t.vehicleId == vehicle.id || t.vehicleId == null))
          t,
    ];
    if (mine.isEmpty && pending.isEmpty) {
      return EmptyState(
        icon: Icons.route_rounded,
        title: l.tripsEmptyTitle,
        body: l.tripsEmptyBody,
        action: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              onPressed: () => context.push('/record'),
              child: Text(l.startTrip),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => context.push('/trip/new'),
              child: Text(l.addTrip),
            ),
          ],
        ),
      );
    }

    final shown = [
      for (final t in mine)
        if (_category == null || t.category == _category!.name) t,
    ];
    final counted = shown
        .where((t) => t.status == TripStatus.confirmed.name)
        .map(toCountedTrip)
        .toList();
    final months = <MonthKey, List<Trip>>{};
    for (final t in shown) {
      months.putIfAbsent(MonthKey.of(t.startedAt.toLocal()), () => []).add(t);
    }

    Widget total(String label, DateTime from) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: context.text.bodySmall),
          const SizedBox(height: 2),
          Text(
            fmt.distance(
              OdometerCalculator.distanceBetween(counted, from: from),
            ),
            style: AppTheme.figures.copyWith(
              fontSize: 26,
              color: context.colors.text,
            ),
          ),
        ],
      ),
    );

    return PageBody(
      children: [
        for (final t in pending)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: PendingTripCard(trip: t, vehicle: vehicle),
          ),
        Panel(
          child: Row(
            children: [
              total(l.thisMonth, DateTime(now.year, now.month)),
              total(l.thisYear, DateTime(now.year)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            spacing: 8,
            children: [
              for (final c in [null, ...TripCategory.values])
                ChoiceChip(
                  label: Text(c == null ? l.all : tripCategoryLabel(l, c)),
                  selected: _category == c,
                  onSelected: (_) => setState(() => _category = c),
                ),
            ],
          ),
        ),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Text(
              l.tripsNoMatch,
              textAlign: TextAlign.center,
              style: context.text.bodySmall,
            ),
          ),
        for (final entry in months.entries) ...[
          SectionTitle(
            fmt.monthYear(entry.key.start),
            trailing: Text(
              l.tripCount(entry.value.length),
              style: context.text.bodySmall,
            ),
          ),
          PanelGroup(children: [for (final t in entry.value) _TripRow(t)]),
        ],
        const SizedBox(height: 20),
        Text(l.logbookLegal, style: context.text.bodySmall),
      ],
    );
  }
}

class _TripRow extends ConsumerWidget {
  const _TripRow(this.trip);
  final Trip trip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final c = context.colors;
    final fmt = ref.watch(formattersProvider);
    final rejected = trip.status == TripStatus.rejected.name;
    final route = [?trip.startLabel, ?trip.endLabel].join(' – ');
    return ListTile(
      onTap: () => context.push('/trip/${trip.id}'),
      leading: IconBadge(
        rejected
            ? Icons.block_rounded
            : tripCategoryIcon(TripCategory.parse(trip.category)),
        color: rejected ? c.textMuted : c.accent,
      ),
      title: Text(route.isEmpty ? fmt.weekday(trip.startedAt) : route),
      subtitle: Text(
        [
          if (route.isNotEmpty) fmt.weekday(trip.startedAt),
          '${fmt.time(trip.startedAt)}–${fmt.time(trip.endedAt)}',
          rejected
              ? l.statusRejected
              : tripCategoryLabel(l, TripCategory.parse(trip.category)),
        ].join(' · '),
      ),
      trailing: Text(
        fmt.distance(trip.distanceM),
        style: AppTheme.figures.copyWith(
          fontSize: 17,
          color: rejected ? c.textMuted : c.text,
          decoration: rejected ? TextDecoration.lineThrough : null,
        ),
      ),
    );
  }
}

/// Rückfrage zu einer Fahrt ohne sichere Fahrzeugzuordnung.
class PendingTripCard extends ConsumerWidget {
  const PendingTripCard({super.key, required this.trip, required this.vehicle});
  final Trip trip;
  final Vehicle vehicle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final fmt = ref.watch(formattersProvider);
    final repo = ref.read(tripRepositoryProvider);
    final vehicles = ref.watch(vehiclesProvider).value ?? const <Vehicle>[];

    Future<void> confirmMine() async {
      var id = vehicles.any((v) => v.id == trip.suggestedVehicleId)
          ? trip.suggestedVehicleId!
          : vehicle.id;
      if (vehicles.length > 1) {
        final picked = await showModalBottomSheet<String>(
          context: context,
          useRootNavigator: true,
          builder: (context) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final v in vehicles)
                  ListTile(
                    leading: Icon(
                      v.id == id
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                    ),
                    title: Text(v.displayName),
                    subtitle: v.plate == null ? null : Text(v.plate!),
                    onTap: () => Navigator.pop(context, v.id),
                  ),
              ],
            ),
          ),
        );
        if (picked == null) return;
        id = picked;
      }
      if (context.mounted) {
        await guarded(context, () => repo.confirm(trip.id, id));
      }
    }

    Future<void> reject(TripRejection reason) =>
        guarded(context, () => repo.reject(trip.id, reason));

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StatusTag(
            icon: Icons.help_rounded,
            label: l.statusPending,
            color: context.colors.warning,
          ),
          const SizedBox(height: 8),
          Text(
            l.pendingQuestion(fmt.distance(trip.distanceM)),
            style: context.text.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            '${fmt.weekday(trip.startedAt)} · '
            '${fmt.time(trip.startedAt)}–${fmt.time(trip.endedAt)}',
            style: context.text.bodySmall,
          ),
          const SizedBox(height: 14),
          FilledButton(onPressed: confirmMine, child: Text(l.answerMine)),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => reject(TripRejection.otherVehicle),
            child: Text(l.answerOther),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => reject(TripRejection.publicTransport),
            child: Text(l.answerTransit),
          ),
          TextButton(
            onPressed: () => reject(TripRejection.ignored),
            child: Text(l.answerIgnore),
          ),
        ],
      ),
    );
  }
}

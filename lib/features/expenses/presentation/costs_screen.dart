import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/format/formatters.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../garage/data/vehicle_repository.dart';
import '../../mileage/domain/odometer_calculator.dart';
import '../../settings/data/settings_controller.dart';
import '../../trips/data/trip_repository.dart';
import '../data/expense_repository.dart';
import '../domain/expense_stats.dart';
import 'cost_charts.dart';
import 'expense_labels.dart';

/// Seit Beginn der Aufzeichnung gefahrene Strecke: erste Ablesung bis heute.
int? drivenDistance(List<OdometerReading> readings, OdometerEstimate? now) {
  if (readings.isEmpty || now == null) return null;
  final first = readings.reduce(
    (a, b) => a.recordedAt.isBefore(b.recordedAt) ? a : b,
  );
  final d = now.estimatedM - first.readingM;
  return d > 0 ? d : null;
}

class CostsScreen extends ConsumerWidget {
  const CostsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final vehicle = ref.watch(activeVehicleProvider);
    final expenses = ref.watch(allExpensesProvider);
    final v = vehicle.value;
    return AppScaffold(
      appBar: GlassAppBar(
        large: true,
        title: Text(l.navCosts),
        actions: [
          if (v != null)
            BarButton(
              icon: Icons.add_rounded,
              primary: true,
              tooltip: l.addExpense,
              onPressed: () => context.push('/expense/new'),
            ),
        ],
      ),
      body: expenses.hasError
          ? ErrorState(onRetry: () => ref.invalidate(allExpensesProvider))
          : !expenses.hasValue || vehicle.isLoading
          ? const SkeletonList(heights: [110, 240, 240])
          : v == null
          ? EmptyState(
              icon: Icons.garage_rounded,
              title: l.garageEmptyTitle,
              body: l.garageEmptyBody,
              action: FilledButton(
                onPressed: () => context.push('/vehicle/new'),
                child: Text(l.addVehicle),
              ),
            )
          : _Costs(vehicleId: v.id),
    );
  }
}

class _Costs extends ConsumerWidget {
  const _Costs({required this.vehicleId});
  final String vehicleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final fmt = ref.watch(formattersProvider);
    final now = ref.watch(clockProvider)();
    final all = ref.watch(vehicleExpensesProvider(vehicleId));
    if (all.isEmpty) {
      return EmptyState(
        icon: Icons.receipt_long_rounded,
        title: l.costsEmptyTitle,
        body: l.costsEmptyBody,
        action: FilledButton(
          onPressed: () => context.push('/expense/new'),
          child: Text(l.addExpense),
        ),
      );
    }

    final entries = [
      for (final e in all)
        if (e.currency == fmt.currency) e.entry,
    ];
    final months = ExpenseStats.byMonth(entries, now: now);
    final thisMonth = months.values.last;
    final lastMonth = months.values.elementAt(months.length - 2);
    final yearStart = DateTime(now.year);
    final groups = ExpenseStats.byGroup(entries, from: yearStart, now: now);
    final yearTotal = groups.values.fold(0, (a, b) => a + b);

    // Kosten je Strecke über denselben Zeitraum: ab der ersten Ablesung.
    final readings = [
      for (final r
          in ref.watch(readingsProvider(vehicleId)).value ??
              const <MileageRecord>[])
        toReading(r),
    ];
    final trips = ref.watch(confirmedTripsProvider(vehicleId));
    final driven = drivenDistance(
      readings,
      OdometerCalculator.estimate(
        readings: readings,
        trips: trips.map(toCountedTrip),
      ),
    );
    int? perUnit;
    if (driven != null && driven >= 100000) {
      final first = readings
          .map((r) => r.recordedAt)
          .reduce((a, b) => a.isBefore(b) ? a : b)
          .toLocal();
      final since = ExpenseStats.total(
        entries,
        from: DateTime(first.year, first.month, first.day),
        now: now,
      );
      perUnit = (since / (driven / fmt.metersPerUnit)).round();
    }

    final fuel =
        ref.watch(fuelConsumptionProvider(vehicleId)).value ?? const [];
    final power =
        ref.watch(powerConsumptionProvider(vehicleId)).value ?? const [];
    final fuelUnit =
        ref.watch(vehicleByIdProvider(vehicleId)).value?.fuel == FuelType.cng
        ? 'kg/100 km'
        : 'l/100 km';

    return PageBody(
      children: [
        Panel(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.thisMonth, style: context.text.bodySmall),
              Text(
                fmt.money(thisMonth),
                style: AppTheme.figures.copyWith(
                  fontSize: 44,
                  letterSpacing: -1,
                  color: context.colors.text,
                ),
              ),
              if (lastMonth > 0) ...[
                const SizedBox(height: 2),
                Text(
                  l.comparedPrevMonth(
                    '${thisMonth >= lastMonth ? '+' : '−'}'
                    '${fmt.money((thisMonth - lastMonth).abs())}',
                  ),
                  style: context.text.bodySmall,
                ),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 28,
                runSpacing: 12,
                children: [
                  _Stat(l.thisYear, fmt.money(yearTotal)),
                  _Stat(
                    fmt.useMiles ? l.costPerMile : l.costPerKm,
                    perUnit == null ? null : fmt.money(perUnit),
                  ),
                  if (fuel.isNotEmpty || all.any((e) => e.category == 'fuel'))
                    _Stat(
                      l.consumptionFuel,
                      _consumption(fmt, Consumption.average(fuel), fuelUnit),
                    ),
                  if (power.isNotEmpty ||
                      all.any((e) => e.category == 'charging'))
                    _Stat(
                      l.consumptionPower,
                      _consumption(
                        fmt,
                        Consumption.average(power),
                        'kWh/100 km',
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        SectionTitle(l.costsByMonth),
        Panel(
          padding: const EdgeInsets.fromLTRB(8, 20, 16, 8),
          child: MonthlyCostChart(data: months, format: fmt),
        ),
        if (yearTotal > 0) ...[
          SectionTitle('${l.costsByGroup} ${now.year}'),
          Panel(
            child: CostBreakdown(data: groups, format: fmt),
          ),
        ],
        for (final (points, unit) in [(fuel, fuelUnit), (power, 'kWh/100 km')])
          if (points.length > 1) ...[
            SectionTitle('${l.consumptionTrend} ($unit)'),
            Panel(
              padding: const EdgeInsets.fromLTRB(8, 20, 16, 8),
              child: ConsumptionChart(points: points, unit: unit, format: fmt),
            ),
          ],
        if (entries.length != all.length)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 16, 4, 0),
            child: Text(l.otherCurrencyHint, style: context.text.bodySmall),
          ),
        SectionTitle(l.entries),
        PanelGroup(
          children: [
            for (final e in all)
              ListTile(
                onTap: () => context.push('/expense/${e.id}'),
                leading: IconBadge(expenseIcon(e.entry.category)),
                title: Text(expenseLabel(l, e.entry.category)),
                subtitle: Text(
                  [
                    fmt.date(e.occurredAt),
                    if (e.entry.recurrence != Recurrence.none)
                      recurrenceLabel(l, e.entry.recurrence),
                    ?e.note,
                  ].join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Text(
                  fmt.money(e.amountMinor, code: e.currency),
                  style: context.text.titleMedium,
                ),
              ),
          ],
        ),
      ],
    );
  }

  static String? _consumption(Formatters f, double? v, String unit) =>
      v == null ? null : '${f.decimal(v)} $unit';
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.text.bodySmall),
        const SizedBox(height: 2),
        Text(
          value ?? context.l.notEnoughData,
          style: value == null
              ? context.text.bodyMedium!.copyWith(
                  color: context.colors.textMuted,
                )
              : AppTheme.figures.copyWith(
                  fontSize: 20,
                  color: context.colors.text,
                ),
        ),
      ],
    ),
  );
}

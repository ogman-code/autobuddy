import 'package:autobuddy/features/expenses/domain/expense_stats.dart';
import 'package:autobuddy/features/recap/domain/recap.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final trips = <RecapTrip>[
    (at: DateTime(2026, 4, 30, 23, 59), distanceM: 100000),
    (at: DateTime(2026, 5), distanceM: 30000),
    (at: DateTime(2026, 5, 8, 9), distanceM: 80000), // Freitag
    (at: DateTime(2026, 5, 31, 23), distanceM: 10000),
    (at: DateTime(2026, 6), distanceM: 5000),
  ];
  Recap recap(RecapPeriod p, {DateTime? now}) => Recap.of(
    p,
    trips: trips,
    costs: [
      CostEntry(
        category: ExpenseCategory.insurance,
        amountMinor: 5000,
        at: DateTime(2026, 1, 10),
        recurrence: Recurrence.monthly,
      ),
    ],
    consumption: [
      ConsumptionPoint(
        at: DateTime(2026, 4, 10),
        quantityMilli: 60000,
        distanceM: 1000000,
      ),
      ConsumptionPoint(
        at: DateTime(2026, 5, 10),
        quantityMilli: 54000,
        distanceM: 1000000,
      ),
    ],
    now: now ?? DateTime(2026, 6, 15),
  );

  test('zählt genau die Fahrten des Monats, Grenzen eingeschlossen', () {
    final r = recap(const RecapPeriod.month(2026, 5));
    expect(r.trips, 3);
    expect(r.distanceM, 120000);
    expect(r.longestM, 80000);
    expect(r.busiestWeekday, DateTime.friday);
    expect(r.bars, hasLength(31));
    expect(r.bars.last, 10000);
    expect(r.costMinor, 5000);
  });

  test('vergleicht abgeschlossene Zeiträume', () {
    final r = recap(const RecapPeriod.month(2026, 5));
    expect(r.distanceChange, closeTo(.2, 1e-9));
    expect(r.consumptionChange, closeTo(-.1, 1e-9));
  });

  test('kein Vergleich, solange der Monat läuft', () {
    final r = recap(
      const RecapPeriod.month(2026, 5),
      now: DateTime(2026, 5, 20),
    );
    expect(r.distanceChange, isNull);
    expect(r.consumptionChange, isNull);
  });

  test('Jahr: zwölf Monate, künftige Zahlungen zählen nicht', () {
    final r = recap(const RecapPeriod.year(2026));
    expect(r.bars, hasLength(12));
    expect(r.bars[4], 120000);
    expect(r.costMinor, 6 * 5000);
    expect(r.distanceChange, isNull);
  });

  test('Januar blättert ins Vorjahr, leerer Zeitraum bleibt leer', () {
    final p = const RecapPeriod.month(2026, 1).shift(-1);
    expect((p.year, p.month), (2025, 12));
    expect(recap(p).isEmpty, isTrue);
    expect(recap(p).busiestWeekday, isNull);
  });
}

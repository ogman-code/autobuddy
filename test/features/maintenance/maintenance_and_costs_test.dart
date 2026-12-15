import 'package:autobuddy/features/expenses/domain/expense_stats.dart';
import 'package:autobuddy/features/maintenance/domain/maintenance_schedule.dart';
import 'package:autobuddy/features/notifications/domain/reminder_planner.dart';
import 'package:flutter_test/flutter_test.dart';

const _km = 1000;
final _now = DateTime(2026, 6, 15, 12);

void main() {
  group('Wartung', () {
    MaintenanceDue due(MaintenancePlan p, {int? km}) =>
        MaintenanceSchedule.evaluate(
          p,
          now: _now,
          odometerM: km == null ? null : km * _km,
        );
    const oil = MaintenancePlan(lastDoneM: 10000 * _km, intervalM: 15000 * _km);

    test('Ölwechsel bei 10.000 km plus 15.000 km ist bei 25.000 km fällig', () {
      final d = due(oil, km: 12000);
      expect(d.dueAtM, 25000 * _km);
      expect(d.metersLeft, 13000 * _km);
      expect(d.status, DueStatus.ok);
    });

    test('Statuswechsel nach Kilometern', () {
      expect(due(oil, km: 24000).status, DueStatus.soon);
      expect(due(oil, km: 25000).status, DueStatus.overdue);
    });

    test('es gilt, was zuerst eintritt', () {
      final d = due(
        MaintenancePlan(
          lastDoneM: 10000 * _km,
          intervalM: 15000 * _km,
          lastDoneAt: DateTime(2025, 6, 1),
          intervalMonths: 12,
        ),
        km: 11000,
      );
      expect(d.status, DueStatus.overdue);
    });

    test('ohne Intervall wird nichts erfunden', () {
      final d = due(MaintenancePlan(lastDoneAt: DateTime(2025)), km: 5);
      expect(d.status, DueStatus.unplanned);
      expect(d.dueDate, isNull);
    });

    test('am Fälligkeitstag noch nicht überfällig', () {
      expect(
        due(MaintenancePlan(fixedDueDate: DateTime(2026, 6, 15))).status,
        DueStatus.soon,
      );
      expect(
        due(MaintenancePlan(fixedDueDate: DateTime(2026, 6, 14))).status,
        DueStatus.overdue,
      );
    });

    test('Monatsende wird begrenzt', () {
      expect(addMonths(DateTime(2027, 1, 31), 1), DateTime(2027, 2, 28));
      expect(addMonths(DateTime(2026, 12, 31), 2), DateTime(2027, 2, 28));
      expect(addMonths(DateTime(2026, 11, 5), 1), DateTime(2026, 12, 5));
    });
  });

  group('Kosten', () {
    test('wiederkehrende Kosten erscheinen in jedem fälligen Monat', () {
      final e = CostEntry(
        category: ExpenseCategory.insurance,
        amountMinor: 5000,
        at: DateTime(2026, 1, 31),
        recurrence: Recurrence.monthly,
      );
      final months = ExpenseStats.byMonth([e], now: _now, months: 7);
      expect(months.values, [0, 5000, 5000, 5000, 5000, 5000, 0]);
      expect(e.nextAfter(_now), DateTime(2026, 6, 30));
    });

    test('Enddatum begrenzt die Wiederholung', () {
      final e = CostEntry(
        category: ExpenseCategory.leasing,
        amountMinor: 100,
        at: DateTime(2026, 1, 1),
        recurrence: Recurrence.monthly,
        recurrenceEnd: DateTime(2026, 3, 1),
      );
      expect(e.occurrences(until: _now), hasLength(3));
      expect(e.nextAfter(_now), isNull);
    });

    test('Verteilung nach Gruppen im Zeitraum', () {
      final groups = ExpenseStats.byGroup(
        [
          CostEntry(
            category: ExpenseCategory.fuel,
            amountMinor: 7000,
            at: DateTime(2026, 6, 1),
          ),
          CostEntry(
            category: ExpenseCategory.charging,
            amountMinor: 1000,
            at: DateTime(2026, 6, 2),
          ),
          CostEntry(
            category: ExpenseCategory.fuel,
            amountMinor: 9999,
            at: DateTime(2025, 6, 2),
          ),
        ],
        from: DateTime(2026),
        now: _now,
      );
      expect(groups, {ExpenseGroup.energy: 8000});
    });
  });

  group('Verbrauch', () {
    EnergyFill fill(int day, double litres, int? km, {bool full = true}) =>
        EnergyFill(
          at: DateTime(2026, 1, day),
          quantityMilli: (litres * 1000).round(),
          isFull: full,
          odometerM: km == null ? null : km * _km,
        );

    test('eine einzelne Füllung ist nicht berechenbar', () {
      expect(Consumption.average(Consumption.points([fill(1, 40, 100)])), null);
    });

    test('Teilfüllungen zählen zur nächsten vollen Füllung', () {
      final points = Consumption.points([
        fill(1, 40, 10000),
        fill(5, 10, 10200, full: false),
        fill(9, 25, 10500),
      ]);
      expect(points.single.per100Km, closeTo(7, 1e-9));
    });

    test('volle Füllung ohne Tachostand verfälscht nichts', () {
      final points = Consumption.points([
        fill(1, 40, 10000),
        fill(5, 30, null),
        fill(9, 30, 11000),
      ]);
      expect(points.single.per100Km, closeTo(6, 1e-9));
    });
  });

  group('Erinnerungen', () {
    MaintenanceReminderInput task(MaintenanceType type, DateTime date) =>
        MaintenanceReminderInput(
          taskId: type.name,
          type: type,
          due: MaintenanceSchedule.evaluate(
            MaintenancePlan(fixedDueDate: date),
            now: _now,
          ),
        );

    test('30, 7 und 1 Tag vorher sowie bei Überfälligkeit', () {
      final r = ReminderPlanner.plan(
        maintenance: [task(MaintenanceType.tuv, DateTime(2026, 8, 31))],
        payments: const [],
        enabled: ReminderCategory.values.toSet(),
        now: _now,
      );
      expect(r.map((e) => e.at), [
        DateTime(2026, 8, 1, 9),
        DateTime(2026, 8, 24, 9),
        DateTime(2026, 8, 30, 9),
        DateTime(2026, 9, 1, 9),
      ]);
    });

    test('deaktivierte Kategorien bleiben still', () {
      final r = ReminderPlanner.plan(
        maintenance: [
          task(MaintenanceType.tuv, DateTime(2026, 8, 31)),
          task(MaintenanceType.oil, DateTime(2026, 8, 31)),
        ],
        payments: const [],
        enabled: {ReminderCategory.maintenance},
        now: _now,
      );
      expect(r.every((e) => e.refId == 'oil'), isTrue);
    });

    test('höchstens 60 geplante Benachrichtigungen (iOS-Grenze)', () {
      final r = ReminderPlanner.plan(
        maintenance: [
          for (var i = 0; i < 40; i++)
            task(MaintenanceType.oil, DateTime(2027, 1, 1 + i)),
        ],
        payments: const [],
        enabled: ReminderCategory.values.toSet(),
        now: _now,
      );
      expect(r, hasLength(60));
    });
  });
}

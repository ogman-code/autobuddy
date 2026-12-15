import '../../maintenance/domain/maintenance_schedule.dart';

enum ReminderCategory { tuv, maintenance, payments, pendingTrips }

enum ReminderKind { soon, overdue, payment }

class MaintenanceReminderInput {
  const MaintenanceReminderInput({
    required this.taskId,
    required this.type,
    required this.due,
  });
  final String taskId;
  final MaintenanceType type;
  final MaintenanceDue due;
}

class PaymentReminderInput {
  const PaymentReminderInput({required this.expenseId, required this.next});
  final String expenseId;
  final DateTime next;
}

class PlannedReminder {
  const PlannedReminder({
    required this.refId,
    required this.kind,
    required this.category,
    required this.at,
  });

  /// ID der Wartung beziehungsweise Ausgabe.
  final String refId;
  final ReminderKind kind;
  final ReminderCategory category;
  final DateTime at;
}

/// Berechnet aus dem Datenbestand alle anstehenden lokalen Benachrichtigungen.
/// Die App ersetzt bei jeder Änderung den kompletten Plan, damit keine
/// veralteten Erinnerungen übrig bleiben.
abstract final class ReminderPlanner {
  /// iOS verwaltet höchstens 64 geplante Benachrichtigungen je App.
  static const maxReminders = 60;
  static const leadDays = [30, 7, 1];
  static const hour = 9;

  static List<PlannedReminder> plan({
    required Iterable<MaintenanceReminderInput> maintenance,
    required Iterable<PaymentReminderInput> payments,
    required Set<ReminderCategory> enabled,
    required DateTime now,
  }) {
    final result = <PlannedReminder>[];
    for (final m in maintenance) {
      final category = m.type == MaintenanceType.tuv
          ? ReminderCategory.tuv
          : ReminderCategory.maintenance;
      if (!enabled.contains(category)) continue;

      final date = m.due.dueDate;
      if (date != null) {
        for (final lead in leadDays) {
          final at = DateTime(date.year, date.month, date.day - lead, hour);
          if (at.isAfter(now)) {
            result.add(
              PlannedReminder(
                refId: m.taskId,
                kind: ReminderKind.soon,
                category: category,
                at: at,
              ),
            );
          }
        }
        final late = DateTime(date.year, date.month, date.day + 1, hour);
        if (late.isAfter(now)) {
          result.add(
            PlannedReminder(
              refId: m.taskId,
              kind: ReminderKind.overdue,
              category: category,
              at: late,
            ),
          );
        }
      }

      // Kilometerbasiert gibt es kein Datum. Solange die Schwelle erreicht ist,
      // wird auf den nächsten Morgen geplant.
      final meters = m.due.metersLeft;
      if (meters != null && meters <= MaintenanceSchedule.soonM) {
        result.add(
          PlannedReminder(
            refId: m.taskId,
            kind: meters <= 0 ? ReminderKind.overdue : ReminderKind.soon,
            category: category,
            at: _nextMorning(now),
          ),
        );
      }
    }
    if (enabled.contains(ReminderCategory.payments)) {
      for (final p in payments) {
        final at = DateTime(p.next.year, p.next.month, p.next.day - 3, hour);
        if (at.isAfter(now)) {
          result.add(
            PlannedReminder(
              refId: p.expenseId,
              kind: ReminderKind.payment,
              category: ReminderCategory.payments,
              at: at,
            ),
          );
        }
      }
    }
    result.sort((a, b) => a.at.compareTo(b.at));
    return result.take(maxReminders).toList();
  }

  static DateTime _nextMorning(DateTime now) {
    final today = DateTime(now.year, now.month, now.day, hour);
    return today.isAfter(now)
        ? today
        : DateTime(now.year, now.month, now.day + 1, hour);
  }
}

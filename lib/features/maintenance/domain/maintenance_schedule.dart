import 'dart:math' as math;

enum MaintenanceType {
  oil,
  oilFilter,
  airFilter,
  cabinFilter,
  brakePads,
  brakeDiscs,
  brakeFluid,
  timingBelt,
  timingChain,
  sparkPlugs,
  gearboxOil,
  coolant,
  battery,
  tyreChange,
  tyreTread,
  aircon,
  inspection,
  tuv,
  custom;

  static MaintenanceType parse(String v) =>
      values.asNameMap()[v] ?? MaintenanceType.custom;
}

/// Reihenfolge entspricht der Dringlichkeit.
enum DueStatus { unplanned, ok, soon, overdue }

/// Kalendermonate addieren und am Monatsende begrenzen: 31.01. + 1 = 28./29.02.
DateTime addMonths(DateTime date, int months) {
  final index = date.year * 12 + date.month - 1 + months;
  final year = index ~/ 12;
  final month = index % 12 + 1;
  final lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(
    year,
    month,
    math.min(date.day, lastDay),
    date.hour,
    date.minute,
  );
}

/// Ganze Kalendertage zwischen zwei Daten, unabhängig von der Zeitumstellung.
int calendarDaysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

class MaintenancePlan {
  const MaintenancePlan({
    this.intervalMonths,
    this.intervalM,
    this.fixedDueDate,
    this.lastDoneAt,
    this.lastDoneM,
  });

  final int? intervalMonths;
  final int? intervalM;

  /// Fester Termin, hat Vorrang vor dem Monatsintervall (z. B. TÜV-Plakette).
  final DateTime? fixedDueDate;
  final DateTime? lastDoneAt;
  final int? lastDoneM;
}

class MaintenanceDue {
  const MaintenanceDue({
    required this.status,
    this.dueDate,
    this.dueAtM,
    this.daysLeft,
    this.metersLeft,
    this.progress,
  });

  final DueStatus status;
  final DateTime? dueDate;
  final int? dueAtM;
  final int? daysLeft;
  final int? metersLeft;

  /// Verbrauchter Anteil des Intervalls (0 bis 1) für das näher liegende
  /// Kriterium. `null`, wenn kein Intervall bekannt ist.
  final double? progress;
}

abstract final class MaintenanceSchedule {
  static const soonDays = 30;
  static const soonM = 1000 * 1000;

  /// Fällig ist, was zuerst eintritt: Datum oder Kilometerstand.
  static MaintenanceDue evaluate(
    MaintenancePlan plan, {
    required DateTime now,
    int? odometerM,
  }) {
    final dueDate =
        plan.fixedDueDate ??
        (plan.intervalMonths != null && plan.lastDoneAt != null
            ? addMonths(plan.lastDoneAt!, plan.intervalMonths!)
            : null);
    final dueAtM = plan.intervalM != null && plan.lastDoneM != null
        ? plan.lastDoneM! + plan.intervalM!
        : null;

    if (dueDate == null && dueAtM == null) {
      return const MaintenanceDue(status: DueStatus.unplanned);
    }

    final daysLeft = dueDate == null ? null : calendarDaysBetween(now, dueDate);
    final metersLeft = dueAtM == null || odometerM == null
        ? null
        : dueAtM - odometerM;

    var status = DueStatus.ok;
    if ((daysLeft != null && daysLeft < 0) ||
        (metersLeft != null && metersLeft <= 0)) {
      status = DueStatus.overdue;
    } else if ((daysLeft != null && daysLeft <= soonDays) ||
        (metersLeft != null && metersLeft <= soonM)) {
      status = DueStatus.soon;
    }

    final parts = <double>[
      if (metersLeft != null) 1 - metersLeft / plan.intervalM!,
      if (daysLeft != null && plan.lastDoneAt != null)
        1 -
            daysLeft /
                math.max(1, calendarDaysBetween(plan.lastDoneAt!, dueDate!)),
    ];
    return MaintenanceDue(
      status: status,
      dueDate: dueDate,
      dueAtM: dueAtM,
      daysLeft: daysLeft,
      metersLeft: metersLeft,
      progress: parts.isEmpty
          ? null
          : parts.reduce(math.max).clamp(0, 1).toDouble(),
    );
  }

  /// Sortiert dringende Aufgaben nach vorn, Ungeplantes ans Ende.
  static int compare(MaintenanceDue a, MaintenanceDue b) {
    final byStatus = b.status.index.compareTo(a.status.index);
    if (byStatus != 0) return byStatus;
    // Grobe Vergleichsgröße: 40 km entsprechen etwa einem Tag.
    double urgency(MaintenanceDue d) => [
      if (d.daysLeft != null) d.daysLeft!.toDouble(),
      if (d.metersLeft != null) d.metersLeft! / 40000,
    ].fold(double.infinity, math.min);
    return urgency(a).compareTo(urgency(b));
  }
}

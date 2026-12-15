import '../../maintenance/domain/maintenance_schedule.dart' show addMonths;

enum ExpenseGroup { energy, insurance, workshop, onRoad, finance, other }

enum ExpenseCategory {
  fuel(ExpenseGroup.energy),
  charging(ExpenseGroup.energy),
  insurance(ExpenseGroup.insurance),
  tax(ExpenseGroup.insurance),
  repair(ExpenseGroup.workshop),
  inspection(ExpenseGroup.workshop),
  parts(ExpenseGroup.workshop),
  tyres(ExpenseGroup.workshop),
  tuv(ExpenseGroup.workshop),
  parking(ExpenseGroup.onRoad),
  toll(ExpenseGroup.onRoad),
  wash(ExpenseGroup.onRoad),
  financing(ExpenseGroup.finance),
  leasing(ExpenseGroup.finance),
  other(ExpenseGroup.other);

  const ExpenseCategory(this.group);
  final ExpenseGroup group;

  static ExpenseCategory parse(String v) =>
      values.asNameMap()[v] ?? ExpenseCategory.other;
}

enum Recurrence {
  none(0),
  monthly(1),
  quarterly(3),
  yearly(12);

  const Recurrence(this.months);
  final int months;

  static Recurrence parse(String v) => values.asNameMap()[v] ?? Recurrence.none;
}

class CostEntry {
  const CostEntry({
    required this.category,
    required this.amountMinor,
    required this.at,
    this.recurrence = Recurrence.none,
    this.recurrenceEnd,
  });

  final ExpenseCategory category;
  final int amountMinor;

  /// Ortszeit, da nach Kalendermonaten gruppiert wird.
  final DateTime at;
  final Recurrence recurrence;
  final DateTime? recurrenceEnd;

  /// Tatsächliche Zahlungstermine bis einschließlich [until]. Werden berechnet
  /// statt gespeichert, damit beim Synchronisieren keine Duplikate entstehen.
  Iterable<DateTime> occurrences({required DateTime until}) sync* {
    final end = recurrenceEnd != null && recurrenceEnd!.isBefore(until)
        ? recurrenceEnd!
        : until;
    if (recurrence == Recurrence.none) {
      if (!at.isAfter(until)) yield at;
      return;
    }
    for (var i = 0; ; i++) {
      final date = addMonths(at, i * recurrence.months);
      if (date.isAfter(end)) return;
      yield date;
    }
  }

  DateTime? nextAfter(DateTime now) {
    if (recurrence == Recurrence.none) return null;
    for (var i = 0; ; i++) {
      final date = addMonths(at, i * recurrence.months);
      if (recurrenceEnd != null && date.isAfter(recurrenceEnd!)) return null;
      if (date.isAfter(now)) return date;
    }
  }
}

class MonthKey implements Comparable<MonthKey> {
  const MonthKey(this.year, this.month);
  MonthKey.of(DateTime d) : year = d.year, month = d.month;

  final int year;
  final int month;

  DateTime get start => DateTime(year, month);
  MonthKey plus(int months) => MonthKey.of(DateTime(year, month + months));

  @override
  int compareTo(MonthKey o) => (year * 12 + month) - (o.year * 12 + o.month);
  @override
  bool operator ==(Object other) =>
      other is MonthKey && other.year == year && other.month == month;
  @override
  int get hashCode => Object.hash(year, month);
}

abstract final class ExpenseStats {
  /// Summen je Monat, lückenlos und aufsteigend, endend mit dem Monat von [now].
  static Map<MonthKey, int> byMonth(
    Iterable<CostEntry> entries, {
    required DateTime now,
    int months = 12,
  }) {
    final current = MonthKey.of(now);
    final result = {for (var i = months - 1; i >= 0; i--) current.plus(-i): 0};
    for (final e in entries) {
      for (final date in e.occurrences(until: now)) {
        final key = MonthKey.of(date);
        if (result.containsKey(key)) {
          result[key] = result[key]! + e.amountMinor;
        }
      }
    }
    return result;
  }

  static Map<ExpenseGroup, int> byGroup(
    Iterable<CostEntry> entries, {
    required DateTime from,
    required DateTime now,
  }) {
    final result = <ExpenseGroup, int>{};
    for (final e in entries) {
      for (final date in e.occurrences(until: now)) {
        if (date.isBefore(from)) continue;
        result.update(
          e.category.group,
          (v) => v + e.amountMinor,
          ifAbsent: () => e.amountMinor,
        );
      }
    }
    return result;
  }

  static int total(
    Iterable<CostEntry> entries, {
    required DateTime from,
    required DateTime now,
  }) => byGroup(entries, from: from, now: now).values.fold(0, (a, b) => a + b);
}

/// Eine Tankfüllung oder Ladung. Menge in Tausendstel (ml, g oder Wh).
class EnergyFill {
  const EnergyFill({
    required this.at,
    required this.quantityMilli,
    required this.isFull,
    this.odometerM,
  });

  final DateTime at;
  final int quantityMilli;
  final bool isFull;
  final int? odometerM;
}

class ConsumptionPoint {
  const ConsumptionPoint({
    required this.at,
    required this.quantityMilli,
    required this.distanceM,
  });

  final DateTime at;
  final int quantityMilli;
  final int distanceM;

  /// Liter, kg oder kWh je 100 km.
  double get per100Km => quantityMilli / 1000 / (distanceM / 100000);
}

/// Verbrauch nach der Volltankmethode: Gemessen wird nur von voll zu voll.
/// Teilfüllungen dazwischen zählen mit, alles andere bleibt unberechnet.
abstract final class Consumption {
  static List<ConsumptionPoint> points(Iterable<EnergyFill> fills) {
    final sorted = fills.toList()..sort((a, b) => a.at.compareTo(b.at));
    final result = <ConsumptionPoint>[];
    EnergyFill? lastFull;
    var sum = 0;
    for (final f in sorted) {
      sum += f.quantityMilli;
      if (!f.isFull) continue;
      if (f.odometerM == null) {
        // Ohne Tachostand ist die Kette nicht messbar, aber auch nicht
        // zerstört: Die Menge läuft bis zur nächsten vollen Füllung weiter.
        continue;
      }
      if (lastFull != null && f.odometerM! > lastFull.odometerM!) {
        result.add(
          ConsumptionPoint(
            at: f.at,
            quantityMilli: sum,
            distanceM: f.odometerM! - lastFull.odometerM!,
          ),
        );
      }
      lastFull = f;
      sum = 0;
    }
    return result;
  }

  static double? average(List<ConsumptionPoint> points) {
    if (points.isEmpty) return null;
    final quantity = points.fold(0, (s, p) => s + p.quantityMilli);
    final distance = points.fold(0, (s, p) => s + p.distanceM);
    return quantity / 1000 / (distance / 100000);
  }
}

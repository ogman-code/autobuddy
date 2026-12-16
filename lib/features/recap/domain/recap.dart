import '../../expenses/domain/expense_stats.dart';

/// Ein Kalendermonat oder Kalenderjahr in Ortszeit.
class RecapPeriod {
  const RecapPeriod.month(this.year, int this.month);
  const RecapPeriod.year(this.year) : month = null;

  final int year;
  final int? month;

  bool get isYear => month == null;
  DateTime get start => DateTime(year, month ?? 1);
  DateTime get end => isYear ? DateTime(year + 1) : DateTime(year, month! + 1);

  RecapPeriod shift(int by) {
    if (isYear) return RecapPeriod.year(year + by);
    final d = DateTime(year, month! + by);
    return RecapPeriod.month(d.year, d.month);
  }

  bool contains(DateTime d) => !d.isBefore(start) && d.isBefore(end);
}

/// Eine bestätigte Fahrt, Beginn in Ortszeit.
typedef RecapTrip = ({DateTime at, int distanceM});

class Recap {
  const Recap({
    required this.distanceM,
    required this.trips,
    required this.longestM,
    required this.busiestWeekday,
    required this.costMinor,
    required this.consumption,
    required this.bars,
    required this.distanceChange,
    required this.consumptionChange,
  });

  final int distanceM;
  final int trips;
  final int longestM;

  /// 1 = Montag, nach gefahrener Strecke. `null` ohne Fahrten.
  final int? busiestWeekday;
  final int costMinor;

  /// Je 100 km, `null` ohne messbare Füllung im Zeitraum.
  final double? consumption;

  /// Strecke je Tag (Monat) oder je Monat (Jahr).
  final List<int> bars;

  /// Änderung zum Zeitraum davor, 0.1 = plus zehn Prozent. `null`, solange der
  /// Zeitraum läuft: Ein halber Monat gegen einen ganzen wäre irreführend.
  final double? distanceChange;
  final double? consumptionChange;

  bool get isEmpty => trips == 0 && costMinor == 0;

  static Recap of(
    RecapPeriod period, {
    required Iterable<RecapTrip> trips,
    required Iterable<CostEntry> costs,
    required List<ConsumptionPoint> consumption,
    required DateTime now,
  }) {
    final mine = trips.where((t) => period.contains(t.at)).toList();
    final total = mine.fold(0, (s, t) => s + t.distanceM);
    final weekdays = List.filled(8, 0);
    final bars = List.filled(
      period.isYear ? 12 : DateTime(period.year, period.month! + 1, 0).day,
      0,
    );
    for (final t in mine) {
      weekdays[t.at.weekday] += t.distanceM;
      bars[(period.isYear ? t.at.month : t.at.day) - 1] += t.distanceM;
    }
    var busiest = 1;
    for (var d = 2; d <= 7; d++) {
      if (weekdays[d] > weekdays[busiest]) busiest = d;
    }

    final before = period.shift(-1);
    double? average(RecapPeriod p) => Consumption.average([
      for (final c in consumption)
        if (p.contains(c.at.toLocal())) c,
    ]);
    final complete = !period.end.isAfter(now);
    double? change(num? current, num? previous) =>
        !complete || current == null || previous == null || previous == 0
        ? null
        : current / previous - 1;

    final used = average(period);
    return Recap(
      distanceM: total,
      trips: mine.length,
      longestM: mine.fold(0, (m, t) => t.distanceM > m ? t.distanceM : m),
      busiestWeekday: total == 0 ? null : busiest,
      costMinor: [
        for (final c in costs)
          for (final date in c.occurrences(until: now))
            if (period.contains(date)) c.amountMinor,
      ].fold(0, (a, b) => a + b),
      consumption: used,
      bars: bars,
      distanceChange: change(
        total,
        trips
            .where((t) => before.contains(t.at))
            .fold<int>(0, (s, t) => s + t.distanceM),
      ),
      consumptionChange: change(used, average(before)),
    );
  }
}

/// Woher ein Tachostand oder eine Strecke stammt.
enum MileageSource {
  /// Vom Nutzer am Tacho abgelesen und eingegeben.
  manual,

  /// Per Foto erkannt und vom Nutzer bestätigt.
  ocr,
  gps,
  obd,
  manufacturer;

  static MileageSource parse(String value) =>
      values.asNameMap()[value] ?? MileageSource.manual;

  /// Bei zeitlicher Überschneidung zählt die genauere Quelle.
  int get precision => switch (this) {
    manufacturer => 4,
    obd => 3,
    gps => 2,
    manual || ocr => 1,
  };
}

/// Abgelesener Tachostand, der alle früheren Fahrten enthält.
class OdometerReading {
  const OdometerReading({
    required this.id,
    required this.readingM,
    required this.recordedAt,
    required this.source,
  });

  final String id;
  final int readingM;
  final DateTime recordedAt;
  final MileageSource source;
}

/// Bestätigte Fahrt eines Fahrzeugs.
class CountedTrip {
  const CountedTrip({
    required this.id,
    required this.startedAt,
    required this.endedAt,
    required this.distanceM,
    required this.source,
  });

  final String id;
  final DateTime startedAt;
  final DateTime endedAt;
  final int distanceM;
  final MileageSource source;
}

class OdometerEstimate {
  const OdometerEstimate({
    required this.estimatedM,
    required this.anchor,
    required this.sinceAnchorM,
  });

  final int estimatedM;
  final OdometerReading anchor;

  /// Seit der letzten Ablesung hinzugekommene Strecke.
  final int sinceAnchorM;

  bool get isEstimated => sinceAnchorM > 0;
}

/// Leitet den Kilometerstand aus Ablesungen und bestätigten Fahrten ab.
///
/// Der Stand wird bewusst nie fortgeschrieben. Dadurch kann weder eine doppelt
/// synchronisierte Fahrt noch die parallele Erfassung derselben Fahrt durch GPS
/// und OBD2 zweimal zählen, und Korrekturen oder gelöschte Fahrten wirken sofort.
abstract final class OdometerCalculator {
  static OdometerReading? latestReading(Iterable<OdometerReading> readings) {
    OdometerReading? latest;
    for (final r in readings) {
      if (latest == null || r.recordedAt.isAfter(latest.recordedAt)) latest = r;
    }
    return latest;
  }

  static OdometerEstimate? estimate({
    required Iterable<OdometerReading> readings,
    required Iterable<CountedTrip> trips,
  }) {
    final anchor = latestReading(readings);
    if (anchor == null) return null;
    final since = distanceBetween(trips, from: anchor.recordedAt);
    return OdometerEstimate(
      estimatedM: anchor.readingM + since,
      anchor: anchor,
      sinceAnchorM: since,
    );
  }

  /// Gefahrene Strecke im Zeitraum ohne Doppelzählung. Ragt eine Fahrt über den
  /// Rand hinaus, zählt sie zeitanteilig.
  static int distanceBetween(
    Iterable<CountedTrip> trips, {
    DateTime? from,
    DateTime? to,
  }) {
    final unique = {for (final t in trips) t.id: t}.values.toList()
      ..sort((a, b) {
        final byPrecision = b.source.precision.compareTo(a.source.precision);
        return byPrecision != 0
            ? byPrecision
            : a.startedAt.compareTo(b.startedAt);
      });

    final covered = <_Span>[];
    var total = 0.0;
    for (final trip in unique) {
      final full = _Span(
        trip.startedAt.millisecondsSinceEpoch,
        trip.endedAt.millisecondsSinceEpoch,
      );
      if (full.length <= 0) continue;
      var free = [full];
      for (final c in covered) {
        free = [for (final f in free) ...f.minus(c)];
      }
      covered.add(full);
      final lower = from?.millisecondsSinceEpoch ?? full.start;
      final upper = to?.millisecondsSinceEpoch ?? full.end;
      final counted = free.fold<int>(
        0,
        (sum, f) => sum + f.clip(lower, upper).length,
      );
      total += trip.distanceM * counted / full.length;
    }
    return total.round();
  }
}

class _Span {
  const _Span(this.start, this.end);
  final int start;
  final int end;

  int get length => end > start ? end - start : 0;

  _Span clip(int lower, int upper) =>
      _Span(start < lower ? lower : start, end > upper ? upper : end);

  List<_Span> minus(_Span other) {
    if (other.end <= start || other.start >= end) return [this];
    return [
      if (other.start > start) _Span(start, other.start),
      if (other.end < end) _Span(other.end, end),
    ];
  }
}

import 'dart:math' as math;

class GeoSample {
  const GeoSample({
    required this.latitude,
    required this.longitude,
    required this.accuracyM,
    required this.at,
    this.speedMps,
  });

  final double latitude;
  final double longitude;
  final double accuracyM;
  final DateTime at;

  /// Vom Empfänger gemeldetes Tempo, falls verfügbar.
  final double? speedMps;
}

/// Großkreisdistanz in Metern (Haversine).
double haversineM(GeoSample a, GeoSample b) {
  const radius = 6371008.8;
  double rad(double deg) => deg * math.pi / 180;
  final dLat = rad(b.latitude - a.latitude);
  final dLon = rad(b.longitude - a.longitude);
  final h =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(a.latitude)) *
          math.cos(rad(b.latitude)) *
          math.pow(math.sin(dLon / 2), 2);
  return 2 * radius * math.asin(math.min(1, math.sqrt(h)));
}

class GpsFilterConfig {
  const GpsFilterConfig({
    this.maxAccuracyM = 50,
    this.maxSpeedMps = 80,
    this.minStepM = 8,
    this.reanchorAfter = 4,
  });

  final double maxAccuracyM;

  /// 80 m/s sind 288 km/h. Schneller ist ein Messfehler oder kein Auto.
  final double maxSpeedMps;

  /// Kleinere Bewegungen gelten als Rauschen im Stand.
  final double minStepM;

  /// So viele in sich stimmige, aber abgelehnte Punkte in Folge bedeuten, dass
  /// der letzte akzeptierte Punkt falsch war.
  final int reanchorAfter;
}

class GpsStep {
  const GpsStep({
    required this.accepted,
    this.distanceM = 0,
    this.speedMps = 0,
  });

  final bool accepted;

  /// Hinzugekommene Strecke.
  final double distanceM;
  final double speedMps;
}

/// Summiert Strecke aus GPS-Punkten und verwirft ungenaue Punkte,
/// Positionssprünge und Zittern im Stand.
class GpsDistanceFilter {
  GpsDistanceFilter([this.config = const GpsFilterConfig()]);

  final GpsFilterConfig config;

  /// Letzter akzeptierter Punkt, Bezug für die Tempoprüfung.
  GeoSample? _last;

  /// Letzter Punkt, bis zu dem Strecke gezählt wurde. Bleibt im Stand stehen.
  GeoSample? _counted;
  final List<GeoSample> _rejected = [];
  double _totalM = 0;

  double get totalM => _totalM;
  GeoSample? get last => _last;

  GpsStep add(GeoSample s) {
    if (!s.accuracyM.isFinite || s.accuracyM > config.maxAccuracyM) {
      return const GpsStep(accepted: false);
    }
    final last = _last;
    if (last == null) {
      _last = _counted = s;
      return GpsStep(accepted: true, speedMps: s.speedMps ?? 0);
    }
    if (!s.at.isAfter(last.at)) return const GpsStep(accepted: false);

    if (!_plausible(last, s)) {
      if (_rejected.isNotEmpty && !_plausible(_rejected.last, s)) {
        _rejected.clear();
      }
      _rejected.add(s);
      if (_rejected.length >= config.reanchorAfter) {
        // Der Sprung selbst zählt nicht, ab hier wird weitergemessen.
        _rejected.clear();
        _last = _counted = s;
        return GpsStep(accepted: true, speedMps: s.speedMps ?? 0);
      }
      return const GpsStep(accepted: false);
    }
    _rejected.clear();

    final seconds = s.at.difference(last.at).inMilliseconds / 1000;
    final speed = s.speedMps ?? haversineM(last, s) / seconds;
    _last = s;

    final counted = _counted!;
    final step = haversineM(counted, s);
    final noise = math.max(
      config.minStepM,
      (counted.accuracyM + s.accuracyM) / 2,
    );
    if (step < noise) return GpsStep(accepted: true, speedMps: speed);
    _counted = s;
    _totalM += step;
    return GpsStep(accepted: true, distanceM: step, speedMps: speed);
  }

  bool _plausible(GeoSample a, GeoSample b) {
    final seconds = b.at.difference(a.at).inMilliseconds / 1000;
    if (seconds <= 0) return false;
    // Die Messungenauigkeit beider Punkte darf kein Scheintempo erzeugen.
    final distance = math.max(0, haversineM(a, b) - a.accuracyM - b.accuracyM);
    return distance / seconds <= config.maxSpeedMps;
  }
}

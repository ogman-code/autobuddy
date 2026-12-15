/// Ergebnis der Fahrzeugzuordnung am Fahrtende.
sealed class Attribution {
  const Attribution();
}

/// Zuverlässig erkannt: Die Strecke darf automatisch zählen.
class AttributedVehicle extends Attribution {
  const AttributedVehicle(this.vehicleId);
  final String vehicleId;
}

/// Unsicher: Der Nutzer muss bestätigen. [suggestedVehicleId] ist nur ein
/// Vorschlag für die Oberfläche.
class NeedsConfirmation extends Attribution {
  const NeedsConfirmation({this.suggestedVehicleId});
  final String? suggestedVehicleId;
}

enum MotionActivity { automotive, cycling, onFoot, stationary, unknown }

/// Sammelt während der Fahrt, welche gekoppelten Fahrzeugsender über welche
/// Strecke in Reichweite waren.
///
/// Tempo und Bewegungsart allein führen nie zu einer automatischen Zuordnung:
/// Bus, Bahn und fremde Autos sehen für das Handy genauso aus.
class VehicleAttribution {
  VehicleAttribution({this.minShare = 0.6, this.maxRivalShare = 0.2});

  /// Mindestanteil der Strecke mit Signal für eine automatische Zuordnung.
  final double minShare;

  /// Ab diesem Anteil gilt ein zweites Fahrzeug als ernsthafter Kandidat.
  final double maxRivalShare;

  final Set<String> _present = {};
  final Map<String, double> _withSignalM = {};
  final Map<MotionActivity, double> _activityM = {};
  MotionActivity _activity = MotionActivity.unknown;
  double _totalM = 0;

  Set<String> get present => Set.unmodifiable(_present);

  void signal(String vehicleId, {required bool present}) =>
      present ? _present.add(vehicleId) : _present.remove(vehicleId);

  void activity(MotionActivity value) => _activity = value;

  void moved(double distanceM) {
    _totalM += distanceM;
    _activityM.update(
      _activity,
      (m) => m + distanceM,
      ifAbsent: () => distanceM,
    );
    for (final id in _present) {
      _withSignalM.update(id, (m) => m + distanceM, ifAbsent: () => distanceM);
    }
  }

  /// Setzt die Streckenanteile zurück. Aktuell sichtbare Sender bleiben.
  void reset() {
    _withSignalM.clear();
    _activityM.clear();
    _totalM = 0;
  }

  Attribution resolve() {
    if (_totalM <= 0 || _withSignalM.isEmpty) return const NeedsConfirmation();
    final ranked = _withSignalM.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final best = ranked.first;
    final rival = ranked.length > 1 ? ranked[1].value / _totalM : 0.0;
    // Gleichauf liegende Fahrzeuge: kein Vorschlag, sonst wäre er geraten.
    final suggestion = ranked.length > 1 && ranked[1].value == best.value
        ? null
        : best.key;

    final notDriving =
        (_activityM[MotionActivity.cycling] ?? 0) +
        (_activityM[MotionActivity.onFoot] ?? 0);
    final reliable =
        best.value / _totalM >= minShare &&
        rival < maxRivalShare &&
        notDriving / _totalM < 0.5;
    return reliable
        ? AttributedVehicle(best.key)
        : NeedsConfirmation(suggestedVehicleId: suggestion);
  }
}

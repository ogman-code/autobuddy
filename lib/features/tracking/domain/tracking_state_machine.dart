import 'gps_distance.dart';
import 'vehicle_attribution.dart';

enum TrackingState {
  idle,
  possibleTrip,
  vehicleDetected,
  recording,
  paused,
  tripCompleted,
  pendingConfirmation,
  confirmed,
  rejected,
}

enum TripEndReason { standstill, user, permissionLost, interrupted }

sealed class TrackingEvent {
  const TrackingEvent(this.at);
  final DateTime at;
}

class LocationReceived extends TrackingEvent {
  LocationReceived(this.sample) : super(sample.at);
  final GeoSample sample;
}

/// Gekoppelter Sender (Bluetooth, BLE, SmartTag, OBD2) sichtbar oder weg.
class VehicleSignal extends TrackingEvent {
  const VehicleSignal(super.at, this.vehicleId, {required this.present});
  final String vehicleId;
  final bool present;
}

class ActivityChanged extends TrackingEvent {
  const ActivityChanged(super.at, this.activity);
  final MotionActivity activity;
}

/// Regelmäßiger Takt, damit Stillstand auch ohne neue GPS-Punkte auffällt.
class ClockTick extends TrackingEvent {
  const ClockTick(super.at);
}

/// Nutzer startet selbst und nennt das Fahrzeug. Das gilt als Bestätigung.
class UserStarted extends TrackingEvent {
  const UserStarted(super.at, {required this.vehicleId});
  final String vehicleId;
}

class UserStopped extends TrackingEvent {
  const UserStopped(super.at);
}

class LocationPermissionLost extends TrackingEvent {
  const LocationPermissionLost(super.at);
}

/// Antwort auf „Bist du mit deinem Fahrzeug gefahren?“.
class UserConfirmed extends TrackingEvent {
  const UserConfirmed(super.at, this.vehicleId);
  final String vehicleId;
}

class UserRejected extends TrackingEvent {
  const UserRejected(super.at);
}

class CompletedTrip {
  const CompletedTrip({
    required this.startedAt,
    required this.endedAt,
    required this.distanceM,
    required this.attribution,
    required this.endReason,
  });

  final DateTime startedAt;
  final DateTime endedAt;
  final double distanceM;
  final Attribution attribution;
  final TripEndReason endReason;
}

class TrackingConfig {
  const TrackingConfig({
    this.drivingSpeedMps = 5,
    this.standstillSpeedMps = 1.2,
    this.confirmTripAfterM = 300,
    this.abandonPossibleAfter = const Duration(minutes: 3),
    this.pauseAfter = const Duration(seconds: 90),
    this.endAfterStandstill = const Duration(minutes: 5),
    this.endAfterStandstillManual = const Duration(minutes: 15),
    this.minTripM = 500,
  });

  /// 18 km/h, oberhalb üblichen Geh- und Lauftempos.
  final double drivingSpeedMps;
  final double standstillSpeedMps;
  final double confirmTripAfterM;
  final Duration abandonPossibleAfter;
  final Duration pauseAfter;
  final Duration endAfterStandstill;
  final Duration endAfterStandstillManual;
  final double minTripM;
}

/// Zustandsautomat der Fahrterkennung. Reines Dart ohne Plattformzugriff, damit
/// sich jede Situation mit Testdaten nachstellen lässt.
///
/// `idle → possibleTrip → (vehicleDetected) → recording ⇄ paused →
/// tripCompleted → confirmed | pendingConfirmation → confirmed | rejected`
class TrackingStateMachine {
  TrackingStateMachine({
    this.config = const TrackingConfig(),
    this.gpsConfig = const GpsFilterConfig(),
    this.onTransition,
    this.onCompleted,
  }) : _gps = GpsDistanceFilter(gpsConfig);

  final TrackingConfig config;
  final GpsFilterConfig gpsConfig;
  final void Function(TrackingState from, TrackingState to)? onTransition;
  final void Function(CompletedTrip trip)? onCompleted;

  final VehicleAttribution _attribution = VehicleAttribution();
  GpsDistanceFilter _gps;
  TrackingState _state = TrackingState.idle;
  DateTime? _startedAt;
  DateTime? _lastMovingAt;
  String? _userVehicleId;

  TrackingState get state => _state;
  double get distanceM => _gps.totalM;
  DateTime? get startedAt => _startedAt;
  bool get hasFix => _gps.last != null;

  bool get isActive => switch (_state) {
    TrackingState.possibleTrip ||
    TrackingState.vehicleDetected ||
    TrackingState.recording ||
    TrackingState.paused => true,
    _ => false,
  };

  /// Liefert `true`, wenn ein GPS-Punkt übernommen wurde.
  bool handle(TrackingEvent event) {
    switch (event) {
      case LocationReceived():
        return _onLocation(event.sample);
      case VehicleSignal():
        _attribution.signal(event.vehicleId, present: event.present);
        // Ein Signal allein startet keine Fahrt: Man kann auch nur im
        // geparkten Auto sitzen. Ein Abriss beendet auch keine.
        if (_state == TrackingState.possibleTrip && event.present) {
          _go(TrackingState.vehicleDetected);
        }
      case ActivityChanged():
        _attribution.activity(event.activity);
      case ClockTick():
        _checkStandstill(event.at);
      case UserStarted():
        if (!isActive) {
          _begin(event.at);
          _userVehicleId = event.vehicleId;
          _go(TrackingState.recording);
        }
      case UserStopped():
        if (isActive) _complete(event.at, TripEndReason.user);
      case LocationPermissionLost():
        if (isActive) _complete(event.at, TripEndReason.permissionLost);
      case UserConfirmed():
        if (_state == TrackingState.pendingConfirmation) {
          _go(TrackingState.confirmed);
        }
      case UserRejected():
        if (_state == TrackingState.pendingConfirmation) {
          _go(TrackingState.rejected);
        }
    }
    return false;
  }

  bool _onLocation(GeoSample s) {
    if (!isActive) {
      // Außerhalb einer Fahrt zählt nur eine brauchbare, zügige Bewegung.
      final fast = (s.speedMps ?? 0) >= config.drivingSpeedMps;
      if (!fast || s.accuracyM > gpsConfig.maxAccuracyM) return false;
      _begin(s.at);
      _gps.add(s);
      _go(
        _attribution.present.isEmpty
            ? TrackingState.possibleTrip
            : TrackingState.vehicleDetected,
      );
      return true;
    }

    _checkStandstill(s.at);
    if (!isActive) return false;

    final step = _gps.add(s);
    if (!step.accepted) return false;
    if (step.distanceM > 0) _attribution.moved(step.distanceM);

    if (step.speedMps > config.standstillSpeedMps && step.distanceM > 0) {
      _lastMovingAt = s.at;
      if (_state == TrackingState.paused) _go(TrackingState.recording);
    }
    if ((_state == TrackingState.possibleTrip ||
            _state == TrackingState.vehicleDetected) &&
        _gps.totalM >= config.confirmTripAfterM) {
      _go(TrackingState.recording);
    }
    return true;
  }

  void _checkStandstill(DateTime now) {
    if (!isActive) return;
    final still = now.difference(_lastMovingAt ?? _startedAt!);
    switch (_state) {
      case TrackingState.possibleTrip || TrackingState.vehicleDetected:
        if (still >= config.abandonPossibleAfter) _reset();
      case TrackingState.recording || TrackingState.paused:
        final limit = _userVehicleId == null
            ? config.endAfterStandstill
            : config.endAfterStandstillManual;
        if (still >= limit) {
          _complete(now, TripEndReason.standstill);
        } else if (still >= config.pauseAfter &&
            _state == TrackingState.recording) {
          _go(TrackingState.paused);
        }
      default:
    }
  }

  void _begin(DateTime at) {
    _gps = GpsDistanceFilter(gpsConfig);
    _attribution.reset();
    _startedAt = _lastMovingAt = at;
    _userVehicleId = null;
  }

  void _complete(DateTime at, TripEndReason reason) {
    final startedAt = _startedAt!;
    // Die Standzeit am Ende gehört nicht zur Fahrt.
    final endedAt = reason == TripEndReason.standstill ? _lastMovingAt! : at;
    if (_gps.totalM < config.minTripM || !endedAt.isAfter(startedAt)) {
      _reset();
      return;
    }
    final vehicle = _userVehicleId;
    final attribution = switch (reason) {
      // Nach einem Abbruch ist offen, was danach geschah: lieber nachfragen.
      TripEndReason.permissionLost || TripEndReason.interrupted =>
        NeedsConfirmation(suggestedVehicleId: vehicle),
      _ when vehicle != null => AttributedVehicle(vehicle),
      _ => _attribution.resolve(),
    };
    final trip = CompletedTrip(
      startedAt: startedAt,
      endedAt: endedAt,
      distanceM: _gps.totalM,
      attribution: attribution,
      endReason: reason,
    );
    _go(TrackingState.tripCompleted);
    onCompleted?.call(trip);
    _go(
      attribution is AttributedVehicle
          ? TrackingState.confirmed
          : TrackingState.pendingConfirmation,
    );
  }

  void _reset() {
    _startedAt = _lastMovingAt = null;
    _userVehicleId = null;
    _go(TrackingState.idle);
  }

  void _go(TrackingState next) {
    if (next == _state) return;
    final from = _state;
    _state = next;
    onTransition?.call(from, next);
  }
}

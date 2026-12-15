import 'dart:math' as math;

import 'package:autobuddy/features/tracking/domain/gps_distance.dart';
import 'package:autobuddy/features/tracking/domain/tracking_state_machine.dart';
import 'package:autobuddy/features/tracking/domain/vehicle_attribution.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fährt simulierte Strecken nach Norden, ein GPS-Punkt alle fünf Sekunden.
class _Drive {
  _Drive([TrackingConfig config = const TrackingConfig()]) {
    machine = TrackingStateMachine(
      config: config,
      onTransition: (_, to) => states.add(to),
      onCompleted: trips.add,
    );
  }

  late final TrackingStateMachine machine;
  final List<TrackingState> states = [];
  final List<CompletedTrip> trips = [];
  DateTime now = DateTime.utc(2026, 3, 1, 8);
  double lat = 48;

  static const metersPerDegree = 6371008.8 * math.pi / 180;

  GeoSample sample({double speed = 0, double accuracy = 5, double? latitude}) =>
      GeoSample(
        latitude: latitude ?? lat,
        longitude: 11,
        accuracyM: accuracy,
        speedMps: speed,
        at: now,
      );

  void drive(double km, {double speed = 25}) {
    for (var left = km * 1000; left > 0; left -= speed * 5) {
      now = now.add(const Duration(seconds: 5));
      lat += math.min(left, speed * 5) / metersPerDegree;
      machine.handle(LocationReceived(sample(speed: speed)));
    }
  }

  void wait(Duration d) {
    for (var i = 0; i < d.inSeconds; i += 30) {
      now = now.add(const Duration(seconds: 30));
      machine.handle(ClockTick(now));
    }
  }

  void signal(String id, {bool present = true}) =>
      machine.handle(VehicleSignal(now, id, present: present));

  void park() => wait(const Duration(minutes: 6));
}

Matcher _attributedTo(String id) => isA<CompletedTrip>().having(
  (t) => t.attribution,
  'attribution',
  isA<AttributedVehicle>().having((a) => a.vehicleId, 'vehicleId', id),
);

Matcher _unsure([Object? suggestion = anything]) => isA<CompletedTrip>().having(
  (t) => t.attribution,
  'attribution',
  isA<NeedsConfirmation>().having(
    (a) => a.suggestedVehicleId,
    'suggestion',
    suggestion,
  ),
);

void main() {
  test('1. eigenes Fahrzeug, 50 km: automatisch zugeordnet', () {
    final d = _Drive()
      ..signal('own')
      ..drive(50)
      ..park();
    expect(d.trips.single, _attributedTo('own'));
    expect(d.trips.single.distanceM, closeTo(50000, 250));
    expect(d.states, [
      TrackingState.vehicleDetected,
      TrackingState.recording,
      TrackingState.paused,
      TrackingState.tripCompleted,
      TrackingState.confirmed,
    ]);
  });

  for (final (name, speed) in [
    ('2. Busfahrt', 12.0),
    ('3. Zugfahrt', 45.0),
    ('4. Auto eines Freundes', 25.0),
  ]) {
    test('$name ohne Fahrzeugsignal: bleibt unbestätigt', () {
      final d = _Drive()
        ..drive(20, speed: speed)
        ..park();
      expect(d.trips.single, _unsure(isNull));
      expect(d.machine.state, TrackingState.pendingConfirmation);
    });
  }

  test('5. Signal nur auf kurzem Teilstück: Rückfrage mit Vorschlag', () {
    final d = _Drive()
      ..signal('own')
      ..drive(3)
      ..signal('own', present: false)
      ..drive(20)
      ..park();
    expect(d.trips.single, _unsure('own'));
    d.machine.handle(UserConfirmed(d.now, 'own'));
    expect(d.machine.state, TrackingState.confirmed);
  });

  test('5b. Ablehnung führt zu rejected', () {
    final d = _Drive()
      ..drive(20)
      ..park();
    d.machine.handle(UserRejected(d.now));
    expect(d.machine.state, TrackingState.rejected);
  });

  test('6. Bluetooth-Abriss: Fahrt läuft weiter und bleibt zugeordnet', () {
    final d = _Drive()
      ..signal('own')
      ..drive(20)
      ..signal('own', present: false)
      ..drive(5);
    expect(d.machine.state, TrackingState.recording);
    d
      ..signal('own')
      ..drive(5)
      ..park();
    expect(d.trips.single, _attributedTo('own'));
    expect(d.trips.single.distanceM, closeTo(30000, 250));
  });

  test('8. Positionssprung zählt nicht und unterbricht die Messung nicht', () {
    final d = _Drive()
      ..signal('own')
      ..drive(5);
    d.now = d.now.add(const Duration(seconds: 1));
    final accepted = d.machine.handle(
      LocationReceived(d.sample(speed: 25, latitude: d.lat + 1)),
    );
    expect(accepted, isFalse);
    d
      ..drive(5)
      ..park();
    expect(d.trips.single.distanceM, closeTo(10000, 250));
  });

  test('12. Standort entzogen: Teilstrecke gesichert, aber unbestätigt', () {
    final d = _Drive()
      ..signal('own')
      ..drive(8);
    d.machine.handle(LocationPermissionLost(d.now));
    expect(d.trips.single, _unsure());
    expect(d.trips.single.endReason, TripEndReason.permissionLost);
  });

  test('13. zwei eigene Fahrzeuge dauerhaft in Reichweite: Rückfrage', () {
    final d = _Drive()
      ..signal('a')
      ..signal('b')
      ..drive(20)
      ..park();
    expect(d.trips.single, _unsure(isNull));
  });

  test('13b. zweites Fahrzeug bleibt in der Einfahrt zurück: eindeutig', () {
    final d = _Drive()
      ..signal('a')
      ..signal('b')
      ..drive(0.5)
      ..signal('b', present: false)
      ..drive(20)
      ..park();
    expect(d.trips.single, _attributedTo('a'));
  });

  test('Fahrrad mit Fahrzeugsignal wird nicht zugeordnet', () {
    final d = _Drive()..signal('own');
    d.machine.handle(ActivityChanged(d.now, MotionActivity.cycling));
    d
      ..drive(5, speed: 6)
      ..park();
    expect(d.trips.single, _unsure());
  });

  test('zu Fuß startet keine Fahrt', () {
    final d = _Drive()
      ..signal('own')
      ..drive(2, speed: 1.5);
    expect(d.machine.state, TrackingState.idle);
    expect(d.trips, isEmpty);
  });

  test('Ampelstopp pausiert, beendet aber nicht', () {
    final d = _Drive()
      ..signal('own')
      ..drive(5)
      ..wait(const Duration(minutes: 2));
    expect(d.machine.state, TrackingState.paused);
    d
      ..drive(5)
      ..park();
    expect(d.trips, hasLength(1));
    expect(d.trips.single.distanceM, closeTo(10000, 250));
  });

  test('Standzeit am Ende gehört nicht zur Fahrtdauer', () {
    final d = _Drive()
      ..signal('own')
      ..drive(10);
    final arrival = d.now;
    d.park();
    expect(d.trips.single.endedAt, arrival);
  });

  test('kurzes Rangieren wird verworfen', () {
    final d = _Drive()
      ..signal('own')
      ..drive(0.2)
      ..park();
    expect(d.trips, isEmpty);
    expect(d.machine.state, TrackingState.idle);
  });

  group('selbst gestartet', () {
    test('gilt als bestätigt', () {
      final d = _Drive();
      d.machine.handle(UserStarted(d.now, vehicleId: 'own'));
      d.drive(12);
      d.machine.handle(UserStopped(d.now));
      expect(d.trips.single, _attributedTo('own'));
    });

    test('endet erst nach 15 Minuten Stillstand', () {
      final d = _Drive();
      d.machine.handle(UserStarted(d.now, vehicleId: 'own'));
      d
        ..drive(12)
        ..wait(const Duration(minutes: 14));
      expect(d.trips, isEmpty);
      d.wait(const Duration(minutes: 2));
      expect(d.trips, hasLength(1));
    });

    test('zweite Fahrt beginnt bei null', () {
      final d = _Drive();
      for (var i = 0; i < 2; i++) {
        d.machine.handle(UserStarted(d.now, vehicleId: 'own'));
        d.drive(10);
        d.machine.handle(UserStopped(d.now));
      }
      expect(d.trips, hasLength(2));
      expect(d.trips.last.distanceM, closeTo(10000, 250));
    });
  });

  group('GPS-Filter', () {
    GeoSample at(int s, double lat, {double acc = 5}) => GeoSample(
      latitude: lat,
      longitude: 11,
      accuracyM: acc,
      at: DateTime.utc(2026).add(Duration(seconds: s)),
    );

    test('Zittern im Stand erzeugt keine Strecke', () {
      final f = GpsDistanceFilter();
      final random = math.Random(1);
      for (var i = 0; i < 500; i++) {
        f.add(at(i, 48 + (random.nextDouble() - .5) * 6 / 111195));
      }
      expect(f.totalM, 0);
    });

    test('ungenaue und rückdatierte Punkte werden verworfen', () {
      final f = GpsDistanceFilter()..add(at(10, 48));
      expect(f.add(at(20, 48.001, acc: 200)).accepted, isFalse);
      expect(f.add(at(5, 48.001)).accepted, isFalse);
    });

    test('falscher erster Punkt: Messung fängt sich ohne den Sprung', () {
      final f = GpsDistanceFilter()..add(at(0, 50));
      for (var i = 1; i <= 20; i++) {
        f.add(at(i * 5, 48 + i * 100 / 111195));
      }
      expect(f.totalM, closeTo(1600, 20));
    });

    test('Tunnel: plausible Lücke wird als Luftlinie gezählt', () {
      final f = GpsDistanceFilter()
        ..add(at(0, 48))
        ..add(at(120, 48 + 3000 / 111195));
      expect(f.totalM, closeTo(3000, 10));
    });
  });
}

import 'package:autobuddy/core/database/app_database.dart';
import 'package:autobuddy/features/detection/data/trip_detector.dart';
import 'package:autobuddy/features/garage/data/vehicle_repository.dart';
import 'package:autobuddy/features/settings/data/settings_controller.dart';
import 'package:autobuddy/features/tracking/data/trip_recorder.dart';
import 'package:autobuddy/features/tracking/domain/gps_distance.dart';
import 'package:autobuddy/features/trips/data/trip_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import '../../support/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late TestApp app;
  late String car;

  DetectedTrip trip(String id, {double km = 5}) {
    final start = DateTime.utc(2026, 6, 15, 8);
    return (
      id: id,
      points: [
        for (var i = 0; i <= km * 10; i++)
          GeoSample(
            latitude: 48 + i * 100 / 111195,
            longitude: 11,
            accuracyM: 5,
            speedMps: 20,
            at: start.add(Duration(seconds: i * 5)),
          ),
      ],
    );
  }

  setUp(() async {
    app = TestApp();
    app.detector.isSupported = true;
    car = await app.container
        .read(vehicleRepositoryProvider)
        .create(
          const VehiclesCompanion(
            make: Value('VW'),
            model: Value('Golf'),
            fuelType: Value('petrol'),
          ),
          odometerM: 10000000,
        );
  });
  tearDown(() => app.dispose());

  Future<void> run() => app.container.read(detectedTripImporterProvider).run();
  Future<List<Trip>> trips() =>
      app.container.read(tripRepositoryProvider).watchAll().first;

  test('erkannte Fahrt wartet auf Bestätigung und wird abgeholt', () async {
    app.detector.trips = [trip('a')];
    await run();
    final t = (await trips()).single;
    expect(t.status, TripStatus.pending.name);
    expect(t.vehicleId, isNull);
    expect(t.suggestedVehicleId, car);
    expect(t.distanceM, closeTo(5000, 20));
    expect(app.detector.trips, isEmpty);
    expect(await app.db.select(app.db.tripPoints).get(), isEmpty);
  });

  test('doppelte Übergabe verdoppelt nichts', () async {
    app.detector.trips = [trip('a')];
    await run();
    await app.container.read(tripRepositoryProvider).confirm('a', car);
    app.detector.trips = [trip('a')];
    await run();
    expect((await trips()).single.status, TripStatus.confirmed.name);
  });

  test('zu kurze und leere Aufzeichnungen verschwinden', () async {
    app.detector.trips = [trip('kurz', km: .3), (id: 'leer', points: [])];
    await run();
    expect(await trips(), isEmpty);
    expect(app.detector.trips, isEmpty);
  });

  test('Verlauf nur mit Einwilligung', () async {
    await app.container.read(settingsProvider.notifier).setStoreRoutes(true);
    app.detector.trips = [trip('a')];
    await run();
    expect(await app.db.select(app.db.tripPoints).get(), isNotEmpty);
  });

  test('aus bis zur Zustimmung, Pause bei manueller Fahrt', () async {
    app.container.listen(detectionSyncProvider, (_, _) {});
    await pumpEventQueue();
    expect(app.detector.enabled, isFalse);
    await app.container.read(settingsProvider.notifier).setAutoDetect(true);
    await pumpEventQueue();
    expect(app.detector.enabled, isTrue);

    final recorder = app.container.read(tripRecorderProvider.notifier);
    await recorder.start(
      vehicleId: car,
      notificationTitle: '',
      notificationText: '',
    );
    await pumpEventQueue();
    expect(app.detector.suspended, isTrue);
    await recorder.stop();
    await pumpEventQueue();
    expect(app.detector.suspended, isFalse);
  });
}

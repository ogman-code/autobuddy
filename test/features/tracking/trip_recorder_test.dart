import 'package:autobuddy/core/database/app_database.dart';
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
  late TripRecorder recorder;
  double lat = 48;

  setUp(() async {
    lat = 48;
    app = TestApp();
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
    recorder = app.container.read(tripRecorderProvider.notifier);
    app.container.listen(tripRecorderProvider, (_, _) {});
  });
  tearDown(() => app.dispose());

  Future<void> start() => recorder.start(
    vehicleId: car,
    notificationTitle: 'Titel',
    notificationText: 'Text',
  );

  void drive(double km) {
    for (var i = 0; i < km * 10; i++) {
      app.now = app.now.add(const Duration(seconds: 4));
      lat += 100 / 111195;
      app.location.controller.add(
        GeoSample(
          latitude: lat,
          longitude: 11,
          accuracyM: 5,
          speedMps: 25,
          at: app.now.toUtc(),
        ),
      );
    }
  }

  Future<List<Trip>> trips() =>
      app.container.read(tripRepositoryProvider).watchAll().first;
  Future<int> points() async =>
      (await app.db.select(app.db.tripPoints).get()).length;
  Future<int> odometer() async =>
      (await app.container
              .read(vehicleRepositoryProvider)
              .currentEstimate(car))!
          .estimatedM;

  test('aufgezeichnete Fahrt erhöht den Kilometerstand', () async {
    await start();
    drive(50);
    await recorder.stop();
    final t = (await trips()).single;
    expect(t.status, TripStatus.confirmed.name);
    expect(t.vehicleId, car);
    expect(await odometer(), closeTo(10050000, 250));
    expect(
      app.container.read(tripRecorderProvider).outcome,
      RecordingOutcome.saved,
    );
  });

  test('ohne Einwilligung bleiben keine GPS-Punkte zurück', () async {
    await start();
    drive(5);
    await recorder.stop();
    expect(await points(), 0);
  });

  test('mit Einwilligung bleibt der Verlauf erhalten', () async {
    await app.container.read(settingsProvider.notifier).setStoreRoutes(true);
    await start();
    drive(5);
    await recorder.stop();
    expect(await points(), greaterThan(40));
  });

  test('Berechtigung entzogen: unbestätigt, Stand unverändert', () async {
    await start();
    drive(8);
    app.location.controller.addError(Exception('denied'));
    await recorder.stop();
    final t = (await trips()).single;
    expect(t.status, TripStatus.pending.name);
    expect(t.suggestedVehicleId, car);
    expect(await odometer(), 10000000);
  });

  test('zu kurze Strecke wird nicht gespeichert', () async {
    await start();
    drive(.2);
    await recorder.stop();
    expect(await trips(), isEmpty);
    expect(await points(), 0);
  });

  test('nach App-Abbruch als unbestätigte Fahrt wiederhergestellt', () async {
    await start();
    drive(12);
    await pumpEventQueue(times: 400);

    // Neuer Prozess mit derselben Datenbank.
    final fresh = TestApp(now: app.now);
    addTearDown(fresh.dispose);
    for (final p in await app.db.select(app.db.tripPoints).get()) {
      await fresh.db.into(fresh.db.tripPoints).insert(p);
    }
    for (final s in await app.db.select(app.db.appSettings).get()) {
      await fresh.db.into(fresh.db.appSettings).insert(s);
    }
    final r = fresh.container.read(tripRecorderProvider.notifier);
    await r.recover();
    await r.recover();

    final t = (await fresh.db.select(fresh.db.trips).get()).single;
    expect(t.status, TripStatus.pending.name);
    expect(t.suggestedVehicleId, car);
    expect(t.distanceM, closeTo(12000, 200));
  });
}

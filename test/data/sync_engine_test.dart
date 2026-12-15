import 'dart:io';

import 'package:autobuddy/core/database/app_database.dart';
import 'package:autobuddy/core/sync/sync_engine.dart';
import 'package:autobuddy/features/garage/data/vehicle_repository.dart';
import 'package:autobuddy/features/mileage/domain/odometer_calculator.dart';
import 'package:autobuddy/features/trips/data/trip_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import '../support/test_env.dart';

class _Device {
  _Device(FakeRemote remote) {
    sync = SyncEngine(db, remote);
    vehicles = VehicleRepository(db, () => now);
    trips = TripRepository(db, () => now);
  }
  final db = memoryDatabase();
  DateTime now = DateTime.utc(2026, 6, 1, 8);
  late final SyncEngine sync;
  late final VehicleRepository vehicles;
  late final TripRepository trips;

  Future<String> addCar() => vehicles.create(
    const VehiclesCompanion(
      make: Value('VW'),
      model: Value('Golf'),
      fuelType: Value('petrol'),
      photoFile: Value('geheim.jpg'),
    ),
    odometerM: 10000000,
  );

  Future<void> drive(String car, {String id = 't1'}) => trips.add(
    id: id,
    vehicleId: car,
    startedAt: now.add(const Duration(hours: 1)),
    endedAt: now.add(const Duration(hours: 2)),
    distanceM: 50000,
    status: TripStatus.confirmed,
    source: MileageSource.gps,
  );

  Future<int> meters(String car) async =>
      (await vehicles.currentEstimate(car))!.estimatedM;

  Future<String> model() async =>
      (await vehicles.watchAll().first).single.model;

  Future<void> rename(String car, String model) =>
      vehicles.update(car, VehiclesCompanion(model: Value(model)));
}

void main() {
  late FakeRemote remote;
  late _Device a;
  late _Device b;

  setUp(() {
    remote = FakeRemote();
    a = _Device(remote);
    b = _Device(remote);
  });
  tearDown(() async {
    await a.db.close();
    await b.db.close();
  });

  test('zweites Gerät erhält denselben Kilometerstand', () async {
    final car = await a.addCar();
    await a.drive(car);
    await a.sync.sync();
    await b.sync.sync();
    expect(await b.meters(car), 10050000);
    expect(await a.sync.pendingCount(), 0);
    expect(await b.sync.pendingCount(), 0);
  });

  test('offline erfasste Fahrt zählt sofort und wird nachgereicht', () async {
    final car = await a.addCar();
    remote.offline = true;
    await a.drive(car);
    await expectLater(a.sync.sync(), throwsA(isA<SocketException>()));
    expect(await a.meters(car), 10050000);
    expect(await a.sync.pendingCount(), greaterThan(0));

    remote.offline = false;
    await a.sync.sync();
    expect(remote.tables['trips'], hasLength(1));
  });

  test('Abbruch nach dem Schreiben: Wiederholung ohne Duplikat', () async {
    final car = await a.addCar();
    await a.drive(car);
    remote.dropNextResponse = true;
    await expectLater(a.sync.sync(), throwsA(isA<SocketException>()));
    for (var i = 0; i < 3; i++) {
      await a.sync.sync();
      await b.sync.sync();
    }
    expect(remote.tables['vehicles'], hasLength(1));
    expect(remote.tables['trips'], hasLength(1));
    expect(await b.meters(car), 10050000);
  });

  test('Konflikt: spätere Änderung gewinnt auf beiden Geräten', () async {
    final car = await a.addCar();
    await a.sync.sync();
    await b.sync.sync();

    a.now = DateTime.utc(2026, 6, 2);
    b.now = DateTime.utc(2026, 6, 3);
    await a.rename(car, 'alt');
    await b.rename(car, 'neu');
    // Das Gerät mit der älteren Änderung lädt zuletzt hoch.
    await b.sync.sync();
    await a.sync.sync();
    await b.sync.sync();
    expect(await a.model(), 'neu');
    expect(await b.model(), 'neu');
  });

  test('Löschung erreicht das andere Gerät', () async {
    final car = await a.addCar();
    await a.drive(car);
    await a.sync.sync();
    await b.sync.sync();
    a.now = DateTime.utc(2026, 6, 2);
    await a.trips.delete('t1');
    await a.sync.sync();
    await b.sync.sync();
    expect(await b.meters(car), 10000000);
  });

  test('Fotoname und interne Markierung verlassen das Gerät nicht', () async {
    await a.addCar();
    await a.sync.sync();
    final row = remote.tables['vehicles']!.values.single;
    expect(row.keys, isNot(contains('photo_file')));
    expect(row.keys, isNot(contains('dirty')));
  });

  test('Abgleich überschreibt das lokale Foto nicht', () async {
    final car = await a.addCar();
    await a.sync.sync();
    await b.sync.sync();
    b.now = DateTime.utc(2026, 6, 2);
    await b.rename(car, 'Polo');
    await b.sync.sync();
    await a.sync.sync();
    final v = (await a.vehicles.watchAll().first).single;
    expect(v.model, 'Polo');
    expect(v.photoFile, 'geheim.jpg');
  });

  test('mehr als eine Seite wird vollständig übertragen', () async {
    final car = await a.addCar();
    for (var i = 0; i < SyncEngine.pageSize + 20; i++) {
      await a.vehicles.addReading(car, 10000000 + i);
    }
    await a.sync.sync();
    await b.sync.sync();
    expect(
      await b.db.select(b.db.mileageRecords).get(),
      hasLength(SyncEngine.pageSize + 21),
    );
  });
}

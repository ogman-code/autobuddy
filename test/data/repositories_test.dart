import 'dart:convert';

import 'package:autobuddy/core/database/app_database.dart';
import 'package:autobuddy/core/format/formatters.dart';
import 'package:autobuddy/features/expenses/data/expense_repository.dart';
import 'package:autobuddy/features/expenses/domain/expense_stats.dart';
import 'package:autobuddy/features/garage/data/vehicle_repository.dart';
import 'package:autobuddy/features/maintenance/data/maintenance_repository.dart';
import 'package:autobuddy/features/maintenance/domain/maintenance_schedule.dart';
import 'package:autobuddy/features/mileage/domain/odometer_calculator.dart';
import 'package:autobuddy/features/settings/data/data_export.dart';
import 'package:autobuddy/features/settings/data/settings_controller.dart';
import 'package:autobuddy/features/trips/data/trip_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import '../support/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late TestApp app;
  late VehicleRepository vehicles;
  late TripRepository trips;

  setUp(() {
    app = TestApp();
    vehicles = app.container.read(vehicleRepositoryProvider);
    trips = app.container.read(tripRepositoryProvider);
  });
  tearDown(() => app.dispose());

  Future<String> golf({int km = 10000}) => vehicles.create(
    const VehiclesCompanion(
      make: Value('VW'),
      model: Value('Golf'),
      fuelType: Value('petrol'),
    ),
    odometerM: km * 1000,
  );

  Future<int> km(String id) async =>
      (await vehicles.currentEstimate(id))!.estimatedM ~/ 1000;

  /// Fahrt, die eine Stunde dauert und „jetzt“ endet.
  Future<String> drive(double distance, {String? vehicle}) async {
    final start = app.now;
    app.now = app.now.add(const Duration(hours: 1));
    final id = 'trip-${app.now.toIso8601String()}';
    await trips.add(
      id: id,
      vehicleId: vehicle,
      startedAt: start,
      endedAt: app.now,
      distanceM: (distance * 1000).round(),
      status: vehicle == null ? TripStatus.pending : TripStatus.confirmed,
      source: MileageSource.gps,
    );
    return id;
  }

  test('Beispielablauf aus dem Konzept: 10.000 bis 10.150 km', () async {
    final own = await golf();
    await drive(50, vehicle: own);
    expect(await km(own), 10050);

    final bus = await drive(20);
    expect(await km(own), 10050, reason: 'unbestätigt zählt nicht');
    await trips.reject(bus, TripRejection.publicTransport);
    final train = await drive(150);
    await trips.reject(train, TripRejection.publicTransport);
    final friend = await drive(30);
    await trips.reject(friend, TripRejection.otherVehicle);
    expect(await km(own), 10050);

    final unsure = await drive(100);
    expect(await km(own), 10050);
    await trips.confirm(unsure, own);
    expect(await km(own), 10150);
  });

  test('Bestätigung lässt sich rückgängig machen', () async {
    final own = await golf();
    final id = await drive(50, vehicle: own);
    await trips.reject(id, TripRejection.otherVehicle);
    expect(await km(own), 10000);
    await trips.confirm(id, own);
    await trips.confirm(id, own);
    expect(await km(own), 10050);
    await trips.delete(id);
    expect(await km(own), 10000);
  });

  test('doppelter Abschluss derselben Aufzeichnung zählt einmal', () async {
    final own = await golf();
    for (var i = 0; i < 2; i++) {
      await trips.add(
        id: 'same',
        vehicleId: own,
        startedAt: app.now.add(const Duration(hours: 1)),
        endedAt: app.now.add(const Duration(hours: 2)),
        distanceM: 50000,
        status: TripStatus.confirmed,
        source: MileageSource.gps,
      );
    }
    expect(await km(own), 10050);
  });

  test('Korrektur speichert Abweichung zur Schätzung', () async {
    final own = await golf();
    await drive(50, vehicle: own);
    await vehicles.addReading(own, 10060000);
    final history = await vehicles.watchReadings(own).first;
    expect(history, hasLength(2));
    expect(history.first.previousEstimateM, 10050000);
    expect(await km(own), 10060);
  });

  test('Fahrten eines Fahrzeugs ändern das andere nicht', () async {
    final a = await golf();
    final b = await golf(km: 500);
    await drive(50, vehicle: a);
    expect(await km(a), 10050);
    expect(await km(b), 500);
  });

  test('bestätigte Fahrt ohne Fahrzeug ist unzulässig', () {
    expect(
      () => trips.add(
        startedAt: app.now,
        endedAt: app.now.add(const Duration(hours: 1)),
        distanceM: 1,
        status: TripStatus.confirmed,
        source: MileageSource.manual,
      ),
      throwsArgumentError,
    );
  });

  test('Tachostand beim Tanken wird übernommen, alter Beleg nicht', () async {
    final own = await golf();
    final expenses = app.container.read(expenseRepositoryProvider);
    Future<void> fuel(DateTime at, int odo) => expenses.save(
      vehicleId: own,
      category: ExpenseCategory.fuel,
      amountMinor: 7000,
      currency: 'EUR',
      occurredAt: at,
      energy: EnergyInput(
        quantityMilli: 40000,
        isFull: true,
        odometerM: odo * 1000,
      ),
    );
    await fuel(app.now.subtract(const Duration(days: 30)), 9500);
    expect(await km(own), 10000);
    app.now = app.now.add(const Duration(days: 1));
    await fuel(app.now, 10400);
    expect(await km(own), 10400);

    final points = await expenses
        .watchFuel(own)
        .map(
          (l) => Consumption.points([
            for (final f in l)
              EnergyFill(
                at: f.filledAt,
                quantityMilli: f.quantityMilli,
                isFull: f.isFull,
                odometerM: f.odometerM,
              ),
          ]),
        )
        .first;
    expect(points.single.per100Km, closeTo(40 / 9, 1e-9));
  });

  test('Kategoriewechsel entfernt das Tankprotokoll', () async {
    final own = await golf();
    final expenses = app.container.read(expenseRepositoryProvider);
    await expenses.save(
      vehicleId: own,
      category: ExpenseCategory.fuel,
      amountMinor: 100,
      currency: 'EUR',
      occurredAt: app.now,
      energy: const EnergyInput(quantityMilli: 1000, isFull: true),
    );
    final id = (await expenses.watchAll().first).single.id;
    expect(await expenses.energyOf(id), isNotNull);
    await expenses.save(
      id: id,
      vehicleId: own,
      category: ExpenseCategory.wash,
      amountMinor: 100,
      currency: 'EUR',
      occurredAt: app.now,
    );
    expect(await expenses.energyOf(id), isNull);
  });

  test('erledigte Wartung setzt Intervall, Historie und Kosten', () async {
    final own = await golf(km: 25000);
    final repo = app.container.read(maintenanceRepositoryProvider);
    await repo.save(
      vehicleId: own,
      type: MaintenanceType.oil,
      plan: const MaintenancePlan(lastDoneM: 10000000, intervalM: 15000000),
    );
    final task = (await repo.watchTasks().first).single;
    await repo.complete(
      task,
      doneAt: app.now,
      odometerM: 25000000,
      costMinor: 12990,
      currency: 'EUR',
    );
    final updated = (await repo.watchTasks().first).single;
    final due = MaintenanceSchedule.evaluate(
      updated.plan,
      now: app.now,
      odometerM: 25000000,
    );
    expect(due.dueAtM, 40000000);
    expect(await repo.watchRecords(own).first, hasLength(1));
    expect(
      (await app.container.read(expenseRepositoryProvider).watchAll().first)
          .single
          .amountMinor,
      12990,
    );
  });

  test('Fahrzeug löschen entfernt abhängige Daten als Grabsteine', () async {
    final own = await golf();
    final other = await golf();
    await drive(50, vehicle: own);
    await drive(50, vehicle: other);
    await vehicles.delete(own);
    expect((await vehicles.watchAll().first).single.id, other);
    expect((await trips.watchAll().first).single.vehicleId, other);
    expect(await app.db.select(app.db.trips).get(), hasLength(2));
  });

  test('Widerruf der Einwilligung löscht Streckenverläufe', () async {
    final s = app.container.read(settingsProvider.notifier);
    await s.setStoreRoutes(true);
    await app.db
        .into(app.db.tripPoints)
        .insert(
          TripPointsCompanion.insert(
            tripId: 't',
            latitude: 48,
            longitude: 11,
            accuracyM: 5,
            recordedAt: app.now.toUtc(),
          ),
        );
    await s.setStoreRoutes(false);
    expect(await app.db.select(app.db.tripPoints).get(), isEmpty);
    final consents = await app.db.select(app.db.consentRecords).get();
    expect(consents.map((c) => c.granted), [true, false]);
  });

  test('Export enthält Daten, aber keine internen Markierungen', () async {
    await golf();
    final json = jsonDecode(
      await app.container.read(dataExporterProvider).toJson(),
    ) as Map;
    final v = ((json['data'] as Map)['vehicles'] as List).single as Map;
    expect(v['make'], 'VW');
    expect(v.containsKey('dirty'), isFalse);
  });

  test('Leeren entfernt Nutzerdaten, behält Geräteeinstellungen', () async {
    final id = await golf();
    final s = app.container.read(settingsProvider.notifier);
    await s.setMiles(true);
    await s.selectVehicle(id);
    await app.db.wipe();
    await s.reload();
    expect(await app.db.select(app.db.vehicles).get(), isEmpty);
    expect(app.container.read(settingsProvider).useMiles, isTrue);
    expect(app.container.read(settingsProvider).selectedVehicle, isNull);
  });

  group('Zahleneingabe', () {
    for (final (input, locale, expected) in <(String, String, double?)>[
      ('10.000', 'de', 10000),
      ('10000', 'de', 10000),
      ('1.234,56', 'de', 1234.56),
      ('12,5', 'de', 12.5),
      ('12.5', 'de', 12.5),
      ('40,123', 'de', 40.123),
      ('10,000', 'en', 10000),
      ('1,234.56', 'en', 1234.56),
      ('1 234,5', 'fr', 1234.5),
      ('1.234.567', 'de', 1234567),
      ('abc', 'de', null),
      ('', 'de', null),
      ('1,2,3.4.5', 'de', null),
    ]) {
      test('„$input“ ($locale)', () {
        expect(parseLocalizedNumber(input, locale), expected);
      });
    }

    test('Meilen werden ohne Verlust hin und zurück gerechnet', () {
      final f = Formatters(locale: 'en', useMiles: true, currency: 'USD');
      expect(f.odometer(f.parseDistance('62,137')!), '62,137 mi');
    });
  });
}

import 'dart:convert';

import 'package:autobuddy/core/database/app_database.dart';
import 'package:autobuddy/features/garage/data/vehicle_repository.dart';
import 'package:autobuddy/features/maintenance/data/maintenance_repository.dart';
import 'package:autobuddy/features/maintenance/domain/maintenance_schedule.dart';
import 'package:autobuddy/features/surfaces/data/surface_sync.dart';
import 'package:autobuddy/features/tracking/data/trip_recorder.dart';
import 'package:autobuddy/features/tracking/domain/gps_distance.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../../support/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late TestApp app;
  late ProviderContainer container;
  late FakeSurfaces surfaces;
  late String car;

  setUpAll(initializeDateFormatting);
  setUp(() async {
    app = TestApp();
    surfaces = app.surfaces;
    container = app.container;
    container.listen(surfaceSyncProvider, (_, _) {});
    car = await container
        .read(vehicleRepositoryProvider)
        .create(
          const VehiclesCompanion(
            make: Value('VW'),
            model: Value('Golf'),
            fuelType: Value('petrol'),
          ),
          odometerM: 10000000,
        );
    await pumpEventQueue();
  });
  tearDown(() => app.dispose());

  test('Widget zeigt Tachostand und festes Datum statt Resttagen', () async {
    await container
        .read(maintenanceRepositoryProvider)
        .save(
          vehicleId: car,
          type: MaintenanceType.tuv,
          plan: MaintenancePlan(fixedDueDate: DateTime(2026, 7, 3, 12)),
        );
    await pumpEventQueue();
    final data = jsonDecode(surfaces.widgets.last!) as Map;
    expect(data['vehicle'], 'VW Golf');
    expect(data['odometer'], '10.000');
    final item = (data['items'] as List).single as Map;
    expect(item['title'], 'TÜV/HU');
    expect(item['due'], 'am 3.7.2026');
    expect(item['status'], 'soon');
  });

  test('Widget wird mit den Daten geleert', () async {
    expect(surfaces.widgets.last, isNotNull);
    await app.db.wipe();
    await pumpEventQueue();
    expect(surfaces.widgets.last, isNull);
  });

  test('Live-Aktivität folgt der Fahrt, aber nicht jedem GPS-Punkt', () async {
    expect(surfaces.trips, [null]);
    final recorder = container.read(tripRecorderProvider.notifier);
    await recorder.start(
      vehicleId: car,
      notificationTitle: 'Titel',
      notificationText: 'Text',
    );
    var lat = 48.0;
    for (var i = 0; i < 200; i++) {
      app.now = app.now.add(const Duration(seconds: 1));
      lat += 20 / 111195;
      app.location.controller.add(
        GeoSample(
          latitude: lat,
          longitude: 11,
          accuracyM: 5,
          speedMps: 20,
          at: app.now.toUtc(),
        ),
      );
      await pumpEventQueue(times: 1);
    }
    await pumpEventQueue();
    final last = surfaces.trips.last!;
    expect(last['vehicle'], 'VW Golf');
    expect(last['moving'], isTrue);
    expect(last['distance'], isNot('0,0 km'));
    expect(surfaces.trips.length, lessThan(60));

    await recorder.stop();
    await pumpEventQueue();
    expect(surfaces.trips.last, isNull);
  });
}

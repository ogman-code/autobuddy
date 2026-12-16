// Rendert die wichtigsten Bildschirme mit Demo-Daten als PNG:
//   flutter test tool/screenshots_test.dart --update-goldens
// Ausgabe: docs/screenshots. Kein Bestandteil der regulären Tests.
import 'dart:convert';

import 'package:autobuddy/core/database/app_database.dart';
import 'package:autobuddy/features/expenses/data/expense_repository.dart';
import 'package:autobuddy/features/expenses/domain/expense_stats.dart';
import 'package:autobuddy/features/garage/data/vehicle_repository.dart';
import 'package:autobuddy/features/maintenance/data/maintenance_repository.dart';
import 'package:autobuddy/features/maintenance/domain/maintenance_schedule.dart';
import 'package:autobuddy/features/mileage/domain/odometer_calculator.dart';
import 'package:autobuddy/features/trips/data/trip_repository.dart';
import 'package:autobuddy/app/app.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../test/support/test_env.dart';

Future<void> _loadFonts() async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final family in manifest.cast<Map>()) {
    final loader = FontLoader(family['family'] as String);
    for (final f in (family['fonts'] as List).cast<Map>()) {
      loader.addFont(rootBundle.load(f['asset'] as String));
    }
    await loader.load();
  }
}

Future<void> _demo(TestApp app) async {
  final today = app.now;
  app.now = today.subtract(const Duration(days: 200));
  final vehicles = app.container.read(vehicleRepositoryProvider);
  final car = await vehicles.create(
    const VehiclesCompanion(
      make: Value('Demo'),
      model: Value('Kombi 2.0'),
      fuelType: Value('diesel'),
      plate: Value('DE MO 123'),
      modelYear: Value(2019),
      powerKw: Value(110),
      color: Value('Blau'),
    ),
    odometerM: 78400000,
  );
  final tasks = app.container.read(maintenanceRepositoryProvider);
  for (final (type, plan) in [
    (
      MaintenanceType.oil,
      const MaintenancePlan(lastDoneM: 71000000, intervalM: 15000000),
    ),
    (
      MaintenanceType.tuv,
      MaintenancePlan(fixedDueDate: DateTime(2026, 7, 3, 12)),
    ),
    (
      MaintenanceType.brakeFluid,
      MaintenancePlan(lastDoneAt: DateTime(2024, 5, 2, 12), intervalMonths: 24),
    ),
  ]) {
    await tasks.save(vehicleId: car, type: type, plan: plan);
  }
  final expenses = app.container.read(expenseRepositoryProvider);
  var odo = 78400;
  for (var i = 0; i < 9; i++) {
    odo += 690 + (i * 37) % 90;
    await expenses.save(
      vehicleId: car,
      category: ExpenseCategory.fuel,
      amountMinor: 6400 + (i * 713) % 1500,
      currency: 'EUR',
      occurredAt: today.subtract(Duration(days: 190 - i * 23)),
      energy: EnergyInput(
        quantityMilli: 39000 + (i * 2900) % 7000,
        isFull: true,
        odometerM: odo * 1000,
      ),
    );
  }
  for (final (category, amount, recurrence, month) in [
    (ExpenseCategory.insurance, 18450, Recurrence.quarterly, 1),
    (ExpenseCategory.tax, 23200, Recurrence.yearly, 2),
    (ExpenseCategory.repair, 41280, Recurrence.none, 4),
    (ExpenseCategory.parking, 1850, Recurrence.none, 5),
    (ExpenseCategory.wash, 1499, Recurrence.none, 6),
  ]) {
    await expenses.save(
      vehicleId: car,
      category: category,
      amountMinor: amount,
      currency: 'EUR',
      occurredAt: DateTime(2026, month, 10, 12),
      recurrence: recurrence,
    );
  }
  for (final (category, title, mime, size, date) in [
    ('invoice', 'Bremsen vorn erneuert', 'application/pdf', 412000, 4),
    ('invoice', 'Ölwechsel und Filter', 'application/pdf', 287000, 2),
    ('service_book', 'Serviceheft komplett', 'application/pdf', 3400000, 1),
    ('insurance', 'Versicherungsschein 2026', 'image/jpeg', 640000, 1),
  ]) {
    await app.db
        .into(app.db.documents)
        .insert(
          DocumentsCompanion.insert(
            id: title,
            createdAt: today,
            updatedAt: today,
            vehicleId: car,
            category: category,
            title: title,
            mimeType: mime,
            sizeBytes: size,
            issuedAt: Value(DateTime(2026, date, 10, 12)),
            fileName: title,
          ),
        );
  }
  app.now = today;
  final trips = app.container.read(tripRepositoryProvider);
  for (final (hours, km, category, from, to) in [
    (3, 18.4, TripCategory.commute, 'Zuhause', 'Büro'),
    (22, 18.6, TripCategory.commute, 'Büro', 'Zuhause'),
    (50, 124.0, TripCategory.business, 'Büro', 'Kunde'),
    (75, 42.3, TripCategory.private, null, null),
  ]) {
    await trips.add(
      vehicleId: car,
      startedAt: today.subtract(Duration(hours: hours)),
      endedAt: today.subtract(
        Duration(hours: hours, minutes: -(km * 1.2).round()),
      ),
      distanceM: (km * 1000).round(),
      status: TripStatus.confirmed,
      source: MileageSource.gps,
      category: category,
      startLabel: from,
      endLabel: to,
    );
  }
}

void main() {
  setUpAll(_loadFonts);

  Future<void> shoot(
    WidgetTester tester, {
    required String theme,
    required Map<String, String> pages,
    bool demo = true,
  }) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final app = TestApp(
      settings: {if (demo) 'onboarded': '1', 'language': 'de', 'theme': theme},
    );
    if (pages.containsKey('detection')) app.detector.isSupported = true;
    if (demo) await _demo(app);
    if (pages.containsKey('pending')) {
      await app.container
          .read(tripRepositoryProvider)
          .add(
            startedAt: app.now.subtract(const Duration(hours: 1)),
            endedAt: app.now.subtract(const Duration(minutes: 30)),
            distanceM: 24500,
            status: TripStatus.pending,
            source: MileageSource.gps,
          );
    }
    await tester.pumpWidget(app.widget);
    await tester.pumpAndSettle();
    final car = (await app.db.select(app.db.vehicles).get()).firstOrNull?.id;
    for (final e in pages.entries) {
      app.container
          .read(routerProvider)
          .go(e.value.replaceAll('CAR', car ?? ''));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(AutoBuddyApp),
        matchesGoldenFile('../docs/screenshots/${e.key}_$theme.png'),
      );
    }
    await tester.pumpWidget(const SizedBox());
    final closed = app.dispose();
    await tester.pump(const Duration(seconds: 5));
    await closed;
  }

  testWidgets(
    'Dunkel',
    (t) => shoot(
      t,
      theme: 'dark',
      pages: {
        'home': '/home',
        'garage': '/garage',
        'trips': '/trips',
        'costs': '/costs',
        'maintenance': '/vehicle/CAR/maintenance',
        'record': '/record',
        'documents': '/vehicle/CAR/documents',
        'report': '/vehicle/CAR/report',
        'recap': '/recap',
        'detection': '/settings/detection',
        'expense': '/expense/new',
      },
    ),
  );
  testWidgets(
    'Hell',
    (t) => shoot(
      t,
      theme: 'light',
      pages: {
        'home': '/home',
        'costs': '/costs',
        'profile': '/profile',
        'pending': '/trips',
      },
    ),
  );
  testWidgets(
    'Onboarding',
    (t) => shoot(
      t,
      theme: 'dark',
      demo: false,
      pages: {'onboarding': '/onboarding'},
    ),
  );
}

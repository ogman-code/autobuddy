import 'dart:async';
import 'dart:io';

import 'package:autobuddy/app/app.dart';
import 'package:autobuddy/core/database/app_database.dart';
import 'package:autobuddy/features/documents/data/document_repository.dart';
import 'package:autobuddy/features/garage/data/vehicle_repository.dart';
import 'package:autobuddy/features/maintenance/data/maintenance_repository.dart';
import 'package:autobuddy/features/maintenance/domain/maintenance_schedule.dart';
import 'package:autobuddy/features/mileage/domain/odometer_calculator.dart';
import 'package:autobuddy/features/recap/presentation/recap_screen.dart';
import 'package:autobuddy/features/scan/domain/scan_parser.dart';
import 'package:autobuddy/features/tracking/data/location_source.dart';
import 'package:autobuddy/features/trips/data/trip_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/test_env.dart';

void main() {
  late TestApp app;

  Future<void> start(
    WidgetTester tester, {
    Map<String, String>? settings,
  }) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    app = TestApp(settings: settings);
    await tester.pumpWidget(app.widget);
    await tester.pumpAndSettle();
  }

  /// Baum abbauen, damit Datenbank-Streams vor Testende schließen.
  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    final closed = app.dispose();
    await tester.pump(const Duration(seconds: 5));
    await closed;
  }

  Future<String> golf() => app.container
      .read(vehicleRepositoryProvider)
      .create(
        const VehiclesCompanion(
          make: Value('VW'),
          model: Value('Golf'),
          fuelType: Value('petrol'),
        ),
        odometerM: 10000000,
      );

  Future<void> tapText(WidgetTester tester, String text) async {
    final finder = find.text(text).last;
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('Onboarding verlangt Zustimmung und führt ins Dashboard', (
    tester,
  ) async {
    await start(tester, settings: {'language': 'de'});
    await tapText(tester, 'Weiter');
    await tapText(tester, 'Weiter');
    await tapText(tester, 'Ohne Konto starten');
    expect(find.text('Deine Garage ist noch leer'), findsNothing);

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tapText(tester, 'Ohne Konto starten');
    expect(find.text('Deine Garage ist noch leer'), findsOneWidget);
    expect(find.text('Anmelden oder registrieren'), findsNothing);
    await finish(tester);
  });

  testWidgets('erstes Fahrzeug anlegen und Tachostand korrigieren', (
    tester,
  ) async {
    await start(tester);
    await tapText(tester, 'Fahrzeug hinzufügen');
    await tapText(tester, 'Speichern');
    expect(find.text('Bitte ausfüllen'), findsNWidgets(3));

    await tester.enterText(find.widgetWithText(TextFormField, 'Marke'), 'VW');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Modell'),
      'Golf',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Kilometerstand'),
      '10.000',
    );
    await tapText(tester, 'Speichern');
    expect(find.text('VW Golf'), findsWidgets);
    expect(find.text('10.000'), findsOneWidget);

    app.now = app.now.add(const Duration(days: 1));
    await tester.tap(find.text('10.000'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '10.060');
    await tapText(tester, 'Speichern');
    expect(find.text('10.060'), findsOneWidget);
    expect(find.text('Vom Tacho bestätigt'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('unbestätigte Fahrt zählt erst nach Antwort', (tester) async {
    await start(tester);
    await golf();
    await app.container
        .read(tripRepositoryProvider)
        .add(
          startedAt: app.now.add(const Duration(hours: 1)),
          endedAt: app.now.add(const Duration(hours: 2)),
          distanceM: 24500,
          status: TripStatus.pending,
          source: MileageSource.gps,
        );
    await tester.pumpAndSettle();
    expect(find.text('10.000'), findsOneWidget);
    expect(app.notifications.shown.single.body, contains('24,5 km'));

    await tapText(tester, '1 Fahrt wartet auf Bestätigung');
    expect(find.textContaining('eine Fahrt über 24,5 km'), findsOneWidget);
    await tapText(tester, 'Ja, mit meinem Fahrzeug');
    await tapText(tester, 'Home');
    // Die Seite behält ihre Scrollposition, der Tachostand steht ganz oben.
    await tester.drag(find.byType(ListView).first, const Offset(0, 1500));
    await tester.pumpAndSettle();
    expect(find.text('10.025'), findsOneWidget);
    expect(find.text('Geschätzt'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('Bus oder Bahn ändert den Kilometerstand nicht', (tester) async {
    await start(tester);
    await golf();
    await app.container
        .read(tripRepositoryProvider)
        .add(
          startedAt: app.now.add(const Duration(hours: 1)),
          endedAt: app.now.add(const Duration(hours: 2)),
          distanceM: 150000,
          status: TripStatus.pending,
          source: MileageSource.gps,
        );
    await tester.pumpAndSettle();
    await tapText(tester, 'Fahrten');
    await tapText(tester, 'Bus oder Bahn');
    await tapText(tester, 'Home');
    expect(find.text('10.000'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('Standort abgelehnt: verständlicher Hinweis mit Ausweg', (
    tester,
  ) async {
    await start(tester);
    await golf();
    await tester.pumpAndSettle();
    app.location.access = LocationAccess.denied;
    await tapText(tester, 'Fahrt starten');
    await tapText(tester, 'Aufzeichnung starten');
    expect(find.textContaining('Standortzugriff abgelehnt'), findsOneWidget);
    expect(find.text('Einstellungen öffnen'), findsOneWidget);
    expect(find.text('Fahrt eintragen'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('Kosten erfassen erscheint in der Übersicht', (tester) async {
    await start(tester);
    await golf();
    await tester.pumpAndSettle();
    await tapText(tester, 'Kosten');
    await tapText(tester, 'Kosten erfassen');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Betrag'),
      '72,40',
    );
    await tapText(tester, 'Speichern');
    expect(find.textContaining('72,40'), findsWidgets);
    expect(find.text('Zu wenig Daten'), findsWidgets);
    await finish(tester);
  });

  testWidgets('Beleg-Scan füllt das Formular, speichern muss der Nutzer', (
    tester,
  ) async {
    await start(tester);
    await golf();
    app.scanner
      ..isSupported = true
      ..lines = const [
        ScanLine('42,61 l', x: 0, y: .1),
        ScanLine('1,699 EUR/l', x: 0, y: .2),
        ScanLine('Gesamt 72,39', x: 0, y: .3),
      ];
    await tester.pumpAndSettle();
    await tapText(tester, 'Kosten');
    await tapText(tester, 'Kosten erfassen');
    await tapText(tester, 'Beleg scannen');
    await tapText(tester, 'Foto aufnehmen');
    expect(find.text('72,39'), findsOneWidget);
    expect(find.text('42,61'), findsOneWidget);
    expect(await app.db.select(app.db.expenses).get(), isEmpty);
    await tapText(tester, 'Speichern');
    expect(
      (await app.db.select(app.db.expenses).get()).single.amountMinor,
      7239,
    );
    await finish(tester);
  });

  testWidgets('Tachofoto übernimmt den Stand ins Feld', (tester) async {
    await start(tester);
    await golf();
    app.scanner
      ..isSupported = true
      ..lines = const [
        ScanLine('12:45', x: 0, y: .1),
        ScanLine('10120 km', x: 0, y: .5),
      ];
    await tester.pumpAndSettle();
    app.now = app.now.add(const Duration(days: 1));
    await tester.tap(find.text('10.000'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Tacho fotografieren');
    await tapText(tester, 'Aus Galerie wählen');
    await tapText(tester, 'Speichern');
    expect(find.text('10.120'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('Dokument ablegen, ansehen und in die Verkaufsmappe nehmen', (
    tester,
  ) async {
    await start(tester);
    final car = await golf();
    final scan = File('${Directory.systemTemp.path}/autobuddy_scan.pdf')
      ..writeAsStringSync('%PDF-1.7 Scan');
    app.documents.picked = scan;

    /// Dateizugriffe laufen außerhalb der simulierten Zeit.
    Future<void> io() async {
      for (var i = 0; i < 8; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pump(const Duration(milliseconds: 400));
      }
    }

    unawaited(
      app.container.read(routerProvider).push('/vehicle/$car/documents'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Noch keine Dokumente'), findsOneWidget);

    await tester.tap(find.text('Dokument hinzufügen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dokument scannen'));
    await io();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Bezeichnung'),
      'Bremsen vorn',
    );
    await tester.tap(find.text('Speichern'));
    await io();
    expect(find.text('Bremsen vorn'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(scan.existsSync(), isFalse);

    await tester.tap(find.text('Bremsen vorn'));
    await io();
    expect(app.documents.previewed, ['Bremsen vorn']);

    await tester.tap(find.text('Verkaufsmappe'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<SwitchListTile>(find.byType(SwitchListTile))
          .map((s) => s.value),
      everyElement(isFalse),
    );
    await tester.tap(find.text('PDF erstellen'));
    await io();
    expect(app.documents.previewed.last, 'Verkaufsmappe');
    expect(app.documents.appended, hasLength(1));
    expect(String.fromCharCodes(app.documents.content!.take(5)), '%PDF-');
    await tester.runAsync(app.container.read(documentStoreProvider).deleteAll);
    await finish(tester);
  });

  testWidgets('TÜV-Termin plant Erinnerungen, Abschalten entfernt sie', (
    tester,
  ) async {
    await start(tester);
    final car = await golf();
    await app.container
        .read(maintenanceRepositoryProvider)
        .save(
          vehicleId: car,
          type: MaintenanceType.tuv,
          plan: MaintenancePlan(fixedDueDate: DateTime(2026, 8, 31, 12)),
        );
    await tester.pumpAndSettle();
    expect(app.notifications.scheduled, hasLength(4));
    expect(app.notifications.scheduled.first.title, 'TÜV/HU steht bevor');

    await tapText(tester, 'Profil');
    await tapText(tester, 'Benachrichtigungen');
    await tapText(tester, 'TÜV-Termine');
    expect(app.notifications.scheduled, isEmpty);
    await finish(tester);
  });

  testWidgets('Navigationsleiste bleibt flach trotz Statusleiste', (
    tester,
  ) async {
    const insets = FakeViewPadding(top: 59 * 3, bottom: 34 * 3);
    tester.view.padding = insets;
    tester.view.viewPadding = insets;
    await start(tester);
    expect(tester.getSize(find.byType(NavigationBar)).height, 66);
    await finish(tester);
  });

  for (final language in ['de', 'en', 'tr', 'fr', 'it', 'es']) {
    testWidgets('kein Überlauf bei großer Schrift, kleinem Gerät ($language)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(640, 1136);
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      app = TestApp(settings: {'onboarded': '1', 'language': language});
      final car = await golf();
      await app.container
          .read(tripRepositoryProvider)
          .add(
            startedAt: app.now,
            endedAt: app.now.add(const Duration(hours: 1)),
            distanceM: 24500,
            status: TripStatus.pending,
            source: MileageSource.gps,
          );
      await app.container
          .read(maintenanceRepositoryProvider)
          .save(
            vehicleId: car,
            type: MaintenanceType.oil,
            plan: const MaintenancePlan(lastDoneM: 1000000, intervalM: 5000000),
          );
      await tester.pumpWidget(app.widget);
      await tester.pumpAndSettle();
      for (final icon in [
        Icons.garage_rounded,
        Icons.route_rounded,
        Icons.bar_chart_rounded,
        Icons.person_rounded,
      ]) {
        await tester.tap(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.byIcon(icon),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      unawaited(app.container.read(routerProvider).push('/recap'));
      await tester.pumpAndSettle();
      expect(find.byType(RecapScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      for (final page in ['documents', 'report']) {
        unawaited(
          app.container.read(routerProvider).push('/vehicle/$car/$page'),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      await finish(tester);
    });
  }
}

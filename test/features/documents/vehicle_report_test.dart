import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:autobuddy/core/database/app_database.dart';
import 'package:autobuddy/core/format/formatters.dart';
import 'package:autobuddy/features/documents/presentation/vehicle_report.dart';
import 'package:autobuddy/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime.utc(2026, 6, 1, 8);

  final vehicle = Vehicle(
    id: 'v',
    createdAt: now,
    updatedAt: now,
    dirty: true,
    make: 'VW',
    model: 'Golf Şahin',
    fuelType: 'petrol',
    plate: 'M-AB 1234',
    vin: 'WVWZZZ1KZAW000001',
    powerKw: 110,
  );
  MileageRecord reading(DateTime at, int km) => MileageRecord(
    id: '$at',
    createdAt: at,
    updatedAt: at,
    dirty: true,
    vehicleId: 'v',
    readingM: km * 1000,
    recordedAt: at,
    source: 'manual',
  );
  MaintenanceRecord service(int i) => MaintenanceRecord(
    id: '$i',
    createdAt: now,
    updatedAt: now,
    dirty: true,
    vehicleId: 'v',
    type: 'oil',
    doneAt: DateTime.utc(2000 + i ~/ 12, 1 + i % 12, 3),
    odometerM: 10000000 + i * 1000000,
    note: 'Geheimnotiz',
  );
  Document document(String title, String mime) => Document(
    id: title,
    createdAt: now,
    updatedAt: now,
    dirty: true,
    vehicleId: 'v',
    category: 'invoice',
    title: title,
    mimeType: mime,
    sizeBytes: 1,
    issuedAt: now,
    fileName: 'x',
  );

  Future<Uint8List> png() async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder)
        .drawPaint(ui.Paint()..color = const ui.Color(0xFFFF00FF));
    final image = await recorder.endRecording().toImage(60, 80);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  }

  Future<Uint8List> build(String locale, ReportOptions options) async {
    await initializeDateFormatting();
    return VehicleReport(
      l: lookupAppLocalizations(ui.Locale(locale)),
      fmt: Formatters(locale: locale, useMiles: false, currency: 'EUR'),
      fonts: (
        regular: await rootBundle.load('assets/fonts/Barlow-Regular.ttf'),
        bold: await rootBundle.load('assets/fonts/Barlow-Bold.ttf'),
      ),
      now: now,
      options: options,
      vehicle: vehicle,
      readings: [reading(now, 98000)],
      records: [for (var i = 0; i < 90; i++) service(i)],
      expenses: [
        Expense(
          id: 'e',
          createdAt: now,
          updatedAt: now,
          dirty: true,
          vehicleId: 'v',
          category: 'repair',
          amountMinor: 41280,
          currency: 'EUR',
          occurredAt: now,
          recurrence: 'none',
        ),
      ],
      attachments: [
        (document: document('Bremsen', 'image/png'), image: await png()),
        (document: document('Heft', 'application/pdf'), image: null),
      ],
    ).build();
  }

  int pages(Uint8List pdf) =>
      RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(pdf)).length;

  testWidgets('erzeugt in jeder Sprache ein mehrseitiges PDF', (tester) async {
    await tester.runAsync(() async {
      for (final locale in ['de', 'en', 'tr', 'fr', 'it', 'es']) {
        final pdf = await build(locale, const ReportOptions());
        expect(latin1.decode(pdf.sublist(0, 5)), '%PDF-');
        // 90 Wartungen brauchen mehrere Seiten, dazu eine für das Bild.
        expect(pages(pdf), greaterThanOrEqualTo(4), reason: locale);
        if (Platform.environment['REPORT_DIR'] case final dir?) {
          File('$dir/report_$locale.pdf').writeAsBytesSync(pdf);
          if (locale == 'de') {
            File('$dir/report_full.pdf').writeAsBytesSync(
              await build(
                locale,
                const ReportOptions(ids: true, costs: true, notes: true),
              ),
            );
          }
        }
      }
    });
  });

  test('zeigt je Monat nur die letzte Ablesung, älteste zuerst', () {
    final list = monthlyReadings([
      reading(DateTime(2026, 5, 20), 300),
      reading(DateTime(2026, 4, 2), 100),
      reading(DateTime(2026, 4, 28), 200),
      reading(DateTime(2025, 4, 28), 50),
    ]);
    expect([for (final r in list) r.readingM ~/ 1000], [50, 200, 300]);
  });
}

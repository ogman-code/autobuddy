import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:autobuddy/core/database/app_database.dart';
import 'package:autobuddy/features/documents/data/document_repository.dart';
import 'package:autobuddy/features/documents/domain/document_types.dart';
import 'package:autobuddy/features/expenses/data/expense_repository.dart';
import 'package:autobuddy/features/expenses/domain/expense_stats.dart';
import 'package:autobuddy/features/garage/data/vehicle_repository.dart';
import 'package:autobuddy/features/garage/presentation/vehicle_photo.dart';
import 'package:autobuddy/features/mileage/domain/odometer_calculator.dart';
import 'package:autobuddy/features/settings/data/backup_service.dart';
import 'package:autobuddy/features/trips/data/trip_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import '../support/test_env.dart';

const _photo = '11111111-1111-4111-8111-111111111111.jpg';

class _Phone {
  _Phone(Directory base, String name) : dir = Directory('${base.path}/$name') {
    vehicles = VehicleRepository(db, () => now);
    trips = TripRepository(db, () => now);
    expenses = ExpenseRepository(db, () => now, vehicles);
    backup = BackupService(db, photos, files, () => now);
    documents = DocumentRepository(db, files, () => now);
  }
  final Directory dir;
  final db = memoryDatabase();
  final now = DateTime.utc(2026, 6, 1, 8);
  late final photos = PhotoStore(dir);
  late final files = DocumentStore(Directory('${dir.path}_dokumente'));
  late final DocumentRepository documents;
  late final VehicleRepository vehicles;
  late final TripRepository trips;
  late final ExpenseRepository expenses;
  late final BackupService backup;

  Future<String> car(String model, {String? photo}) => vehicles.create(
    VehiclesCompanion(
      make: const Value('VW'),
      model: Value(model),
      fuelType: const Value('petrol'),
      photoFile: Value(photo),
    ),
    odometerM: 10000000,
  );
}

void main() {
  late Directory base;
  late _Phone old;
  late _Phone fresh;

  setUp(() {
    base = Directory.systemTemp.createTempSync('autobuddy_backup');
    old = _Phone(base, 'alt');
    fresh = _Phone(base, 'neu');
  });
  tearDown(() async {
    await old.db.close();
    await fresh.db.close();
    base.deleteSync(recursive: true);
  });

  Future<String> fill() async {
    await old.dir.create(recursive: true);
    await old.photos.file(_photo).writeAsBytes([1, 2, 3]);
    final car = await old.car('Golf', photo: _photo);
    await old.trips.add(
      id: 'fahrt',
      vehicleId: car,
      startedAt: old.now.add(const Duration(hours: 1)),
      endedAt: old.now.add(const Duration(hours: 2)),
      distanceM: 50000,
      status: TripStatus.confirmed,
      source: MileageSource.gps,
    );
    await old.expenses.save(
      vehicleId: car,
      category: ExpenseCategory.fuel,
      amountMinor: 7000,
      currency: 'EUR',
      occurredAt: old.now,
      energy: const EnergyInput(quantityMilli: 40000, isFull: true),
    );
    await old.db
        .into(old.db.tripPoints)
        .insert(
          TripPointsCompanion.insert(
            tripId: 'fahrt',
            latitude: 48.137,
            longitude: 11,
            accuracyM: 5,
            recordedAt: old.now,
          ),
        );
    return car;
  }

  Uint8List edit(Uint8List bytes, void Function(Map<String, dynamic>) change) {
    final map = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    change(map);
    return utf8.encode(jsonEncode(map));
  }

  Matcher problem(BackupProblem p) =>
      throwsA(isA<BackupException>().having((e) => e.problem, 'problem', p));

  test('neues Handy hat denselben Stand samt Foto', () async {
    final car = await fill();
    await fresh.backup.restore(await old.backup.create());
    expect((await fresh.vehicles.currentEstimate(car))!.estimatedM, 10050000);
    final v = (await fresh.vehicles.watchAll().first).single;
    expect(await fresh.photos.file(v.photoFile!).readAsBytes(), [1, 2, 3]);
    final expense = (await fresh.expenses.watchAll().first).single;
    expect((await fresh.expenses.energyOf(expense.id))!.quantityMilli, 40000);
  });

  test('ersetzt vorhandene Daten, auch bei wiederholtem Einspielen', () async {
    await fill();
    await fresh.car('Polo');
    final bytes = await old.backup.create();
    await fresh.backup.restore(bytes);
    await fresh.backup.restore(bytes);
    expect((await fresh.vehicles.watchAll().first).single.model, 'Golf');
    expect(await fresh.trips.watchAll().first, hasLength(1));
    expect(fresh.photos.file(_photo).existsSync(), isTrue);
  });

  Future<String> fillDocument() async {
    final car = await fill();
    final source = File('${base.path}/rechnung')
      ..writeAsStringSync('%PDF-1.4 Inhalt');
    await old.documents.add(
      source,
      vehicleId: car,
      category: DocumentCategory.invoice,
      title: 'Bremsen',
    );
    return car;
  }

  test('Dokumente ziehen mit um', () async {
    final car = await fillDocument();
    await fresh.backup.restore(await old.backup.create());
    final d = (await fresh.documents.watch(car).first).single;
    expect(d.title, 'Bremsen');
    expect(fresh.files.file(d.fileName).readAsStringSync(), '%PDF-1.4 Inhalt');
  });

  test('Sicherungen ohne Fahrzeugakte bleiben lesbar', () async {
    final car = await fillDocument();
    final bytes = edit(await old.backup.create(), (m) {
      m['version'] = 1;
      m.remove('documents');
      (m['tables'] as Map).remove('documents');
    });
    await old.backup.restore(bytes);
    expect(await old.documents.watch(car).first, isEmpty);
    expect(old.files.directory.listSync(), isEmpty);
  });

  test('Dokumente schreiben nicht außerhalb ihres Ordners', () async {
    await fillDocument();
    final bytes = edit(
      await old.backup.create(),
      (m) => m['documents'] = {'../../boese.pdf': 'AAAA'},
    );
    await expectLater(
      fresh.backup.restore(bytes),
      problem(BackupProblem.invalid),
    );
  });

  test('GPS-Positionen sind nicht enthalten', () async {
    await fill();
    expect(utf8.decode(await old.backup.create()), isNot(contains('48.137')));
  });

  test('ungültige Dateien lassen den Bestand unberührt', () async {
    final car = await fill();
    await fresh.car('Polo');
    final good = await old.backup.create();
    Map<String, dynamic> first(Map<String, dynamic> m, String table) =>
        ((m['tables'] as Map)[table] as List).first as Map<String, dynamic>;

    final broken = <String, Uint8List>{
      'kein JSON': utf8.encode('hallo'),
      'fremdes JSON': utf8.encode('{"a":1}'),
      'abgeschnitten': good.sublist(0, good.length ~/ 2),
      'falscher Typ': edit(good, (m) => first(m, 'trips')['distance_m'] = 'x'),
      'Pflichtfeld fehlt': edit(
        good,
        (m) => first(m, 'vehicles').remove('make'),
      ),
      'Verweis ins Leere': edit(
        good,
        (m) => first(m, 'trips')['vehicle_id'] = 'fehlt',
      ),
      'Pfadausbruch': edit(
        good,
        (m) => m['photos'] = {'../../boese.jpg': 'AAAA'},
      ),
    };
    for (final e in broken.entries) {
      await expectLater(
        fresh.backup.restore(e.value),
        problem(BackupProblem.invalid),
        reason: e.key,
      );
    }
    await expectLater(
      fresh.backup.restore(edit(good, (m) => m['version'] = 99)),
      problem(BackupProblem.newerVersion),
    );
    expect((await fresh.vehicles.watchAll().first).single.model, 'Polo');
    expect(await fresh.vehicles.currentEstimate(car), isNull);
  });
}

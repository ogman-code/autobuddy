import 'dart:io';
import 'dart:typed_data';

import 'package:autobuddy/core/database/app_database.dart';
import 'package:autobuddy/features/documents/data/document_repository.dart';
import 'package:autobuddy/features/documents/domain/document_types.dart';
import 'package:autobuddy/features/garage/data/vehicle_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/test_env.dart';

void main() {
  late Directory base;
  late AppDatabase db;
  late DocumentStore store;
  late DocumentRepository documents;
  late VehicleRepository vehicles;
  final now = DateTime.utc(2026, 6, 1, 8);

  setUp(() {
    base = Directory.systemTemp.createTempSync('autobuddy_documents');
    db = memoryDatabase();
    store = DocumentStore(Directory('${base.path}/akte'));
    documents = DocumentRepository(db, store, () => now);
    vehicles = VehicleRepository(db, () => now);
  });
  tearDown(() async {
    await db.close();
    base.deleteSync(recursive: true);
  });

  Future<String> car([AppDatabase? other]) =>
      (other == null ? vehicles : VehicleRepository(other, () => now)).create(
        const VehiclesCompanion(
          make: Value('VW'),
          model: Value('Golf'),
          fuelType: Value('petrol'),
        ),
        odometerM: 10000000,
      );

  File source(List<int> bytes) =>
      File('${base.path}/quelle.bin')..writeAsBytesSync(bytes);
  final pdf = '%PDF-1.7 Test'.codeUnits;

  Future<void> add(String vehicle, String title, {DateTime? at}) =>
      documents.add(
        source(pdf),
        vehicleId: vehicle,
        category: DocumentCategory.invoice,
        title: title,
        issuedAt: at,
      );

  test('erkennt das Format am Inhalt', () {
    DocumentFormat? detect(List<int> b) =>
        DocumentFormat.detect(Uint8List.fromList(b));
    expect(detect(pdf), DocumentFormat.pdf);
    expect(detect([0, 0, ...pdf]), DocumentFormat.pdf);
    expect(detect([0xFF, 0xD8, 0xFF, 0xE0]), DocumentFormat.jpeg);
    expect(
      detect([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]),
      DocumentFormat.png,
    );
    expect(detect('<html>'.codeUnits), isNull);
    expect(detect([]), isNull);
  });

  test('legt ab, ändert und löscht samt Datei', () async {
    final id = await car();
    await add(id, 'Ohne Datum');
    await add(id, 'Neuer', at: DateTime(2026, 7));
    await add(id, 'Alt', at: DateTime(2020));
    var list = await documents.watch(id).first;
    expect([for (final d in list) d.title], ['Neuer', 'Ohne Datum', 'Alt']);
    expect(documentFileName.hasMatch(list.first.fileName), isTrue);
    expect(store.file(list.first.fileName).readAsBytesSync(), pdf);

    await documents.update(
      list.first.id,
      category: DocumentCategory.serviceBook,
      title: 'Heft',
    );
    list = await documents.watch(id).first;
    final changed = list.singleWhere((d) => d.title == 'Heft');
    expect(changed.kind, DocumentCategory.serviceBook);
    expect(changed.issuedAt, isNull);

    await documents.delete(changed);
    expect(await documents.count(), 2);
    expect(store.file(changed.fileName).existsSync(), isFalse);
  });

  test('lehnt fremde, leere und zu große Dateien ab', () async {
    final id = await car();
    final big = File('${base.path}/gross')..writeAsBytesSync(pdf);
    big.openSync(mode: FileMode.append)
      ..truncateSync(maxDocumentBytes + 1)
      ..closeSync();
    for (final f in [source('Text'.codeUnits), source([]), big]) {
      await expectLater(
        documents.add(
          f,
          vehicleId: id,
          category: DocumentCategory.other,
          title: 'x',
        ),
        throwsA(isA<UnsupportedDocument>()),
      );
    }
    expect(await documents.count(), 0);
  });

  test('Fahrzeug löschen räumt die Akte auf', () async {
    final gone = await car();
    final kept = await car();
    await add(gone, 'weg');
    await add(kept, 'bleibt');
    await store.write('verwaist.pdf', Uint8List(1));
    await vehicles.delete(gone);
    await documents.cleanUp();
    expect(await documents.count(), 1);
    final d = (await documents.watch(kept).first).single;
    expect(store.directory.listSync().single.path, endsWith(d.fileName));
  });

  test('Datenbank aus Version 1 behält ihre Daten', () async {
    final file = File('${base.path}/alt.sqlite');
    final old = AppDatabase(NativeDatabase(file));
    final id = await car(old);
    // Zustand vor der Fahrzeugakte herstellen.
    await old.customStatement('DROP TABLE documents');
    await old.customStatement('PRAGMA user_version = 1');
    await old.close();

    final upgraded = AppDatabase(NativeDatabase(file));
    final repo = DocumentRepository(upgraded, store, () => now);
    await repo.add(
      source(pdf),
      vehicleId: id,
      category: DocumentCategory.other,
      title: 'neu',
    );
    expect((await repo.watch(id).first).single.title, 'neu');
    expect((await upgraded.select(upgraded.vehicles).get()).single.id, id);
    await upgraded.close();
  });
}

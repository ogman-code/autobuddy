import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';
import '../domain/document_types.dart';

/// Datei ist zu groß oder weder PDF, JPG noch PNG.
class UnsupportedDocument implements Exception {
  const UnsupportedDocument();
}

/// Ablage der Dateien. Wie bei Fotos zählt nur der Name, weil sich der Pfad
/// unter iOS mit jedem Update ändert.
class DocumentStore {
  DocumentStore(this.directory);
  final Directory directory;

  File file(String name) => File(p.join(directory.path, name));

  static Future<(DocumentFormat, int)> check(File source) async {
    final size = await source.length();
    if (size == 0 || size > maxDocumentBytes) throw const UnsupportedDocument();
    final handle = await source.open();
    try {
      final format = DocumentFormat.detect(await handle.read(1100));
      if (format == null) throw const UnsupportedDocument();
      return (format, size);
    } finally {
      await handle.close();
    }
  }

  Future<String> add(File source, DocumentFormat format) async {
    await directory.create(recursive: true);
    final name = '${newId()}.${format.extension}';
    await source.copy(file(name).path);
    return name;
  }

  Future<void> write(String name, Uint8List bytes) async {
    await directory.create(recursive: true);
    await file(name).writeAsBytes(bytes);
  }

  Future<void> delete(String name) async {
    final f = file(name);
    if (await f.exists()) await f.delete();
  }

  Future<void> deleteAll() async {
    if (await directory.exists()) await directory.delete(recursive: true);
  }

  static Future<DocumentStore> open() async {
    final base = await getApplicationSupportDirectory();
    return DocumentStore(Directory(p.join(base.path, 'documents')));
  }
}

class DocumentRepository {
  DocumentRepository(this._db, this._store, this._clock);
  final AppDatabase _db;
  final DocumentStore _store;
  final Clock _clock;

  DateTime get _now => _clock().toUtc();

  /// Neueste zuerst, nach Datum des Dokuments, ersatzweise der Ablage.
  Stream<List<Document>> watch(String vehicleId) =>
      (_db.select(
            _db.documents,
          )..where((d) => d.vehicleId.equals(vehicleId) & d.deletedAt.isNull()))
          .watch()
          .map(
            (rows) => rows..sort((a, b) => b.sortDate.compareTo(a.sortDate)),
          );

  Future<void> add(
    File source, {
    required String vehicleId,
    required DocumentCategory category,
    required String title,
    DateTime? issuedAt,
  }) async {
    final (format, size) = await DocumentStore.check(source);
    final name = await _store.add(source, format);
    final now = _now;
    try {
      await _db
          .into(_db.documents)
          .insert(
            DocumentsCompanion.insert(
              id: newId(),
              createdAt: now,
              updatedAt: now,
              vehicleId: vehicleId,
              category: category.wire,
              title: title,
              mimeType: format.mime,
              sizeBytes: size,
              issuedAt: Value(issuedAt?.toUtc()),
              fileName: name,
            ),
          );
    } catch (_) {
      await _store.delete(name);
      rethrow;
    }
  }

  Future<void> update(
    String id, {
    required DocumentCategory category,
    required String title,
    DateTime? issuedAt,
  }) => (_db.update(_db.documents)..where((d) => d.id.equals(id))).write(
    DocumentsCompanion(
      category: Value(category.wire),
      title: Value(title),
      issuedAt: Value(issuedAt?.toUtc()),
      updatedAt: Value(_now),
      dirty: const Value(true),
    ),
  );

  Future<void> delete(Document document) async {
    final now = _now;
    await (_db.update(
      _db.documents,
    )..where((d) => d.id.equals(document.id))).write(
      DocumentsCompanion(
        deletedAt: Value(now),
        updatedAt: Value(now),
        dirty: const Value(true),
      ),
    );
    await _store.delete(document.fileName);
  }

  Future<int> count() async {
    final rows = await (_db.select(
      _db.documents,
    )..where((d) => d.deletedAt.isNull())).get();
    return rows.length;
  }

  /// Entfernt Dateien ohne gültigen Eintrag, etwa nach dem Löschen eines
  /// Fahrzeugs oder einem Abbruch beim Speichern.
  Future<void> cleanUp() async {
    final cars = {
      for (final v in await (_db.select(
        _db.vehicles,
      )..where((v) => v.deletedAt.isNull())).get())
        v.id,
    };
    final keep = <String>{};
    for (final d in await (_db.select(
      _db.documents,
    )..where((d) => d.deletedAt.isNull())).get()) {
      cars.contains(d.vehicleId) ? keep.add(d.fileName) : await delete(d);
    }
    if (!await _store.directory.exists()) return;
    await for (final f in _store.directory.list()) {
      if (f is File && !keep.contains(p.basename(f.path))) await f.delete();
    }
  }
}

extension DocumentX on Document {
  DateTime get sortDate => issuedAt ?? createdAt;
  DocumentCategory get kind => DocumentCategory.parse(category);
  bool get isPdf => mimeType == DocumentFormat.pdf.mime;
}

final documentStoreProvider = Provider<DocumentStore>(
  (ref) =>
      throw UnimplementedError('documentStoreProvider nicht überschrieben'),
);

final documentRepositoryProvider = Provider(
  (ref) => DocumentRepository(
    ref.watch(databaseProvider),
    ref.watch(documentStoreProvider),
    ref.watch(clockProvider),
  ),
);

final documentsProvider = StreamProvider.family<List<Document>, String>(
  (ref, vehicleId) => ref.watch(documentRepositoryProvider).watch(vehicleId),
);

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';
import '../../garage/presentation/vehicle_photo.dart';

enum BackupProblem { invalid, newerVersion }

class BackupException implements Exception {
  const BackupException(this.problem);
  final BackupProblem problem;
}

/// Sicherung aller Nutzerdaten in einer Datei, samt Fahrzeugfotos.
///
/// GPS-Verläufe sind bewusst nicht enthalten: Sie sollen das Gerät nicht
/// verlassen. Die gefahrene Strecke steckt in der Fahrt selbst.
class BackupService {
  BackupService(this._db, this._photos, this._clock);
  final AppDatabase _db;
  final PhotoStore _photos;
  final Clock _clock;

  static const _format = 'autobuddy-backup';
  static const _version = 1;

  /// Nur selbst vergebene Dateinamen. Verhindert, dass eine präparierte
  /// Sicherung Dateien außerhalb des Fotoordners schreibt.
  static final _photoName = RegExp(r'^[0-9a-f-]{36}\.jpg$');

  Future<Uint8List> create() async {
    final tables = <String, Object?>{};
    for (final t in _db.syncedTables) {
      final rows = await _db
          .customSelect(
            'SELECT * FROM ${t.actualTableName} WHERE deleted_at IS NULL',
          )
          .get();
      tables[t.actualTableName] = [
        for (final r in rows) Map.of(r.data)..remove('dirty'),
      ];
    }
    final photos = <String, String>{};
    for (final v in await _db.select(_db.vehicles).get()) {
      final name = v.photoFile;
      if (name == null || v.deletedAt != null) continue;
      final file = _photos.file(name);
      if (await file.exists()) {
        photos[name] = base64Encode(await file.readAsBytes());
      }
    }
    return utf8.encode(
      jsonEncode({
        'format': _format,
        'version': _version,
        'createdAt': _clock().toUtc().toIso8601String(),
        'tables': tables,
        'photos': photos,
      }),
    );
  }

  /// Ersetzt den gesamten Datenbestand. Die Datei wird vollständig geprüft,
  /// bevor etwas gelöscht wird; schlägt das Einspielen fehl, bleibt alles beim
  /// Alten.
  Future<void> restore(Uint8List bytes) async {
    final (rows, photos) = _parse(bytes);

    // Fotos tragen eindeutige Namen und überschreiben daher nichts Fremdes.
    for (final e in photos.entries) {
      final file = _photos.file(e.key);
      await file.parent.create(recursive: true);
      await file.writeAsBytes(e.value);
    }
    final previous = [
      for (final v in await _db.select(_db.vehicles).get()) ?v.photoFile,
    ];

    await _db.transaction(() async {
      await _db.wipe();
      for (final (table, values) in rows) {
        final names = values.keys.toList();
        await _db.customInsert(
          'INSERT INTO ${table.actualTableName} (${names.join(', ')}, dirty) '
          'VALUES (${List.filled(names.length, '?').join(', ')}, 1)',
          variables: [for (final n in names) Variable(values[n])],
          updates: {table},
        );
      }
    });

    for (final name in previous) {
      if (!photos.containsKey(name)) await _photos.delete(name);
    }
  }

  (List<(TableInfo, Map<String, Object?>)>, Map<String, Uint8List>) _parse(
    Uint8List bytes,
  ) {
    try {
      final root = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
      if (root['format'] != _format) throw const FormatException();
      if ((root['version']! as int) > _version) {
        throw const BackupException(BackupProblem.newerVersion);
      }
      final tables = root['tables']! as Map<String, Object?>;
      final ids = <String, Set<String>>{};
      final result = <(TableInfo, Map<String, Object?>)>[];

      // Eltern stehen vor Kindern, deshalb sind Verweise sofort prüfbar.
      for (final t in _db.syncedTables) {
        final seen = ids[t.actualTableName] = {};
        for (final raw in (tables[t.actualTableName] as List?) ?? const []) {
          final row = raw as Map<String, Object?>;
          final values = <String, Object?>{};
          for (final c in t.$columns) {
            if (c.name == 'dirty') continue;
            final value = row[c.name];
            if (!_valid(c, value)) throw const FormatException();
            values[c.name] = value;
          }
          if (!seen.add(values['id']! as String)) throw const FormatException();
          for (final (column, parent) in const [
            ('vehicle_id', 'vehicles'),
            ('expense_id', 'expenses'),
          ]) {
            final ref = values[column];
            if (ref != null && !ids[parent]!.contains(ref)) {
              throw const FormatException();
            }
          }
          result.add((t, values));
        }
      }

      final photos = <String, Uint8List>{};
      for (final e
          in ((root['photos'] as Map<String, Object?>?) ?? const {}).entries) {
        if (!_photoName.hasMatch(e.key)) throw const FormatException();
        photos[e.key] = base64Decode(e.value! as String);
      }
      for (final (_, v) in result) {
        final name = v['photo_file'];
        if (name != null && !photos.containsKey(name)) v['photo_file'] = null;
      }
      return (result, photos);
    } on BackupException {
      rethrow;
    } catch (_) {
      throw const BackupException(BackupProblem.invalid);
    }
  }

  static bool _valid(GeneratedColumn c, Object? value) {
    if (value == null) return c.$nullable;
    return switch (c.type) {
      DriftSqlType.int => value is int,
      DriftSqlType.bool => value == 0 || value == 1,
      DriftSqlType.dateTime =>
        value is String && DateTime.tryParse(value) != null,
      _ => value is String,
    };
  }
}

final backupServiceProvider = Provider(
  (ref) => BackupService(
    ref.watch(databaseProvider),
    ref.watch(photoStoreProvider),
    ref.watch(clockProvider),
  ),
);

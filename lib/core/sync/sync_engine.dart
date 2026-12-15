import 'package:drift/drift.dart';

import '../database/app_database.dart';

typedef RemoteRow = Map<String, Object?>;

/// Zugriff auf den Server. In Tests durch einen Speicher im RAM ersetzt.
abstract interface class RemoteStore {
  /// Legt Zeilen an oder aktualisiert sie anhand ihrer `id`.
  Future<void> upsert(String table, List<RemoteRow> rows);

  /// Eigene Zeilen mit `server_updated_at >= since`, aufsteigend sortiert.
  Future<List<RemoteRow>> changedSince(
    String table,
    DateTime since, {
    required int limit,
    required int offset,
  });
}

/// Gleicht die lokale Datenbank mit dem Server ab.
///
/// * Geräte vergeben UUIDs, Hochladen ist ein Upsert. Wiederholungen nach
///   Verbindungsabbrüchen erzeugen deshalb keine Duplikate.
/// * Bei Konflikten gewinnt die neuere Änderung (`updated_at`). Der Server
///   setzt das per Trigger ebenfalls durch.
/// * Löschungen reisen als `deleted_at`.
class SyncEngine {
  SyncEngine(this._db, this._remote);

  final AppDatabase _db;
  final RemoteStore _remote;

  static const pageSize = 500;

  /// Puffer für Transaktionen, die auf dem Server später sichtbar wurden, als
  /// ihr Zeitstempel vermuten lässt.
  static const _overlap = Duration(minutes: 2);

  static const _localOnly = {'dirty', 'photo_file'};

  Future<void>? _running;

  /// Gleichzeitige Aufrufe teilen sich einen Durchlauf.
  Future<void> sync() => _running ??= _sync().whenComplete(() {
    _running = null;
  });

  Future<void> _sync() async {
    for (final table in _db.syncedTables) {
      await _push(table);
    }
    for (final table in _db.syncedTables) {
      await _pull(table);
    }
  }

  Future<int> pendingCount() async {
    var count = 0;
    for (final t in _db.syncedTables) {
      final row = await _db
          .customSelect(
            'SELECT COUNT(*) AS c FROM ${t.actualTableName} WHERE dirty = 1',
          )
          .getSingle();
      count += row.read<int>('c');
    }
    return count;
  }

  Future<void> _push(TableInfo table) async {
    final name = table.actualTableName;
    while (true) {
      final rows = await _db
          .customSelect(
            'SELECT * FROM $name WHERE dirty = 1 LIMIT $pageSize',
            readsFrom: {table},
          )
          .get();
      if (rows.isEmpty) return;
      await _remote.upsert(name, [
        for (final r in rows) _toRemote(table, r.data),
      ]);
      await _db.transaction(() async {
        for (final r in rows) {
          // Wurde die Zeile währenddessen geändert, bleibt sie markiert.
          await _db.customUpdate(
            'UPDATE $name SET dirty = 0 WHERE id = ?1 AND updated_at = ?2',
            variables: [
              Variable(r.data['id'] as String),
              Variable(r.data['updated_at'] as String),
            ],
          );
        }
      });
      if (rows.length < pageSize) return;
    }
  }

  Future<void> _pull(TableInfo table) async {
    final name = table.actualTableName;
    final cursorKey = 'sync.cursor.$name';
    final stored = await (_db.select(
      _db.appSettings,
    )..where((s) => s.key.equals(cursorKey))).getSingleOrNull();
    final cursor = stored == null
        ? DateTime.utc(2000)
        : DateTime.parse(stored.value);
    var newest = cursor;

    for (var offset = 0; ; offset += pageSize) {
      final rows = await _remote.changedSince(
        name,
        cursor.subtract(_overlap),
        limit: pageSize,
        offset: offset,
      );
      await _db.transaction(() async {
        for (final row in rows) {
          await _apply(table, row);
          final at = DateTime.parse(row['server_updated_at']! as String);
          if (at.isAfter(newest)) newest = at;
        }
      });
      if (rows.length < pageSize) break;
    }
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: cursorKey,
            value: newest.toUtc().toIso8601String(),
          ),
        );
  }

  Future<void> _apply(TableInfo table, RemoteRow row) async {
    final name = table.actualTableName;
    final id = row['id']! as String;
    final local = await _db
        .customSelect(
          'SELECT updated_at, dirty FROM $name WHERE id = ?1',
          variables: [Variable(id)],
        )
        .getSingleOrNull();
    if (local != null && local.data['dirty'] == 1) {
      final localAt = DateTime.parse(local.data['updated_at'] as String);
      final remoteAt = DateTime.parse(row['updated_at']! as String);
      // Eigene, noch nicht hochgeladene Änderung ist neuer: behalten.
      if (!remoteAt.isAfter(localAt)) return;
    }

    final columns = [
      for (final c in table.$columns)
        if (!_localOnly.contains(c.name) && row.containsKey(c.name)) c,
    ];
    final names = [for (final c in columns) c.name];
    await _db.customInsert(
      'INSERT INTO $name (${names.join(', ')}, dirty) '
      'VALUES (${List.filled(names.length, '?').join(', ')}, 0) '
      'ON CONFLICT (id) DO UPDATE SET '
      '${[for (final n in names) '$n = excluded.$n'].join(', ')}, dirty = 0',
      variables: [for (final c in columns) _toLocal(c, row[c.name])],
      updates: {table},
    );
  }

  static RemoteRow _toRemote(TableInfo table, Map<String, dynamic> raw) => {
    for (final c in table.$columns)
      if (!_localOnly.contains(c.name))
        c.name: c.type == DriftSqlType.bool && raw[c.name] != null
            ? raw[c.name] == 1
            : raw[c.name],
  };

  static Variable _toLocal(GeneratedColumn column, Object? value) {
    if (value == null) return const Variable(null);
    return switch (column.type) {
      DriftSqlType.bool => Variable<bool>(value as bool),
      DriftSqlType.dateTime => Variable<DateTime>(
        DateTime.parse(value as String).toUtc(),
      ),
      DriftSqlType.int => Variable<int>((value as num).toInt()),
      _ => Variable<String>(value as String),
    };
  }
}

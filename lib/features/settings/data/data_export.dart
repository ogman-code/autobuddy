import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';

/// Auskunft nach Art. 15 und 20 DSGVO: alle lokal gespeicherten Daten als JSON.
class DataExporter {
  DataExporter(this._db, this._clock);
  final AppDatabase _db;
  final Clock _clock;

  Future<String> toJson() async {
    final tables = <String, Object?>{};
    for (final table in <TableInfo>[..._db.syncedTables, _db.tripPoints]) {
      final name = table.actualTableName;
      final deleted = table.columnsByName.containsKey('deleted_at')
          ? ' WHERE deleted_at IS NULL'
          : '';
      final rows = await _db.customSelect('SELECT * FROM $name$deleted').get();
      tables[name] = [for (final r in rows) Map.of(r.data)..remove('dirty')];
    }
    return const JsonEncoder.withIndent('  ').convert({
      'app': 'AutoBuddy',
      'exportedAt': _clock().toUtc().toIso8601String(),
      'units': {
        '*_m': 'meters',
        '*_minor': 'smallest currency unit',
        'quantity_milli': 'millilitres or grams',
        'energy_wh': 'watt hours',
      },
      'data': tables,
    });
  }
}

final dataExporterProvider = Provider(
  (ref) => DataExporter(ref.watch(databaseProvider), ref.watch(clockProvider)),
);

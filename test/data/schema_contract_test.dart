import 'dart:io';

import 'package:autobuddy/features/documents/domain/document_types.dart';
import 'package:autobuddy/features/expenses/domain/expense_stats.dart';
import 'package:autobuddy/features/garage/data/vehicle_repository.dart';
import 'package:autobuddy/features/mileage/domain/odometer_calculator.dart';
import 'package:autobuddy/features/trips/data/trip_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_env.dart';

/// Lokales und Serverschema werden getrennt gepflegt. Weichen sie ab, schlüge
/// der Abgleich erst beim Nutzer fehl.
void main() {
  final sql = Directory('supabase/migrations')
      .listSync()
      .whereType<File>()
      .map((f) => f.readAsStringSync().replaceAll('\r\n', '\n'))
      .join('\n');
  String table(String name) => RegExp(
    'create table public\\.$name \\((.*?)\n\\);',
    dotAll: true,
  ).firstMatch(sql)!.group(1)!;

  test('jede synchronisierte Spalte existiert auf dem Server', () async {
    final db = memoryDatabase();
    addTearDown(db.close);
    for (final t in db.syncedTables) {
      final definition = table(t.actualTableName);
      for (final c in t.$columns) {
        if (c.name == 'dirty' || c.name == 'photo_file') continue;
        expect(
          RegExp('^  ${c.name} ', multiLine: true).hasMatch(definition),
          isTrue,
          reason: '${t.actualTableName}.${c.name}',
        );
      }
    }
  });

  test('der Server kennt alle Werte der App', () {
    void check(String name, Iterable<Enum> values) {
      for (final v in values) {
        expect(table(name), contains("'${v.name}'"), reason: '$name: $v');
      }
    }

    check('vehicles', FuelType.values);
    check('trips', TripStatus.values);
    check('trips', TripCategory.values);
    check('trips', TripRejection.values);
    check('trips', MileageSource.values);
    check('expenses', ExpenseCategory.values);
    check('expenses', Recurrence.values);
    for (final c in DocumentCategory.values) {
      expect(table('documents'), contains("'${c.wire}'"));
    }
    for (final f in DocumentFormat.values) {
      expect(table('documents'), contains("'${f.mime}'"));
    }
    expect(table('documents'), contains('$maxDocumentBytes'));
  });
}

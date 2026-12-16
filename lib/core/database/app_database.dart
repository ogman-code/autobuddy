import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

/// Spalten, die jede synchronisierte Tabelle trägt.
///
/// `id` wird auf dem Gerät erzeugt (UUID), damit wiederholtes Hochladen
/// derselben Zeile idempotent ist. `deletedAt` ist ein Grabstein, damit
/// Löschungen andere Geräte erreichen. `dirty` bleibt lokal.
mixin SyncColumns on Table {
  TextColumn get id => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  BoolColumn get dirty => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

class Vehicles extends Table with SyncColumns {
  TextColumn get make => text()();
  TextColumn get model => text()();
  IntColumn get modelYear => integer().nullable()();
  DateTimeColumn get firstRegistration => dateTime().nullable()();
  TextColumn get plate => text().nullable()();
  TextColumn get vin => text().nullable()();
  TextColumn get fuelType => text()();
  TextColumn get engine => text().nullable()();
  IntColumn get powerKw => integer().nullable()();
  DateTimeColumn get purchaseDate => dateTime().nullable()();
  IntColumn get purchasePriceMinor => integer().nullable()();
  TextColumn get color => text().nullable()();

  /// Dateiname im App-Verzeichnis. Nur lokal, wird nicht synchronisiert.
  TextColumn get photoFile => text().nullable()();
}

/// Abgelesene Tachostände. Der geschätzte Stand wird daraus berechnet und
/// nirgends gespeichert, siehe `OdometerCalculator`.
class MileageRecords extends Table with SyncColumns {
  TextColumn get vehicleId => text().references(Vehicles, #id)();
  IntColumn get readingM => integer()();
  DateTimeColumn get recordedAt => dateTime()();
  TextColumn get source => text()();

  /// Schätzung unmittelbar vor dieser Ablesung, für die Korrekturhistorie.
  IntColumn get previousEstimateM => integer().nullable()();
}

class Trips extends Table with SyncColumns {
  TextColumn get vehicleId => text().nullable().references(Vehicles, #id)();
  TextColumn get suggestedVehicleId => text().nullable()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime()();
  IntColumn get distanceM => integer()();
  TextColumn get startLabel => text().nullable()();
  TextColumn get endLabel => text().nullable()();
  TextColumn get category => text()();
  TextColumn get source => text()();
  TextColumn get status => text()();
  TextColumn get rejectionReason => text().nullable()();
  TextColumn get note => text().nullable()();
}

/// GPS-Punkte. Bleiben immer auf dem Gerät und werden ohne Einwilligung nach
/// Fahrtende gelöscht.
class TripPoints extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get tripId => text()();
  RealColumn get latitude => real()();
  RealColumn get longitude => real()();
  RealColumn get accuracyM => real()();
  RealColumn get speedMps => real().nullable()();
  DateTimeColumn get recordedAt => dateTime()();
}

class MaintenanceTasks extends Table with SyncColumns {
  TextColumn get vehicleId => text().references(Vehicles, #id)();
  TextColumn get type => text()();
  TextColumn get title => text().nullable()();
  IntColumn get intervalMonths => integer().nullable()();
  IntColumn get intervalM => integer().nullable()();
  DateTimeColumn get fixedDueDate => dateTime().nullable()();
  DateTimeColumn get lastDoneAt => dateTime().nullable()();
  IntColumn get lastDoneM => integer().nullable()();
}

class MaintenanceRecords extends Table with SyncColumns {
  TextColumn get vehicleId => text().references(Vehicles, #id)();
  TextColumn get taskId => text().nullable()();
  TextColumn get type => text()();
  TextColumn get title => text().nullable()();
  DateTimeColumn get doneAt => dateTime()();
  IntColumn get odometerM => integer().nullable()();
  TextColumn get note => text().nullable()();
}

class Expenses extends Table with SyncColumns {
  TextColumn get vehicleId => text().references(Vehicles, #id)();
  TextColumn get category => text()();
  IntColumn get amountMinor => integer()();
  TextColumn get currency => text()();
  DateTimeColumn get occurredAt => dateTime()();
  TextColumn get recurrence => text().withDefault(const Constant('none'))();
  DateTimeColumn get recurrenceEnd => dateTime().nullable()();
  TextColumn get note => text().nullable()();
}

/// Ergänzt eine Ausgabe der Kategorie „Tanken“. `quantityMilli` sind
/// Milliliter oder, bei CNG, Gramm.
class FuelLogs extends Table with SyncColumns {
  TextColumn get vehicleId => text().references(Vehicles, #id)();
  TextColumn get expenseId => text().references(Expenses, #id)();
  DateTimeColumn get filledAt => dateTime()();
  IntColumn get quantityMilli => integer()();
  TextColumn get unit => text()();
  BoolColumn get isFull => boolean()();
  IntColumn get odometerM => integer().nullable()();
}

class ChargingLogs extends Table with SyncColumns {
  TextColumn get vehicleId => text().references(Vehicles, #id)();
  TextColumn get expenseId => text().references(Expenses, #id)();
  DateTimeColumn get chargedAt => dateTime()();
  IntColumn get energyWh => integer()();
  BoolColumn get isFull => boolean()();
  IntColumn get odometerM => integer().nullable()();
}

/// Dokumente der Fahrzeugakte. Bleiben vorerst auf dem Gerät: Der Abgleich
/// überträgt nur Zeilen, keine Dateien. `category` und `mimeType` verwenden
/// schon die Werte des Servers.
class Documents extends Table with SyncColumns {
  TextColumn get vehicleId => text().references(Vehicles, #id)();
  TextColumn get category => text()();
  TextColumn get title => text()();
  TextColumn get mimeType => text()();
  IntColumn get sizeBytes => integer()();

  /// Datum auf dem Dokument, nicht das der Ablage.
  DateTimeColumn get issuedAt => dateTime().nullable()();

  /// Dateiname im Dokumentenordner der App.
  TextColumn get fileName => text()();
}

/// Nachweis über erteilte und widerrufene Einwilligungen. Wird nur ergänzt.
class ConsentRecords extends Table with SyncColumns {
  TextColumn get kind => text()();
  BoolColumn get granted => boolean()();
  TextColumn get policyVersion => text()();
  DateTimeColumn get decidedAt => dateTime()();
}

/// Lokale Schlüssel-Wert-Ablage für Einstellungen und Sync-Cursor.
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(
  tables: [
    Vehicles,
    MileageRecords,
    Trips,
    TripPoints,
    MaintenanceTasks,
    MaintenanceRecords,
    Expenses,
    FuelLogs,
    ChargingLogs,
    Documents,
    ConsentRecords,
    AppSettings,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  AppDatabase.onDevice() : super(driftDatabase(name: 'autobuddy'));

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      for (final table in [
        'mileage_records',
        'trips',
        'maintenance_tasks',
        'maintenance_records',
        'expenses',
        'fuel_logs',
        'charging_logs',
        'documents',
      ]) {
        await customStatement(
          'CREATE INDEX idx_${table}_vehicle ON $table (vehicle_id)',
        );
      }
      await customStatement(
        'CREATE INDEX idx_trip_points_trip ON trip_points (trip_id)',
      );
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(documents);
        await customStatement(
          'CREATE INDEX idx_documents_vehicle ON documents (vehicle_id)',
        );
      }
    },
  );

  /// Reihenfolge für das Hochladen: Eltern vor Kindern, damit die
  /// Fremdschlüssel auf dem Server erfüllt sind.
  List<TableInfo<Table, Object?>> get syncedTables => [
    vehicles,
    mileageRecords,
    trips,
    maintenanceTasks,
    maintenanceRecords,
    expenses,
    fuelLogs,
    chargingLogs,
    consentRecords,
  ];

  /// Alle Nutzerdaten für Sicherung, Auskunft und Löschung, auch die, die nur
  /// auf dem Gerät liegen. Eltern ebenfalls vor Kindern.
  List<TableInfo<Table, Object?>> get userTables => [
    ...syncedTables,
    documents,
  ];

  /// Entfernt sämtliche Nutzerdaten. Geräteeinstellungen wie Sprache und
  /// Design bleiben erhalten, wenn [keepPreferences] gesetzt ist.
  Future<void> wipe({bool keepPreferences = true}) => transaction(() async {
    await delete(tripPoints).go();
    for (final table in userTables.reversed) {
      await delete(table).go();
    }
    if (keepPreferences) {
      await (delete(appSettings)..where(
            (s) =>
                s.key.like('sync.%') |
                s.key.equals('selectedVehicle') |
                s.key.equals('activeRecording'),
          ))
          .go();
    } else {
      await delete(appSettings).go();
    }
  });
}

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';
import '../../mileage/domain/odometer_calculator.dart';
import '../../settings/data/settings_controller.dart';
import '../../trips/data/trip_repository.dart';

enum FuelType {
  petrol,
  diesel,
  hybrid,
  phev,
  electric,
  lpg,
  cng;

  static FuelType parse(String v) => values.asNameMap()[v] ?? FuelType.petrol;

  bool get canRefuel => this != electric;
  bool get canCharge => this == electric || this == phev;
}

extension VehicleX on Vehicle {
  String get displayName => '$make $model';
  FuelType get fuel => FuelType.parse(fuelType);
}

class VehicleRepository {
  VehicleRepository(this._db, this._clock);
  final AppDatabase _db;
  final Clock _clock;

  DateTime get _now => _clock().toUtc();

  Stream<List<Vehicle>> watchAll() =>
      (_db.select(_db.vehicles)
            ..where((v) => v.deletedAt.isNull())
            ..orderBy([(v) => OrderingTerm(expression: v.createdAt)]))
          .watch();

  Stream<List<MileageRecord>> watchReadings(String vehicleId) =>
      (_db.select(
            _db.mileageRecords,
          )..where((r) => r.vehicleId.equals(vehicleId) & r.deletedAt.isNull()))
          .watch()
          .map(
            (rows) =>
                rows..sort((a, b) => b.recordedAt.compareTo(a.recordedAt)),
          );

  /// Legt ein Fahrzeug samt erstem Tachostand in einer Transaktion an.
  Future<String> create(VehiclesCompanion data, {required int odometerM}) =>
      _db.transaction(() async {
        final id = newId();
        final now = _now;
        await _db
            .into(_db.vehicles)
            .insert(
              data.copyWith(
                id: Value(id),
                createdAt: Value(now),
                updatedAt: Value(now),
              ),
            );
        await addReading(id, odometerM);
        return id;
      });

  Future<void> update(String id, VehiclesCompanion data) =>
      (_db.update(_db.vehicles)..where((v) => v.id.equals(id))).write(
        data.copyWith(updatedAt: Value(_now), dirty: const Value(true)),
      );

  /// Speichert eine Ablesung. Die bisherige Schätzung wird in derselben
  /// Transaktion ermittelt, damit die Historie zum Datenstand passt.
  Future<void> addReading(
    String vehicleId,
    int readingM, {
    MileageSource source = MileageSource.manual,
    DateTime? at,
  }) => _db.transaction(() async {
    final now = _now;
    final previous = await currentEstimate(vehicleId);
    await _db
        .into(_db.mileageRecords)
        .insert(
          MileageRecordsCompanion.insert(
            id: newId(),
            createdAt: now,
            updatedAt: now,
            vehicleId: vehicleId,
            readingM: readingM,
            recordedAt: (at ?? now).toUtc(),
            source: source.name,
            previousEstimateM: Value(previous?.estimatedM),
          ),
        );
  });

  Future<OdometerEstimate?> currentEstimate(String vehicleId) async {
    final readings =
        await (_db.select(_db.mileageRecords)..where(
              (r) => r.vehicleId.equals(vehicleId) & r.deletedAt.isNull(),
            ))
            .get();
    final trips =
        await (_db.select(_db.trips)..where(
              (t) =>
                  t.vehicleId.equals(vehicleId) &
                  t.deletedAt.isNull() &
                  t.status.equals(TripStatus.confirmed.name),
            ))
            .get();
    return OdometerCalculator.estimate(
      readings: readings.map(toReading),
      trips: trips.map(toCountedTrip),
    );
  }

  /// Löscht das Fahrzeug mit allem, was daran hängt, als Grabsteine.
  Future<void> delete(String id) => _db.transaction(() async {
    final now = _now;
    final tripIds = (await (_db.select(
      _db.trips,
    )..where((t) => t.vehicleId.equals(id))).get()).map((t) => t.id).toList();
    await (_db.delete(
      _db.tripPoints,
    )..where((p) => p.tripId.isIn(tripIds))).go();
    for (final table in _db.syncedTables) {
      final name = table.actualTableName;
      final column = name == 'vehicles' ? 'id' : 'vehicle_id';
      if (!table.columnsByName.containsKey(column)) continue;
      await _db.customUpdate(
        'UPDATE $name SET deleted_at = ?1, updated_at = ?1, dirty = 1 '
        'WHERE $column = ?2 AND deleted_at IS NULL',
        variables: [Variable(now), Variable(id)],
        updates: {table},
      );
    }
  });
}

OdometerReading toReading(MileageRecord r) => OdometerReading(
  id: r.id,
  readingM: r.readingM,
  recordedAt: r.recordedAt,
  source: MileageSource.parse(r.source),
);

final vehicleRepositoryProvider = Provider(
  (ref) =>
      VehicleRepository(ref.watch(databaseProvider), ref.watch(clockProvider)),
);

final vehiclesProvider = StreamProvider<List<Vehicle>>(
  (ref) => ref.watch(vehicleRepositoryProvider).watchAll(),
);

/// Aktives Fahrzeug: das gewählte oder, falls gelöscht, das erste.
final activeVehicleProvider = Provider<AsyncValue<Vehicle?>>((ref) {
  final selected = ref.watch(settingsProvider.select((s) => s.selectedVehicle));
  return ref.watch(vehiclesProvider).whenData((list) {
    for (final v in list) {
      if (v.id == selected) return v;
    }
    return list.firstOrNull;
  });
});

final vehicleByIdProvider = Provider.family<AsyncValue<Vehicle?>, String>(
  (ref, id) => ref
      .watch(vehiclesProvider)
      .whenData((l) => l.where((v) => v.id == id).firstOrNull),
);

final readingsProvider = StreamProvider.family<List<MileageRecord>, String>(
  (ref, id) => ref.watch(vehicleRepositoryProvider).watchReadings(id),
);

/// Geschätzter Stand. Ändert sich automatisch mit Fahrten und Ablesungen.
final odometerProvider = Provider.family<OdometerEstimate?, String>((ref, id) {
  final readings = ref.watch(readingsProvider(id)).value;
  if (readings == null) return null;
  return OdometerCalculator.estimate(
    readings: readings.map(toReading),
    trips: ref.watch(confirmedTripsProvider(id)).map(toCountedTrip),
  );
});

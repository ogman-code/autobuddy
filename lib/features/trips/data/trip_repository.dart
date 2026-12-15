import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';
import '../../mileage/domain/odometer_calculator.dart';

enum TripStatus {
  pending,
  confirmed,
  rejected;

  static TripStatus parse(String v) => values.asNameMap()[v] ?? pending;
}

enum TripCategory {
  private,
  business,
  commute,
  other;

  static TripCategory parse(String v) => values.asNameMap()[v] ?? private;
}

enum TripRejection { otherVehicle, publicTransport, ignored }

class TripRepository {
  TripRepository(this._db, this._clock);
  final AppDatabase _db;
  final Clock _clock;

  DateTime get _now => _clock().toUtc();

  Stream<List<Trip>> watchAll() =>
      (_db.select(_db.trips)..where((t) => t.deletedAt.isNull())).watch().map(
        (rows) => rows..sort((a, b) => b.startedAt.compareTo(a.startedAt)),
      );

  /// Legt eine Fahrt an. Eine bereits vorhandene ID wird ignoriert, damit ein
  /// wiederholter Abschluss derselben Aufzeichnung nichts verdoppelt.
  Future<void> add({
    String? id,
    String? vehicleId,
    String? suggestedVehicleId,
    required DateTime startedAt,
    required DateTime endedAt,
    required int distanceM,
    required TripStatus status,
    required MileageSource source,
    TripCategory category = TripCategory.private,
    String? startLabel,
    String? endLabel,
    String? note,
  }) {
    if (status == TripStatus.confirmed && vehicleId == null) {
      throw ArgumentError('Eine bestätigte Fahrt braucht ein Fahrzeug.');
    }
    final now = _now;
    return _db
        .into(_db.trips)
        .insert(
          TripsCompanion.insert(
            id: id ?? newId(),
            createdAt: now,
            updatedAt: now,
            vehicleId: Value(vehicleId),
            suggestedVehicleId: Value(suggestedVehicleId),
            startedAt: startedAt.toUtc(),
            endedAt: endedAt.toUtc(),
            distanceM: distanceM,
            startLabel: Value(startLabel),
            endLabel: Value(endLabel),
            category: category.name,
            source: source.name,
            status: status.name,
            note: Value(note),
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  Future<void> _write(String id, TripsCompanion data) =>
      (_db.update(_db.trips)..where((t) => t.id.equals(id))).write(
        data.copyWith(updatedAt: Value(_now), dirty: const Value(true)),
      );

  Future<void> update(String id, TripsCompanion data) => _write(id, data);

  Future<void> confirm(String id, String vehicleId) => _write(
    id,
    TripsCompanion(
      vehicleId: Value(vehicleId),
      status: Value(TripStatus.confirmed.name),
      rejectionReason: const Value(null),
    ),
  );

  /// Die Fahrt bleibt im Fahrtenbuch, zählt aber für kein Fahrzeug.
  Future<void> reject(String id, TripRejection reason) => _write(
    id,
    TripsCompanion(
      vehicleId: const Value(null),
      status: Value(TripStatus.rejected.name),
      rejectionReason: Value(reason.name),
    ),
  );

  Future<void> delete(String id) => _db.transaction(() async {
    await (_db.delete(_db.tripPoints)..where((p) => p.tripId.equals(id))).go();
    await _write(id, TripsCompanion(deletedAt: Value(_now)));
  });

  Future<bool> hasOverlap({
    required String vehicleId,
    required DateTime start,
    required DateTime end,
    String? exceptId,
  }) async {
    final rows =
        await (_db.select(_db.trips)..where(
              (t) =>
                  t.vehicleId.equals(vehicleId) &
                  t.deletedAt.isNull() &
                  t.status.equals(TripStatus.confirmed.name),
            ))
            .get();
    return rows.any(
      (t) =>
          t.id != exceptId &&
          t.startedAt.isBefore(end) &&
          t.endedAt.isAfter(start),
    );
  }

  /// Entfernt Streckenverläufe nach Ablauf der Aufbewahrungsfrist.
  Future<void> purgeRoutes({required int olderThanDays}) async {
    final limit = _now.subtract(Duration(days: olderThanDays));
    final old = (await _db.select(_db.trips).get())
        .where((t) => t.endedAt.isBefore(limit))
        .map((t) => t.id)
        .toList();
    await (_db.delete(_db.tripPoints)..where((p) => p.tripId.isIn(old))).go();
  }
}

CountedTrip toCountedTrip(Trip t) => CountedTrip(
  id: t.id,
  startedAt: t.startedAt,
  endedAt: t.endedAt,
  distanceM: t.distanceM,
  source: MileageSource.parse(t.source),
);

final tripRepositoryProvider = Provider(
  (ref) =>
      TripRepository(ref.watch(databaseProvider), ref.watch(clockProvider)),
);

final tripsProvider = StreamProvider<List<Trip>>(
  (ref) => ref.watch(tripRepositoryProvider).watchAll(),
);

final confirmedTripsProvider = Provider.family<List<Trip>, String>(
  (ref, vehicleId) => [
    for (final t in ref.watch(tripsProvider).value ?? const <Trip>[])
      if (t.vehicleId == vehicleId && t.status == TripStatus.confirmed.name) t,
  ],
);

final pendingTripsProvider = Provider<List<Trip>>(
  (ref) => [
    for (final t in ref.watch(tripsProvider).value ?? const <Trip>[])
      if (t.status == TripStatus.pending.name) t,
  ],
);

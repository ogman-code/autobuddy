import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';
import '../../garage/data/vehicle_repository.dart';
import '../domain/expense_stats.dart';

/// Tank- oder Ladedaten zu einer Ausgabe.
class EnergyInput {
  const EnergyInput({
    required this.quantityMilli,
    required this.isFull,
    this.odometerM,
    this.unit = 'l',
  });

  final int quantityMilli;
  final bool isFull;
  final int? odometerM;

  /// `l` oder `kg` beim Tanken, beim Laden ohne Bedeutung.
  final String unit;
}

class ExpenseRepository {
  ExpenseRepository(this._db, this._clock, this._vehicles);
  final AppDatabase _db;
  final Clock _clock;
  final VehicleRepository _vehicles;

  DateTime get _now => _clock().toUtc();

  Stream<List<Expense>> watchAll() =>
      (_db.select(
        _db.expenses,
      )..where((e) => e.deletedAt.isNull())).watch().map(
        (rows) => rows..sort((a, b) => b.occurredAt.compareTo(a.occurredAt)),
      );

  Stream<List<FuelLog>> watchFuel(String vehicleId) =>
      (_db.select(
            _db.fuelLogs,
          )..where((f) => f.vehicleId.equals(vehicleId) & f.deletedAt.isNull()))
          .watch();

  Stream<List<ChargingLog>> watchCharging(String vehicleId) =>
      (_db.select(
            _db.chargingLogs,
          )..where((f) => f.vehicleId.equals(vehicleId) & f.deletedAt.isNull()))
          .watch();

  Future<EnergyInput?> energyOf(String expenseId) async {
    final fuel =
        await (_db.select(_db.fuelLogs)..where(
              (f) => f.expenseId.equals(expenseId) & f.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    if (fuel != null) {
      return EnergyInput(
        quantityMilli: fuel.quantityMilli,
        isFull: fuel.isFull,
        odometerM: fuel.odometerM,
        unit: fuel.unit,
      );
    }
    final charge =
        await (_db.select(_db.chargingLogs)..where(
              (f) => f.expenseId.equals(expenseId) & f.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    return charge == null
        ? null
        : EnergyInput(
            quantityMilli: charge.energyWh,
            isFull: charge.isFull,
            odometerM: charge.odometerM,
          );
  }

  /// Speichert eine Ausgabe samt Tank- oder Ladedaten. Das Protokoll trägt die
  /// ID der Ausgabe, deshalb gibt es je Ausgabe höchstens eines.
  Future<void> save({
    String? id,
    required String vehicleId,
    required ExpenseCategory category,
    required int amountMinor,
    required String currency,
    required DateTime occurredAt,
    Recurrence recurrence = Recurrence.none,
    DateTime? recurrenceEnd,
    String? note,
    EnergyInput? energy,
  }) => _db.transaction(() async {
    final now = _now;
    final expenseId = id ?? newId();
    final at = occurredAt.toUtc();
    final data = ExpensesCompanion(
      vehicleId: Value(vehicleId),
      category: Value(category.name),
      amountMinor: Value(amountMinor),
      currency: Value(currency),
      occurredAt: Value(at),
      recurrence: Value(recurrence.name),
      recurrenceEnd: Value(recurrenceEnd?.toUtc()),
      note: Value(note),
      updatedAt: Value(now),
      dirty: const Value(true),
    );
    if (id == null) {
      await _db
          .into(_db.expenses)
          .insert(data.copyWith(id: Value(expenseId), createdAt: Value(now)));
    } else {
      await (_db.update(
        _db.expenses,
      )..where((e) => e.id.equals(id))).write(data);
    }

    if (energy != null && category == ExpenseCategory.fuel) {
      await _removeLog('charging_logs', _db.chargingLogs, expenseId);
      await _db
          .into(_db.fuelLogs)
          .insertOnConflictUpdate(
            FuelLogsCompanion.insert(
              id: expenseId,
              createdAt: now,
              updatedAt: now,
              deletedAt: const Value(null),
              dirty: const Value(true),
              vehicleId: vehicleId,
              expenseId: expenseId,
              filledAt: at,
              quantityMilli: energy.quantityMilli,
              unit: energy.unit,
              isFull: energy.isFull,
              odometerM: Value(energy.odometerM),
            ),
          );
    } else if (energy != null && category == ExpenseCategory.charging) {
      await _removeLog('fuel_logs', _db.fuelLogs, expenseId);
      await _db
          .into(_db.chargingLogs)
          .insertOnConflictUpdate(
            ChargingLogsCompanion.insert(
              id: expenseId,
              createdAt: now,
              updatedAt: now,
              deletedAt: const Value(null),
              dirty: const Value(true),
              vehicleId: vehicleId,
              expenseId: expenseId,
              chargedAt: at,
              energyWh: energy.quantityMilli,
              isFull: energy.isFull,
              odometerM: Value(energy.odometerM),
            ),
          );
    } else {
      await _removeLog('fuel_logs', _db.fuelLogs, expenseId);
      await _removeLog('charging_logs', _db.chargingLogs, expenseId);
    }

    // Ein an der Zapfsäule abgelesener Tachostand ist eine echte Ablesung.
    // Ältere Belege dürfen einen neueren Stand nicht überholen.
    final reading = energy?.odometerM;
    if (id == null && reading != null) {
      final current = await _vehicles.currentEstimate(vehicleId);
      if (current == null ||
          (at.isAfter(current.anchor.recordedAt) &&
              reading >= current.anchor.readingM)) {
        await _vehicles.addReading(vehicleId, reading, at: at);
      }
    }
  });

  Future<void> _removeLog(String name, TableInfo table, String expenseId) =>
      _db.customUpdate(
        'UPDATE $name SET deleted_at = ?1, updated_at = ?1, dirty = 1 '
        'WHERE expense_id = ?2 AND deleted_at IS NULL',
        variables: [Variable(_now), Variable(expenseId)],
        updates: {table},
      );

  Future<void> delete(String id) => _db.transaction(() async {
    await _removeLog('fuel_logs', _db.fuelLogs, id);
    await _removeLog('charging_logs', _db.chargingLogs, id);
    await (_db.update(_db.expenses)..where((e) => e.id.equals(id))).write(
      ExpensesCompanion(
        deletedAt: Value(_now),
        updatedAt: Value(_now),
        dirty: const Value(true),
      ),
    );
  });
}

extension ExpenseX on Expense {
  CostEntry get entry => CostEntry(
    category: ExpenseCategory.parse(category),
    amountMinor: amountMinor,
    at: occurredAt.toLocal(),
    recurrence: Recurrence.parse(recurrence),
    recurrenceEnd: recurrenceEnd?.toLocal(),
  );
}

final expenseRepositoryProvider = Provider(
  (ref) => ExpenseRepository(
    ref.watch(databaseProvider),
    ref.watch(clockProvider),
    ref.watch(vehicleRepositoryProvider),
  ),
);

final allExpensesProvider = StreamProvider<List<Expense>>(
  (ref) => ref.watch(expenseRepositoryProvider).watchAll(),
);

final vehicleExpensesProvider = Provider.family<List<Expense>, String>(
  (ref, id) => [
    for (final e in ref.watch(allExpensesProvider).value ?? const <Expense>[])
      if (e.vehicleId == id) e,
  ],
);

final fuelConsumptionProvider =
    StreamProvider.family<List<ConsumptionPoint>, String>(
      (ref, id) => ref
          .watch(expenseRepositoryProvider)
          .watchFuel(id)
          .map(
            (logs) => Consumption.points([
              for (final l in logs)
                EnergyFill(
                  at: l.filledAt,
                  quantityMilli: l.quantityMilli,
                  isFull: l.isFull,
                  odometerM: l.odometerM,
                ),
            ]),
          ),
    );

final powerConsumptionProvider =
    StreamProvider.family<List<ConsumptionPoint>, String>(
      (ref, id) => ref
          .watch(expenseRepositoryProvider)
          .watchCharging(id)
          .map(
            (logs) => Consumption.points([
              for (final l in logs)
                EnergyFill(
                  at: l.chargedAt,
                  quantityMilli: l.energyWh,
                  isFull: l.isFull,
                  odometerM: l.odometerM,
                ),
            ]),
          ),
    );

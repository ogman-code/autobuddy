import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';
import '../../expenses/data/expense_repository.dart';
import '../../expenses/domain/expense_stats.dart';
import '../../garage/data/vehicle_repository.dart';
import '../domain/maintenance_schedule.dart';

class MaintenanceRepository {
  MaintenanceRepository(this._db, this._clock, this._expenses);
  final AppDatabase _db;
  final Clock _clock;
  final ExpenseRepository _expenses;

  DateTime get _now => _clock().toUtc();

  Stream<List<MaintenanceTask>> watchTasks() => (_db.select(
    _db.maintenanceTasks,
  )..where((t) => t.deletedAt.isNull())).watch();

  Stream<List<MaintenanceRecord>> watchRecords(String vehicleId) =>
      (_db.select(
            _db.maintenanceRecords,
          )..where((r) => r.vehicleId.equals(vehicleId) & r.deletedAt.isNull()))
          .watch()
          .map((rows) => rows..sort((a, b) => b.doneAt.compareTo(a.doneAt)));

  Future<void> save({
    String? id,
    required String vehicleId,
    required MaintenanceType type,
    String? title,
    required MaintenancePlan plan,
  }) {
    final now = _now;
    final data = MaintenanceTasksCompanion(
      vehicleId: Value(vehicleId),
      type: Value(type.name),
      title: Value(title),
      intervalMonths: Value(plan.intervalMonths),
      intervalM: Value(plan.intervalM),
      fixedDueDate: Value(plan.fixedDueDate?.toUtc()),
      lastDoneAt: Value(plan.lastDoneAt?.toUtc()),
      lastDoneM: Value(plan.lastDoneM),
      updatedAt: Value(now),
      dirty: const Value(true),
    );
    return id == null
        ? _db
              .into(_db.maintenanceTasks)
              .insert(data.copyWith(id: Value(newId()), createdAt: Value(now)))
        : (_db.update(
            _db.maintenanceTasks,
          )..where((t) => t.id.equals(id))).write(data);
  }

  /// Trägt eine erledigte Wartung ein: Historie, neuer Ausgangspunkt für das
  /// Intervall und, falls angegeben, die Kosten. Alles oder nichts.
  Future<void> complete(
    MaintenanceTask task, {
    required DateTime doneAt,
    int? odometerM,
    DateTime? nextFixedDate,
    int? costMinor,
    required String currency,
    String? note,
  }) => _db.transaction(() async {
    final now = _now;
    await _db
        .into(_db.maintenanceRecords)
        .insert(
          MaintenanceRecordsCompanion.insert(
            id: newId(),
            createdAt: now,
            updatedAt: now,
            vehicleId: task.vehicleId,
            taskId: Value(task.id),
            type: task.type,
            title: Value(task.title),
            doneAt: doneAt.toUtc(),
            odometerM: Value(odometerM),
            note: Value(note),
          ),
        );
    await (_db.update(
      _db.maintenanceTasks,
    )..where((t) => t.id.equals(task.id))).write(
      MaintenanceTasksCompanion(
        lastDoneAt: Value(doneAt.toUtc()),
        lastDoneM: Value(odometerM ?? task.lastDoneM),
        fixedDueDate: Value(nextFixedDate?.toUtc()),
        updatedAt: Value(now),
        dirty: const Value(true),
      ),
    );
    if (costMinor != null && costMinor > 0) {
      await _expenses.save(
        vehicleId: task.vehicleId,
        category: switch (MaintenanceType.parse(task.type)) {
          MaintenanceType.tuv => ExpenseCategory.tuv,
          MaintenanceType.inspection => ExpenseCategory.inspection,
          MaintenanceType.tyreChange ||
          MaintenanceType.tyreTread => ExpenseCategory.tyres,
          _ => ExpenseCategory.repair,
        },
        amountMinor: costMinor,
        currency: currency,
        occurredAt: doneAt,
        note: task.title,
      );
    }
  });

  Future<void> delete(String id) =>
      (_db.update(_db.maintenanceTasks)..where((t) => t.id.equals(id))).write(
        MaintenanceTasksCompanion(
          deletedAt: Value(_now),
          updatedAt: Value(_now),
          dirty: const Value(true),
        ),
      );
}

class TaskWithDue {
  const TaskWithDue(this.task, this.due);
  final MaintenanceTask task;
  final MaintenanceDue due;
  MaintenanceType get type => MaintenanceType.parse(task.type);
}

extension MaintenanceTaskX on MaintenanceTask {
  MaintenancePlan get plan => MaintenancePlan(
    intervalMonths: intervalMonths,
    intervalM: intervalM,
    fixedDueDate: fixedDueDate?.toLocal(),
    lastDoneAt: lastDoneAt?.toLocal(),
    lastDoneM: lastDoneM,
  );
}

final maintenanceRepositoryProvider = Provider(
  (ref) => MaintenanceRepository(
    ref.watch(databaseProvider),
    ref.watch(clockProvider),
    ref.watch(expenseRepositoryProvider),
  ),
);

final allTasksProvider = StreamProvider<List<MaintenanceTask>>(
  (ref) => ref.watch(maintenanceRepositoryProvider).watchTasks(),
);

/// Wartungen eines Fahrzeugs mit berechneter Fälligkeit, Dringendes zuerst.
final vehicleTasksProvider = Provider.family<List<TaskWithDue>, String>((
  ref,
  vehicleId,
) {
  final odometer = ref.watch(odometerProvider(vehicleId));
  final now = ref.watch(clockProvider)();
  return [
    for (final t
        in ref.watch(allTasksProvider).value ?? const <MaintenanceTask>[])
      if (t.vehicleId == vehicleId)
        TaskWithDue(
          t,
          MaintenanceSchedule.evaluate(
            t.plan,
            now: now,
            odometerM: odometer?.estimatedM,
          ),
        ),
  ]..sort((a, b) => MaintenanceSchedule.compare(a.due, b.due));
});

final maintenanceRecordsProvider =
    StreamProvider.family<List<MaintenanceRecord>, String>(
      (ref, id) => ref.watch(maintenanceRepositoryProvider).watchRecords(id),
    );

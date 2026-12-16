import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format/formatters.dart';
import '../../../l10n/app_localizations.dart';
import '../../garage/data/vehicle_repository.dart';
import '../../maintenance/data/maintenance_repository.dart';
import '../../maintenance/domain/maintenance_schedule.dart';
import '../../maintenance/presentation/maintenance_labels.dart';
import '../../settings/data/settings_controller.dart';
import '../../tracking/data/trip_recorder.dart';
import '../../tracking/domain/tracking_state_machine.dart';

/// Anzeigen außerhalb der App: Widget und Live-Aktivität. Bisher nur iOS.
abstract interface class SurfaceService {
  /// `null` leert das Widget, etwa nach dem Löschen aller Daten.
  Future<void> updateWidget(String? json);

  /// `null` beendet die Live-Aktivität.
  Future<void> updateTrip(Map<String, Object>? trip);
}

class PlatformSurfaces implements SurfaceService {
  static const _channel = MethodChannel('autobuddy/surfaces');

  Future<void> _send(String method, Object? value) async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    await _channel.invokeMethod<void>(method, value);
  }

  @override
  Future<void> updateWidget(String? json) => _send('widget', json);
  @override
  Future<void> updateTrip(Map<String, Object>? trip) => _send('trip', trip);
}

final surfaceServiceProvider = Provider<SurfaceService>(
  (ref) => PlatformSurfaces(),
);

/// Fester Termin statt „noch 18 Tage“: Das Widget steht auch dann richtig da,
/// wenn die App tagelang nicht geöffnet wurde. Platz ist nur für eine Angabe,
/// also für die Grenze, die voraussichtlich zuerst erreicht wird.
String _due(AppLocalizations l, Formatters f, MaintenanceDue d) {
  final byDate = d.dueDate == null ? null : l.dueOn(f.date(d.dueDate!));
  if (d.metersLeft case final m?) {
    // Gleiche Vergleichsgröße wie in MaintenanceSchedule.compare.
    if (byDate != null && d.daysLeft! < m / 40000) return byDate;
    return m > 0 ? l.dueIn(f.odometer(m)) : l.overdueBy(f.odometer(-m));
  }
  return byDate ?? l.dueAt(f.odometer(d.dueAtM!));
}

String _symbol(MaintenanceType t) => switch (t) {
  MaintenanceType.tuv => 'checkmark.seal.fill',
  MaintenanceType.oil ||
  MaintenanceType.oilFilter ||
  MaintenanceType.gearboxOil ||
  MaintenanceType.coolant ||
  MaintenanceType.brakeFluid => 'drop.fill',
  MaintenanceType.battery => 'minus.plus.batteryblock.fill',
  MaintenanceType.aircon => 'snowflake',
  _ => 'wrench.and.screwdriver.fill',
};

/// Inhalt des Widgets. `null` ohne Fahrzeug oder solange noch geladen wird.
final widgetDataProvider = Provider<String?>((ref) {
  final vehicle = ref.watch(activeVehicleProvider).value;
  if (vehicle == null) return null;
  final fmt = ref.watch(formattersProvider);
  final l = lookupAppLocalizations(Locale(ref.watch(languageProvider)));
  final odo = ref.watch(odometerProvider(vehicle.id));
  final tasks = ref
      .watch(vehicleTasksProvider(vehicle.id))
      .where((t) => t.due.status != DueStatus.unplanned);
  return jsonEncode({
    'vehicle': vehicle.displayName,
    'odometer': odo == null ? '–' : fmt.odometerValue(odo.estimatedM),
    'unit': fmt.distanceUnit,
    'label': odo == null
        ? ''
        : odo.isEstimated
        ? l.odometerEstimated
        : l.odometerConfirmed,
    'items': [
      for (final t in tasks.take(2))
        {
          'title': t.task.label(l),
          'due': _due(l, fmt, t.due),
          'symbol': _symbol(t.type),
          'status': t.due.status.name,
          'dueAt': t.due.dueDate?.millisecondsSinceEpoch,
          'progress': t.due.progress,
        },
    ],
  });
});

/// Laufende Fahrt. Ändert sich nur mit dem angezeigten Text, also höchstens
/// alle 100 Meter und nicht bei jedem GPS-Punkt.
final _tripDataProvider = Provider<String?>((ref) {
  final rec = ref.watch(tripRecorderProvider);
  if (!rec.isActive) return null;
  final l = lookupAppLocalizations(Locale(ref.watch(languageProvider)));
  final vehicle = ref.watch(vehicleByIdProvider(rec.vehicleId ?? '')).value;
  final paused = rec.tracking == TrackingState.paused;
  return jsonEncode({
    'vehicle': vehicle?.displayName ?? 'AutoBuddy',
    'startedAt': rec.startedAt!.millisecondsSinceEpoch.toDouble(),
    'distance': ref.watch(formattersProvider).distance(rec.distanceM),
    'status': !rec.hasFix
        ? l.recordingWaiting
        : paused
        ? l.recordingPaused
        : l.recordingActive,
    'moving': rec.hasFix && !paused,
  });
});

/// Läuft, solange die App läuft. Fehler bleiben folgenlos: Widget und
/// Live-Aktivität sind Zugaben, die Aufzeichnung hängt nicht daran.
final surfaceSyncProvider = Provider<void>((ref) {
  final service = ref.watch(surfaceServiceProvider);
  ref.listen(widgetDataProvider, (_, next) {
    service.updateWidget(next).catchError((_) {});
  });
  // Beim Start ohne laufende Fahrt räumt das erste Update Reste auf.
  ref.listen(_tripDataProvider, fireImmediately: true, (_, next) {
    service
        .updateTrip(
          next == null
              ? null
              : (jsonDecode(next) as Map).cast<String, Object>(),
        )
        .catchError((_) {});
  });
  if (ref.read(widgetDataProvider) case final data?) {
    service.updateWidget(data).catchError((_) {});
  }
});

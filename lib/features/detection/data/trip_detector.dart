import 'dart:ui';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';
import '../../../l10n/app_localizations.dart';
import '../../garage/data/vehicle_repository.dart';
import '../../mileage/domain/odometer_calculator.dart';
import '../../notifications/data/notification_service.dart';
import '../../notifications/domain/reminder_planner.dart';
import '../../settings/data/settings_controller.dart';
import '../../tracking/data/trip_recorder.dart';
import '../../tracking/domain/gps_distance.dart';
import '../../tracking/domain/tracking_state_machine.dart';
import '../../trips/data/trip_repository.dart';

enum DetectionAccess { always, whenInUse, notDetermined, denied }

typedef DetectionStatus = ({DetectionAccess access, bool precise});
typedef DetectedTrip = ({String id, List<GeoSample> points});

/// Erkennung durch das Betriebssystem, auch bei geschlossener App.
abstract interface class TripDetector {
  bool get isSupported;
  Future<DetectionStatus> status();

  /// Zeigt die Systemabfragen. Das Ergebnis liefert danach [status].
  Future<void> requestPermission();
  Future<void> configure({
    required bool enabled,
    required bool notify,
    required String title,
    required String body,
  });
  Future<void> suspend(bool on);
  Future<List<DetectedTrip>> finishedTrips();
  Future<void> discard(List<String> ids);
  Future<void> clear();
}

class PlatformTripDetector implements TripDetector {
  static const _channel = MethodChannel('autobuddy/detector');

  @override
  bool get isSupported => defaultTargetPlatform == TargetPlatform.iOS;

  @override
  Future<DetectionStatus> status() async {
    final s = await _channel.invokeMapMethod<String, Object>('status');
    return (
      access:
          DetectionAccess.values.asNameMap()[s?['location']] ??
          DetectionAccess.denied,
      precise: s?['precise'] == true,
    );
  }

  @override
  Future<void> requestPermission() => _channel.invokeMethod('request');

  @override
  Future<void> configure({
    required bool enabled,
    required bool notify,
    required String title,
    required String body,
  }) => _channel.invokeMethod('configure', {
    'enabled': enabled,
    'notify': notify,
    'title': title,
    'body': body,
  });

  @override
  Future<void> suspend(bool on) => _channel.invokeMethod('suspend', on);

  @override
  Future<List<DetectedTrip>> finishedTrips() async {
    final trips = await _channel.invokeListMethod<Map<Object?, Object?>>(
      'take',
    );
    return [
      for (final t in trips ?? const <Map<Object?, Object?>>[])
        (
          id: t['id']! as String,
          points: [
            for (final p in (t['points']! as List).cast<List<Object?>>())
              _sample(p.cast<double>()),
          ],
        ),
    ];
  }

  static GeoSample _sample(List<double> p) => GeoSample(
    latitude: p[0],
    longitude: p[1],
    accuracyM: p[2],
    speedMps: p[3] > 0 ? p[3] : null,
    at: DateTime.fromMillisecondsSinceEpoch(p[4].round(), isUtc: true),
  );

  @override
  Future<void> discard(List<String> ids) =>
      _channel.invokeMethod('discard', ids);
  @override
  Future<void> clear() => _channel.invokeMethod('clear');
}

final tripDetectorProvider = Provider<TripDetector>(
  (ref) => PlatformTripDetector(),
);

/// Übernimmt erkannte Fahrten als unbestätigt. Sie zählen erst, wenn der
/// Nutzer zustimmt: Bus, Bahn und fremde Autos sehen für das GPS gleich aus.
class DetectedTripImporter {
  DetectedTripImporter(this._ref);
  final Ref _ref;
  Future<void> _running = Future.value();

  /// Nacheinander, weil Start und Rückkehr in die App dicht folgen können.
  Future<void> run() =>
      _running = _running.then((_) => _import()).catchError((_) {
        // Die Dateien bleiben liegen, der nächste Versuch holt sie nach.
      });

  Future<void> _import() async {
    final detector = _ref.read(tripDetectorProvider);
    if (!detector.isSupported) return;
    final trips = await detector.finishedTrips();
    if (trips.isEmpty) return;
    final vehicles = await _ref
        .read(vehicleRepositoryProvider)
        .watchAll()
        .first;
    final settings = _ref.read(settingsProvider);
    final suggestion =
        vehicles
            .where((v) => v.id == settings.selectedVehicle)
            .firstOrNull
            ?.id ??
        vehicles.firstOrNull?.id;
    final db = _ref.read(databaseProvider);
    for (final trip in trips) {
      final filter = GpsDistanceFilter();
      final accepted = [
        for (final p in trip.points)
          if (filter.add(p).accepted) p,
      ];
      if (suggestion != null &&
          filter.totalM >= const TrackingConfig().minTripM) {
        // Das System hat schon Bescheid gegeben.
        _ref.read(announcedTripsProvider).add(trip.id);
        await db.transaction(() async {
          final known = await (db.select(
            db.trips,
          )..where((t) => t.id.equals(trip.id))).getSingleOrNull();
          if (known != null) return;
          await _ref
              .read(tripRepositoryProvider)
              .add(
                id: trip.id,
                suggestedVehicleId: suggestion,
                startedAt: accepted.first.at,
                endedAt: accepted.last.at,
                distanceM: filter.totalM.round(),
                status: TripStatus.pending,
                source: MileageSource.gps,
              );
          if (!settings.storeRoutes) return;
          await db.batch(
            (b) => b.insertAll(db.tripPoints, [
              for (final p in accepted)
                TripPointsCompanion.insert(
                  tripId: trip.id,
                  latitude: p.latitude,
                  longitude: p.longitude,
                  accuracyM: p.accuracyM,
                  speedMps: Value(p.speedMps),
                  recordedAt: p.at,
                ),
            ]),
          );
        });
      }
      // Erst nach dem Speichern löschen.
      await detector.discard([trip.id]);
    }
  }
}

final detectedTripImporterProvider = Provider(DetectedTripImporter.new);

/// Hält die native Erkennung mit den Einstellungen im Gleichklang.
final detectionSyncProvider = Provider<void>((ref) {
  final detector = ref.watch(tripDetectorProvider);
  if (!detector.isSupported) return;
  final (enabled, notify) = ref.watch(
    settingsProvider.select(
      (s) => (s.autoDetect, s.reminderEnabled(ReminderCategory.pendingTrips)),
    ),
  );
  final l = lookupAppLocalizations(Locale(ref.watch(languageProvider)));
  detector
      .configure(
        enabled: enabled,
        notify: notify,
        title: l.autoDetectedTitle,
        body: l.autoDetectedBody,
      )
      .catchError((_) {});
  ref.listen(
    tripRecorderProvider.select((r) => r.isActive),
    fireImmediately: true,
    (_, active) => detector.suspend(active).catchError((_) {}),
  );
});

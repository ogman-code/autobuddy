import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';
import '../../mileage/domain/odometer_calculator.dart';
import '../../settings/data/settings_controller.dart';
import '../../trips/data/trip_repository.dart';
import '../domain/gps_distance.dart';
import '../domain/tracking_state_machine.dart';
import '../domain/vehicle_attribution.dart';
import 'location_source.dart';

enum RecordingOutcome { saved, tooShort, interrupted }

class RecordingState {
  const RecordingState({
    this.tracking = TrackingState.idle,
    this.vehicleId,
    this.startedAt,
    this.distanceM = 0,
    this.hasFix = false,
    this.outcome,
  });

  final TrackingState tracking;
  final String? vehicleId;
  final DateTime? startedAt;
  final int distanceM;
  final bool hasFix;

  /// Ergebnis der zuletzt beendeten Aufzeichnung.
  final RecordingOutcome? outcome;

  bool get isActive =>
      tracking == TrackingState.recording || tracking == TrackingState.paused;
}

/// Verbindet Standortquelle, Zustandsautomat und Datenbank.
///
/// Jeder akzeptierte GPS-Punkt wird sofort gespeichert. Beendet das System die
/// App während der Fahrt, stellt [recover] die Teilstrecke beim nächsten Start
/// als unbestätigte Fahrt wieder her.
class TripRecorder extends Notifier<RecordingState> {
  static const _activeKey = 'activeRecording';

  TrackingStateMachine? _machine;
  StreamSubscription<GeoSample>? _positions;
  Timer? _clock;
  String? _tripId;
  Future<void> _writes = Future.value();

  AppDatabase get _db => ref.read(databaseProvider);
  DateTime get _now => ref.read(clockProvider)().toUtc();

  @override
  RecordingState build() {
    ref.onDispose(() {
      _positions?.cancel();
      _clock?.cancel();
    });
    return const RecordingState();
  }

  /// Setzt erteilte Standortberechtigung voraus.
  Future<void> start({
    required String vehicleId,
    required String notificationTitle,
    required String notificationText,
  }) async {
    if (state.isActive) return;
    final id = newId();
    final now = _now;
    _tripId = id;
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: _activeKey,
            value: '$id|$vehicleId|${now.toIso8601String()}',
          ),
        );
    CompletedTrip? completed;
    final machine = _machine = TrackingStateMachine(
      onCompleted: (t) => completed = t,
    );
    void dispatch(TrackingEvent e) {
      if (_machine != machine) return;
      final accepted = machine.handle(e);
      if (accepted && e is LocationReceived) _storePoint(id, e.sample);
      if (machine.isActive) {
        state = RecordingState(
          tracking: machine.state,
          vehicleId: vehicleId,
          startedAt: machine.startedAt,
          distanceM: machine.distanceM.round(),
          hasFix: machine.hasFix,
        );
      } else {
        _finish(id, completed);
      }
    }

    _dispatch = dispatch;
    dispatch(UserStarted(now, vehicleId: vehicleId));
    _positions = ref
        .read(locationSourceProvider)
        .positions(
          notificationTitle: notificationTitle,
          notificationText: notificationText,
        )
        .listen(
          (s) => dispatch(LocationReceived(s)),
          onError: (_) => dispatch(LocationPermissionLost(_now)),
        );
    _clock = Timer.periodic(
      const Duration(seconds: 30),
      (_) => dispatch(ClockTick(_now)),
    );
  }

  void Function(TrackingEvent)? _dispatch;

  Future<void> stop() async {
    _dispatch?.call(UserStopped(_now));
    await _writes;
  }

  void _storePoint(String tripId, GeoSample s) {
    _writes = _writes.then(
      (_) => _db
          .into(_db.tripPoints)
          .insert(
            TripPointsCompanion.insert(
              tripId: tripId,
              latitude: s.latitude,
              longitude: s.longitude,
              accuracyM: s.accuracyM,
              speedMps: Value(s.speedMps),
              recordedAt: s.at,
            ),
          ),
    );
  }

  void _finish(String id, CompletedTrip? trip) {
    if (_tripId != id) return;
    _tripId = null;
    _machine = null;
    _dispatch = null;
    _clock?.cancel();
    unawaited(_positions?.cancel());
    _positions = null;
    _writes = _writes.then((_) => _persist(id, trip));
    state = RecordingState(
      distanceM: trip?.distanceM.round() ?? 0,
      outcome: trip == null
          ? RecordingOutcome.tooShort
          : trip.attribution is AttributedVehicle
          ? RecordingOutcome.saved
          : RecordingOutcome.interrupted,
    );
  }

  Future<void> _persist(String id, CompletedTrip? trip) async {
    final keepRoute = trip != null && ref.read(settingsProvider).storeRoutes;
    await _db.transaction(() async {
      if (trip != null) {
        final (vehicle, suggestion) = switch (trip.attribution) {
          AttributedVehicle(:final vehicleId) => (vehicleId, null),
          NeedsConfirmation(:final suggestedVehicleId) => (
            null,
            suggestedVehicleId,
          ),
        };
        await ref
            .read(tripRepositoryProvider)
            .add(
              id: id,
              vehicleId: vehicle,
              suggestedVehicleId: suggestion,
              startedAt: trip.startedAt,
              endedAt: trip.endedAt,
              distanceM: trip.distanceM.round(),
              status: vehicle == null
                  ? TripStatus.pending
                  : TripStatus.confirmed,
              source: MileageSource.gps,
            );
      }
      if (!keepRoute) {
        await (_db.delete(
          _db.tripPoints,
        )..where((p) => p.tripId.equals(id))).go();
      }
      await (_db.delete(
        _db.appSettings,
      )..where((s) => s.key.equals(_activeKey))).go();
    });
  }

  /// Beim App-Start: eine abgebrochene Aufzeichnung sichern.
  Future<void> recover() async {
    if (state.isActive) return;
    final row = await (_db.select(
      _db.appSettings,
    )..where((s) => s.key.equals(_activeKey))).getSingleOrNull();
    if (row == null) return;
    final [id, vehicleId, startedAt] = row.value.split('|');
    final points =
        await (_db.select(_db.tripPoints)
              ..where((p) => p.tripId.equals(id))
              ..orderBy([(p) => OrderingTerm(expression: p.id)]))
            .get();
    final filter = GpsDistanceFilter();
    for (final p in points) {
      filter.add(
        GeoSample(
          latitude: p.latitude,
          longitude: p.longitude,
          accuracyM: p.accuracyM,
          speedMps: p.speedMps,
          at: p.recordedAt,
        ),
      );
    }
    final long = filter.totalM >= const TrackingConfig().minTripM;
    await _persist(
      id,
      long
          ? CompletedTrip(
              startedAt: DateTime.parse(startedAt),
              endedAt: points.last.recordedAt,
              distanceM: filter.totalM,
              attribution: NeedsConfirmation(suggestedVehicleId: vehicleId),
              endReason: TripEndReason.interrupted,
            )
          : null,
    );
  }
}

final tripRecorderProvider = NotifierProvider<TripRecorder, RecordingState>(
  TripRecorder.new,
);

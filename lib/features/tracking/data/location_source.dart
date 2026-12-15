import 'dart:io';

import 'package:flutter/widgets.dart' show Color;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../domain/gps_distance.dart';

enum LocationAccess { granted, denied, deniedForever, serviceOff }

/// Standortquelle hinter einer Schnittstelle, damit sich Aufzeichnungen ohne
/// GPS-Empfänger testen lassen.
abstract interface class LocationSource {
  Future<LocationAccess> check();
  Future<LocationAccess> request();

  /// Laufende Positionen, auch bei gesperrtem Bildschirm. Der Stream endet mit
  /// einem Fehler, wenn Berechtigung oder Ortungsdienst wegfallen.
  Stream<GeoSample> positions({
    required String notificationTitle,
    required String notificationText,
  });

  Future<void> openSettings(LocationAccess reason);
}

class GeolocatorSource implements LocationSource {
  const GeolocatorSource();

  static LocationAccess _map(LocationPermission p) => switch (p) {
    LocationPermission.always ||
    LocationPermission.whileInUse => LocationAccess.granted,
    LocationPermission.deniedForever => LocationAccess.deniedForever,
    _ => LocationAccess.denied,
  };

  @override
  Future<LocationAccess> check() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationAccess.serviceOff;
    }
    return _map(await Geolocator.checkPermission());
  }

  @override
  Future<LocationAccess> request() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationAccess.serviceOff;
    }
    return _map(await Geolocator.requestPermission());
  }

  @override
  Stream<GeoSample> positions({
    required String notificationTitle,
    required String notificationText,
  }) {
    // Die Aufzeichnung startet der Nutzer im Vordergrund. Deshalb genügt auf
    // beiden Plattformen die Berechtigung „Beim Verwenden der App“: Android
    // hält sie über einen Foreground Service, iOS über den Hintergrundmodus
    // „location“ mit sichtbarer Anzeige.
    final LocationSettings settings = Platform.isAndroid
        ? AndroidSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 10,
            intervalDuration: const Duration(seconds: 4),
            foregroundNotificationConfig: ForegroundNotificationConfig(
              notificationTitle: notificationTitle,
              notificationText: notificationText,
              notificationChannelName: notificationTitle,
              enableWakeLock: true,
              setOngoing: true,
              color: const Color(0xFF2F7BFF),
            ),
          )
        : AppleSettings(
            accuracy: LocationAccuracy.best,
            distanceFilter: 10,
            activityType: ActivityType.automotiveNavigation,
            pauseLocationUpdatesAutomatically: false,
            allowBackgroundLocationUpdates: true,
            showBackgroundLocationIndicator: true,
          );
    return Geolocator.getPositionStream(locationSettings: settings).map(
      (p) => GeoSample(
        latitude: p.latitude,
        longitude: p.longitude,
        accuracyM: p.accuracy,
        // Ohne brauchbare Messung melden die Plattformen 0 oder -1.
        speedMps: p.speed > 0 ? p.speed : null,
        at: p.timestamp.toUtc(),
      ),
    );
  }

  @override
  Future<void> openSettings(LocationAccess reason) =>
      reason == LocationAccess.serviceOff
      ? Geolocator.openLocationSettings()
      : Geolocator.openAppSettings();
}

final locationSourceProvider = Provider<LocationSource>(
  (ref) => const GeolocatorSource(),
);

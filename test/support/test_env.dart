import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:autobuddy/app/app.dart';
import 'package:autobuddy/core/database/app_database.dart';
import 'package:autobuddy/core/providers.dart';
import 'package:autobuddy/core/sync/sync_engine.dart';
import 'package:autobuddy/features/detection/data/trip_detector.dart';
import 'package:autobuddy/features/documents/data/document_device.dart';
import 'package:autobuddy/features/documents/data/document_repository.dart';
import 'package:autobuddy/features/garage/presentation/vehicle_photo.dart';
import 'package:autobuddy/features/notifications/data/notification_service.dart';
import 'package:autobuddy/features/scan/data/text_scanner.dart';
import 'package:autobuddy/features/scan/domain/scan_parser.dart';
import 'package:autobuddy/features/settings/data/settings_controller.dart';
import 'package:autobuddy/features/surfaces/data/surface_sync.dart';
import 'package:autobuddy/features/tracking/data/location_source.dart';
import 'package:autobuddy/features/tracking/domain/gps_distance.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

AppDatabase memoryDatabase() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  return AppDatabase(
    NativeDatabase.memory(
      setup: (db) => db.execute('PRAGMA foreign_keys = ON'),
    ),
  );
}

class FakeNotifications implements NotificationService {
  List<ScheduledMessage> scheduled = [];
  final List<ScheduledMessage> shown = [];
  bool allowed = true;

  @override
  Future<void> init() async {}
  @override
  Future<bool> isAllowed() async => allowed;
  @override
  Future<bool> requestPermission() async => allowed;
  @override
  Future<void> replaceAll(List<ScheduledMessage> messages) async =>
      scheduled = messages;
  @override
  Future<void> show(ScheduledMessage message) async => shown.add(message);
}

class FakeSurfaces implements SurfaceService {
  final List<String?> widgets = [];
  final List<Map<String, Object>?> trips = [];

  @override
  Future<void> updateWidget(String? json) async => widgets.add(json);
  @override
  Future<void> updateTrip(Map<String, Object>? trip) async => trips.add(trip);
}

class FakeDetector implements TripDetector {
  @override
  bool isSupported = false;
  DetectionStatus current = (access: DetectionAccess.always, precise: true);
  List<DetectedTrip> trips = [];
  bool? enabled;
  bool suspended = false;

  @override
  Future<DetectionStatus> status() async => current;
  @override
  Future<void> requestPermission() async {}
  @override
  Future<void> configure({
    required bool enabled,
    required bool notify,
    required String title,
    required String body,
  }) async => this.enabled = enabled;
  @override
  Future<void> suspend(bool on) async => suspended = on;
  @override
  Future<List<DetectedTrip>> finishedTrips() async => [...trips];
  @override
  Future<void> discard(List<String> ids) async =>
      trips.removeWhere((t) => ids.contains(t.id));
  @override
  Future<void> clear() async => trips = [];
}

class FakeScanner implements TextScanner {
  @override
  bool isSupported = false;
  List<ScanLine>? lines;

  @override
  Future<List<ScanLine>?> scan(ImageSource source) async => lines;
}

class FakeDocumentDevice implements DocumentDevice {
  File? picked;
  final List<String> previewed = [];
  List<File> appended = [];

  /// Inhalt der zuletzt gezeigten Datei.
  Uint8List? content;

  @override
  List<DocumentSource> get sources => DocumentSource.values;
  @override
  bool get canPreview => true;
  @override
  Future<File?> pick(DocumentSource source) async => picked;
  @override
  Future<void> preview(File file, {required String title}) async {
    previewed.add(title);
    content = file.readAsBytesSync();
  }

  @override
  Future<List<File>> append(File base, List<File> files) async {
    appended = files;
    return [];
  }
}

class FakeLocation implements LocationSource {
  LocationAccess access = LocationAccess.granted;
  StreamController<GeoSample> controller = StreamController.broadcast(
    sync: true,
  );

  @override
  Future<LocationAccess> check() async => access;
  @override
  Future<LocationAccess> request() async => access;
  @override
  Stream<GeoSample> positions({
    required String notificationTitle,
    required String notificationText,
  }) => controller.stream;
  @override
  Future<void> openSettings(LocationAccess reason) async {}
}

/// Verhält sich wie der Server: Upsert, neuere Änderung gewinnt, eigener
/// Zeitstempel je Schreibvorgang.
class FakeRemote implements RemoteStore {
  final Map<String, Map<String, RemoteRow>> tables = {};
  DateTime serverTime = DateTime.utc(2026, 6, 1);
  bool offline = false;

  /// Verbindungsabbruch nach dem Schreiben, vor der Antwort.
  bool dropNextResponse = false;

  @override
  Future<void> upsert(String table, List<RemoteRow> rows) async {
    if (offline) throw const SocketException('offline');
    final t = tables.putIfAbsent(table, () => {});
    for (final row in rows) {
      serverTime = serverTime.add(const Duration(milliseconds: 1));
      final old = t[row['id']];
      final stale =
          old != null &&
          DateTime.parse(row['updated_at']! as String)
              .isBefore(DateTime.parse(old['updated_at']! as String));
      t[row['id']! as String] = {
        ...stale ? old : row,
        'server_updated_at': serverTime.toIso8601String(),
      };
    }
    if (dropNextResponse) {
      dropNextResponse = false;
      throw const SocketException('reset');
    }
  }

  @override
  Future<List<RemoteRow>> changedSince(
    String table,
    DateTime since, {
    required int limit,
    required int offset,
  }) async {
    if (offline) throw const SocketException('offline');
    final rows = [
      for (final r in (tables[table] ?? {}).values)
        if (!DateTime.parse(r['server_updated_at']! as String).isBefore(since))
          r,
    ];
    rows.sort(
      (a, b) => (a['server_updated_at']! as String).compareTo(
        b['server_updated_at']! as String,
      ),
    );
    return rows.skip(offset).take(limit).toList();
  }
}

/// Komplette App mit Datenbank im RAM und ohne Plattformzugriffe.
class TestApp {
  TestApp({DateTime? now, Map<String, String>? settings})
    : now = now ?? DateTime(2026, 6, 15, 12) {
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => this.now),
        initialSettingsProvider.overrideWithValue(
          settings ?? {'onboarded': '1', 'language': 'de', 'theme': 'dark'},
        ),
        notificationServiceProvider.overrideWithValue(notifications),
        tripDetectorProvider.overrideWithValue(detector),
        textScannerProvider.overrideWithValue(scanner),
        surfaceServiceProvider.overrideWithValue(surfaces),
        locationSourceProvider.overrideWithValue(location),
        photoStoreProvider.overrideWithValue(
          PhotoStore(Directory('${Directory.systemTemp.path}/autobuddy_test')),
        ),
        documentDeviceProvider.overrideWithValue(documents),
        documentStoreProvider.overrideWithValue(
          DocumentStore(
            Directory('${Directory.systemTemp.path}/autobuddy_test_documents'),
          ),
        ),
      ],
    );
  }

  final AppDatabase db = memoryDatabase();
  final FakeNotifications notifications = FakeNotifications();
  final FakeDetector detector = FakeDetector();
  final FakeDocumentDevice documents = FakeDocumentDevice();
  final FakeScanner scanner = FakeScanner();
  final FakeSurfaces surfaces = FakeSurfaces();
  final FakeLocation location = FakeLocation();
  DateTime now;
  late final ProviderContainer container;

  Widget get widget => UncontrolledProviderScope(
    container: container,
    child: const AutoBuddyApp(),
  );

  Future<void> dispose() async {
    container.dispose();
    await db.close();
  }
}

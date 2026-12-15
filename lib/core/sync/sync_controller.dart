import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/auth/data/auth_repository.dart';
import '../providers.dart';
import 'sync_engine.dart';

class SupabaseRemoteStore implements RemoteStore {
  SupabaseRemoteStore(this._client);
  final SupabaseClient _client;

  @override
  Future<void> upsert(String table, List<RemoteRow> rows) =>
      _client.from(table).upsert(rows);

  @override
  Future<List<RemoteRow>> changedSince(
    String table,
    DateTime since, {
    required int limit,
    required int offset,
  }) async => await _client
      .from(table)
      .select()
      .gte('server_updated_at', since.toUtc().toIso8601String())
      .order('server_updated_at', ascending: true)
      .order('id', ascending: true)
      .range(offset, offset + limit - 1);
}

final syncEngineProvider = Provider<SyncEngine?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return client == null
      ? null
      : SyncEngine(ref.watch(databaseProvider), SupabaseRemoteStore(client));
});

enum SyncPhase { idle, running, failed }

class SyncStatus {
  const SyncStatus({this.phase = SyncPhase.idle, this.lastSuccess});
  final SyncPhase phase;
  final DateTime? lastSuccess;
}

/// Stößt den Abgleich nach Anmeldung, lokalen Änderungen und wiederkehrender
/// Verbindung an.
class SyncController extends Notifier<SyncStatus> {
  Timer? _debounce;

  @override
  SyncStatus build() {
    final engine = ref.watch(syncEngineProvider);
    final account = ref.watch(accountProvider).value;
    if (engine == null || account == null) return const SyncStatus();

    final db = ref.watch(databaseProvider);
    final changes = db.tableUpdates().listen((_) => _schedule());
    final network = Connectivity().onConnectivityChanged.listen((r) {
      if (!r.contains(ConnectivityResult.none)) _schedule();
    });
    ref.onDispose(() {
      changes.cancel();
      network.cancel();
      _debounce?.cancel();
    });
    Future.microtask(syncNow);
    return const SyncStatus();
  }

  void _schedule() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 4), () async {
      final engine = ref.read(syncEngineProvider);
      // Auch der Abgleich selbst schreibt. Nur bei echten Änderungen starten.
      if (engine != null &&
          (state.phase == SyncPhase.failed ||
              await engine.pendingCount() > 0)) {
        await syncNow();
      }
    });
  }

  Future<bool> syncNow() async {
    final engine = ref.read(syncEngineProvider);
    if (engine == null || ref.read(accountProvider).value == null) return false;
    state = SyncStatus(
      phase: SyncPhase.running,
      lastSuccess: state.lastSuccess,
    );
    try {
      await engine.sync();
      if (!ref.mounted) return true;
      state = SyncStatus(lastSuccess: ref.read(clockProvider)());
      return true;
    } catch (_) {
      if (!ref.mounted) return false;
      state = SyncStatus(
        phase: SyncPhase.failed,
        lastSuccess: state.lastSuccess,
      );
      return false;
    }
  }
}

final syncControllerProvider = NotifierProvider<SyncController, SyncStatus>(
  SyncController.new,
);

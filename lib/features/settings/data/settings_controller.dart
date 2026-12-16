import 'dart:ui';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/database/app_database.dart';
import '../../../core/format/formatters.dart';
import '../../../core/providers.dart';
import '../../notifications/domain/reminder_planner.dart';

enum ThemeChoice { system, light, dark }

const supportedLanguages = {
  'de': 'Deutsch',
  'en': 'English',
  'tr': 'Türkçe',
  'fr': 'Français',
  'it': 'Italiano',
  'es': 'Español',
};

const supportedCurrencies = ['EUR', 'CHF', 'GBP', 'USD', 'TRY'];

class Settings {
  const Settings(this._raw);
  final Map<String, String> _raw;

  ThemeChoice get theme =>
      ThemeChoice.values.asNameMap()[_raw['theme']] ?? ThemeChoice.system;

  /// `null` bedeutet: Sprache des Geräts.
  String? get language {
    final l = _raw['language'];
    return supportedLanguages.containsKey(l) ? l : null;
  }

  bool get useMiles => _raw['units'] == 'mi';
  String get currency => supportedCurrencies.contains(_raw['currency'])
      ? _raw['currency']!
      : supportedCurrencies.first;
  bool get onboarded => _raw['onboarded'] == '1';
  String? get selectedVehicle => _raw['selectedVehicle'];

  /// Fahrterkennung im Hintergrund, nur nach ausdrücklicher Zustimmung.
  bool get autoDetect => _raw['autoDetect'] == '1';
  bool get storeRoutes => _raw['storeRoutes'] == '1';
  int get routeRetentionDays =>
      int.tryParse(_raw['routeRetentionDays'] ?? '') ?? 90;

  bool reminderEnabled(ReminderCategory c) => _raw['reminder.${c.name}'] != '0';
  Set<ReminderCategory> get enabledReminders => {
    for (final c in ReminderCategory.values)
      if (reminderEnabled(c)) c,
  };

  static Future<Map<String, String>> load(AppDatabase db) async => {
    for (final row in await db.select(db.appSettings).get()) row.key: row.value,
  };
}

/// In `main` vor dem ersten Frame geladen, damit nichts umspringt.
final initialSettingsProvider = Provider<Map<String, String>>((ref) => {});

final settingsProvider = NotifierProvider<SettingsController, Settings>(
  SettingsController.new,
);

class SettingsController extends Notifier<Settings> {
  @override
  Settings build() => Settings(ref.watch(initialSettingsProvider));

  AppDatabase get _db => ref.read(databaseProvider);

  Future<void> _set(String key, String? value) async {
    final next = {...state._raw};
    value == null ? next.remove(key) : next[key] = value;
    state = Settings(next);
    if (value == null) {
      await (_db.delete(_db.appSettings)..where((s) => s.key.equals(key))).go();
    } else {
      await _db
          .into(_db.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion(key: Value(key), value: Value(value)),
          );
    }
  }

  Future<void> setTheme(ThemeChoice v) => _set('theme', v.name);
  Future<void> setLanguage(String? v) => _set('language', v);
  Future<void> setMiles(bool v) => _set('units', v ? 'mi' : 'km');
  Future<void> setCurrency(String v) => _set('currency', v);
  Future<void> selectVehicle(String? id) => _set('selectedVehicle', id);
  Future<void> setRouteRetention(int days) =>
      _set('routeRetentionDays', '$days');
  Future<void> setReminder(ReminderCategory c, bool on) =>
      _set('reminder.${c.name}', on ? '1' : '0');

  Future<void> completeOnboarding() async {
    await _recordConsent('terms', true);
    await _set('onboarded', '1');
  }

  Future<void> setAutoDetect(bool on) async {
    await _recordConsent('auto_detection', on);
    await _set('autoDetect', on ? '1' : '0');
  }

  /// Widerruf löscht bereits gespeicherte Verläufe sofort.
  Future<void> setStoreRoutes(bool on) async {
    await _recordConsent('route_history', on);
    await _set('storeRoutes', on ? '1' : '0');
    if (!on) await deleteRoutes();
  }

  /// Entfernt alle GPS-Punkte außer denen einer gerade laufenden Aufzeichnung.
  Future<void> deleteRoutes() async {
    final active = await (_db.select(
      _db.appSettings,
    )..where((s) => s.key.equals('activeRecording'))).getSingleOrNull();
    final activeId = active?.value.split('|').first ?? '';
    await (_db.delete(
      _db.tripPoints,
    )..where((p) => p.tripId.equals(activeId).not())).go();
  }

  Future<void> _recordConsent(String kind, bool granted) {
    final now = ref.read(clockProvider)().toUtc();
    return _db
        .into(_db.consentRecords)
        .insert(
          ConsentRecordsCompanion.insert(
            id: newId(),
            createdAt: now,
            updatedAt: now,
            kind: kind,
            granted: granted,
            policyVersion: AppConfig.policyVersion,
            decidedAt: now,
          ),
        );
  }

  /// Nach dem Leeren der Datenbank neu einlesen.
  Future<void> reload() async => state = Settings(await Settings.load(_db));
}

final languageProvider = Provider<String>((ref) {
  final chosen = ref.watch(settingsProvider.select((s) => s.language));
  if (chosen != null) return chosen;
  final device = PlatformDispatcher.instance.locale.languageCode;
  return supportedLanguages.containsKey(device) ? device : 'de';
});

final formattersProvider = Provider<Formatters>((ref) {
  final s = ref.watch(settingsProvider);
  return Formatters(
    locale: ref.watch(languageProvider),
    useMiles: s.useMiles,
    currency: s.currency,
  );
});

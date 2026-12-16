import 'dart:convert';

import 'package:file_selector/file_selector.dart' hide XFile;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/providers.dart';
import '../../../core/sync/sync_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/presentation/auth_screens.dart';
import '../../detection/data/trip_detector.dart';
import '../../documents/data/document_repository.dart';
import '../../garage/presentation/vehicle_photo.dart';
import '../../notifications/data/notification_service.dart';
import '../../notifications/domain/reminder_planner.dart';
import '../../tracking/data/trip_recorder.dart';
import '../data/backup_service.dart';
import '../data/data_export.dart';
import '../data/settings_controller.dart';

/// Auswahl aus einer kurzen Liste. `null` heißt abgebrochen.
Future<T?> pickOne<T>(
  BuildContext context, {
  required String title,
  required List<(T, String)> options,
  required T selected,
}) => showModalBottomSheet<T>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => SafeArea(
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(title, style: context.text.titleLarge),
          ),
          for (final (value, label) in options)
            ListTile(
              title: Text(label),
              selected: value == selected,
              trailing: value == selected
                  ? const Icon(Icons.check_rounded)
                  : null,
              onTap: () => Navigator.pop(context, value),
            ),
        ],
      ),
    ),
  ),
);

Future<void> showLanguagePicker(BuildContext context, WidgetRef ref) async {
  final picked = await pickOne<String>(
    context,
    title: context.l.language,
    selected: ref.read(settingsProvider).language ?? '',
    options: [
      ('', context.l.languageSystem),
      for (final e in supportedLanguages.entries) (e.key, e.value),
    ],
  );
  if (picked != null) {
    await ref
        .read(settingsProvider.notifier)
        .setLanguage(picked.isEmpty ? null : picked);
  }
}

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final s = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);

    String themeLabel(ThemeChoice t) => switch (t) {
      ThemeChoice.system => l.themeSystem,
      ThemeChoice.light => l.themeLight,
      ThemeChoice.dark => l.themeDark,
    };

    Widget tile(
      IconData icon,
      String title, {
      String? value,
      required VoidCallback onTap,
    }) => ListTile(
      leading: IconBadge(icon),
      title: Text(title),
      trailing: value == null
          ? const Icon(Icons.chevron_right_rounded)
          : Text(
              value,
              style: context.text.bodyMedium!.copyWith(
                color: context.colors.textMuted,
              ),
            ),
      onTap: onTap,
    );

    return AppScaffold(
      appBar: GlassAppBar(large: true, title: Text(l.navProfile)),
      body: PageBody(
        children: [
          const _AccountPanel(),
          SectionTitle(l.appearance),
          PanelGroup(
            children: [
              tile(
                Icons.contrast_rounded,
                l.appearance,
                value: themeLabel(s.theme),
                onTap: () async {
                  final t = await pickOne(
                    context,
                    title: l.appearance,
                    selected: s.theme,
                    options: [
                      for (final t in ThemeChoice.values) (t, themeLabel(t)),
                    ],
                  );
                  if (t != null) await controller.setTheme(t);
                },
              ),
              tile(
                Icons.language_rounded,
                l.language,
                value: supportedLanguages[s.language] ?? l.languageSystem,
                onTap: () => showLanguagePicker(context, ref),
              ),
              tile(
                Icons.straighten_rounded,
                l.units,
                value: s.useMiles ? l.unitMiles : l.unitKm,
                onTap: () async {
                  final miles = await pickOne(
                    context,
                    title: l.units,
                    selected: s.useMiles,
                    options: [(false, l.unitKm), (true, l.unitMiles)],
                  );
                  if (miles != null) await controller.setMiles(miles);
                },
              ),
              tile(
                Icons.payments_rounded,
                l.currency,
                value: s.currency,
                onTap: () async {
                  final v = await pickOne(
                    context,
                    title: l.currency,
                    selected: s.currency,
                    options: [for (final c in supportedCurrencies) (c, c)],
                  );
                  if (v != null) await controller.setCurrency(v);
                },
              ),
            ],
          ),
          const SizedBox(height: 20),
          PanelGroup(
            children: [
              if (ref.watch(tripDetectorProvider).isSupported)
                tile(
                  Icons.sensors_rounded,
                  l.trackingStatus,
                  onTap: () => context.push('/settings/detection'),
                ),
              tile(
                Icons.notifications_rounded,
                l.notifications,
                onTap: () => context.push('/settings/notifications'),
              ),
              tile(
                Icons.lock_rounded,
                l.privacy,
                onTap: () => context.push('/settings/privacy'),
              ),
            ],
          ),
          SectionTitle(l.legal),
          PanelGroup(
            children: [
              tile(
                Icons.gavel_rounded,
                l.termsOfUse,
                onTap: () => context.push('/legal/terms'),
              ),
              tile(
                Icons.policy_rounded,
                l.privacyPolicy,
                onTap: () => context.push('/legal/privacy'),
              ),
              tile(
                Icons.code_rounded,
                l.licenses,
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'AutoBuddy',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AccountPanel extends ConsumerWidget {
  const _AccountPanel();

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final l = context.l;
    final documents = await ref.read(documentRepositoryProvider).count();
    if (!context.mounted) return;
    if (!await confirm(
          context,
          title: l.signOut,
          body: documents == 0
              ? l.signOutBody
              : '${l.signOutBody}\n\n'
                    '${l.signOutDocuments(l.documentsCount(documents))}',
          action: l.signOut,
        ) ||
        !context.mounted) {
      return;
    }
    if (!await ref.read(syncControllerProvider.notifier).syncNow()) {
      if (!context.mounted) return;
      if (!await confirm(
        context,
        title: l.signOut,
        body: l.signOutUnsynced,
        action: l.signOutAnyway,
      )) {
        return;
      }
    }
    if (!context.mounted) return;
    await guarded(context, () async {
      await ref.read(authRepositoryProvider)!.signOut();
      await wipeLocalData(ref);
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final auth = ref.watch(authRepositoryProvider);
    final account = ref.watch(accountProvider).value;
    if (account == null) {
      return Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.guestMode, style: context.text.titleMedium),
            const SizedBox(height: 4),
            Text(
              auth == null ? l.cloudNotConfigured : l.guestModeBody,
              style: context.text.bodySmall,
            ),
            if (auth != null) ...[
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () => context.push('/auth'),
                child: Text(l.onbSignIn),
              ),
            ],
          ],
        ),
      );
    }
    final sync = ref.watch(syncControllerProvider);
    final fmt = ref.watch(formattersProvider);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(account.email, style: context.text.titleMedium),
          const SizedBox(height: 4),
          Text(switch (sync.phase) {
            SyncPhase.running => l.syncRunning,
            SyncPhase.failed => l.syncFailed,
            SyncPhase.idle =>
              sync.lastSuccess == null
                  ? l.syncNever
                  : l.syncOk(fmt.time(sync.lastSuccess!)),
          }, style: context.text.bodySmall),
          const SizedBox(height: 8),
          Wrap(
            children: [
              TextButton(
                onPressed: sync.phase == SyncPhase.running
                    ? null
                    : () => ref.read(syncControllerProvider.notifier).syncNow(),
                child: Text(l.syncNow),
              ),
              TextButton(
                onPressed: () => _signOut(context, ref),
                child: Text(l.signOut),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Entfernt alle Nutzerdaten vom Gerät.
Future<void> wipeLocalData(WidgetRef ref) async {
  final detector = ref.read(tripDetectorProvider);
  if (detector.isSupported) await detector.clear();
  await ref.read(databaseProvider).wipe();
  await ref.read(photoStoreProvider).deleteAll();
  await ref.read(documentStoreProvider).deleteAll();
  await ref.read(settingsProvider.notifier).reload();
}

class NotificationSettingsScreen extends ConsumerStatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  ConsumerState<NotificationSettingsScreen> createState() =>
      _NotificationSettingsState();
}

class _NotificationSettingsState
    extends ConsumerState<NotificationSettingsScreen> {
  bool? _allowed;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final allowed = await ref.read(notificationServiceProvider).isAllowed();
    if (mounted) setState(() => _allowed = allowed);
  }

  Future<void> _request() async {
    final ok = await ref.read(notificationServiceProvider).requestPermission();
    if (!mounted) return;
    setState(() => _allowed = ok);
    if (!ok) showMessage(context, context.l.notifDenied);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final s = ref.watch(settingsProvider);
    return AppScaffold(
      appBar: GlassAppBar(title: Text(l.notifications)),
      body: PageBody(
        children: [
          if (_allowed == false) ...[
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  StatusTag(
                    icon: Icons.notifications_off_rounded,
                    label: l.notifDenied,
                    color: context.colors.warning,
                  ),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _request, child: Text(l.notifEnable)),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          PanelGroup(
            children: [
              for (final (category, label) in [
                (ReminderCategory.tuv, l.notifTuv),
                (ReminderCategory.maintenance, l.notifMaintenance),
                (ReminderCategory.payments, l.notifPayments),
                (ReminderCategory.pendingTrips, l.notifPendingTrips),
              ])
                SwitchListTile.adaptive(
                  title: Text(label),
                  value: s.reminderEnabled(category),
                  onChanged: (v) => ref
                      .read(settingsProvider.notifier)
                      .setReminder(category, v),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class PrivacyScreen extends ConsumerWidget {
  const PrivacyScreen({super.key});

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    final box = context.findRenderObject() as RenderBox?;
    await guarded(context, () async {
      final json = await ref.read(dataExporterProvider).toJson();
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(utf8.encode(json)),
              mimeType: 'application/json',
            ),
          ],
          fileNameOverrides: ['autobuddy-export.json'],
          // Das iPad braucht einen Ankerpunkt für das Teilen-Menü.
          sharePositionOrigin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & const Size(1, 1),
        ),
      );
    });
  }

  Future<void> _backup(BuildContext context, WidgetRef ref) async {
    final box = context.findRenderObject() as RenderBox?;
    final day = ref.read(clockProvider)().toIso8601String().substring(0, 10);
    await guarded(context, () async {
      final bytes = await ref.read(backupServiceProvider).create();
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'application/json')],
          fileNameOverrides: ['autobuddy-sicherung-$day.json'],
          sharePositionOrigin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & const Size(1, 1),
        ),
      );
    });
  }

  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    final l = context.l;
    if (ref.read(tripRecorderProvider).isActive) {
      return showMessage(context, l.backupRecording);
    }
    try {
      final file = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'AutoBuddy',
            extensions: ['json'],
            // Cloud-Ablagen melden JSON oft nur als allgemeine Datei.
            mimeTypes: [
              'application/json',
              'application/octet-stream',
              'text/plain',
            ],
            uniformTypeIdentifiers: ['public.json'],
          ),
        ],
      );
      if (file == null || !context.mounted) return;
      if (!await confirm(
        context,
        title: l.backupRestore,
        body: l.backupRestoreBody,
        action: l.backupRestore,
      )) {
        return;
      }
      await ref.read(backupServiceProvider).restore(await file.readAsBytes());
      await ref.read(settingsProvider.notifier).reload();
      if (!context.mounted) return;
      showMessage(context, l.backupRestored);
      context.go('/home');
    } on BackupException catch (e) {
      if (!context.mounted) return;
      showMessage(
        context,
        e.problem == BackupProblem.newerVersion
            ? l.backupNewer
            : l.backupInvalid,
      );
    } catch (_) {
      if (context.mounted) showMessage(context, l.errorGeneric);
    }
  }

  Future<void> _deleteLocal(BuildContext context, WidgetRef ref) async {
    if (!await confirmDelete(context) || !context.mounted) return;
    final ok = await guarded(context, () => wipeLocalData(ref));
    if (ok && context.mounted) context.go('/home');
  }

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final l = context.l;
    if (!await confirm(
          context,
          title: l.deleteAccount,
          body: l.deleteAccountBody,
          action: l.deleteAccount,
        ) ||
        !context.mounted) {
      return;
    }
    try {
      await ref.read(authRepositoryProvider)!.deleteAccount();
      await wipeLocalData(ref);
      if (context.mounted) context.go('/home');
    } on AuthFailureException catch (e) {
      if (context.mounted) showMessage(context, authErrorText(l, e.reason));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final c = context.colors;
    final s = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final signedIn = ref.watch(accountProvider).value != null;
    String days(int d) => l.daysCount(d);

    return AppScaffold(
      appBar: GlassAppBar(title: Text(l.privacy)),
      body: PageBody(
        children: [
          PanelGroup(
            children: [
              SwitchListTile.adaptive(
                title: Text(l.storeRoutes),
                subtitle: Text(l.storeRoutesBody),
                value: s.storeRoutes,
                onChanged: (v) =>
                    guarded(context, () => controller.setStoreRoutes(v)),
              ),
              if (s.storeRoutes)
                ListTile(
                  title: Text(l.retention),
                  trailing: Text(days(s.routeRetentionDays)),
                  onTap: () async {
                    final v = await pickOne(
                      context,
                      title: l.retention,
                      selected: s.routeRetentionDays,
                      options: [
                        for (final d in [30, 90, 365]) (d, days(d)),
                      ],
                    );
                    if (v != null) await controller.setRouteRetention(v);
                  },
                ),
              ListTile(
                leading: const IconBadge(Icons.location_off_rounded),
                title: Text(l.deleteRoutes),
                onTap: () async {
                  if (!await confirmDelete(context) || !context.mounted) return;
                  final ok = await guarded(context, controller.deleteRoutes);
                  if (ok && context.mounted) {
                    showMessage(context, l.deleteRoutesDone);
                  }
                },
              ),
            ],
          ),
          SectionTitle(l.backup),
          PanelGroup(
            children: [
              Builder(
                builder: (context) => ListTile(
                  leading: const IconBadge(Icons.save_alt_rounded),
                  title: Text(l.backupCreate),
                  onTap: () => _backup(context, ref),
                ),
              ),
              // Mit Konto brächte der nächste Abgleich die alten Daten zurück.
              if (!signedIn)
                ListTile(
                  leading: const IconBadge(
                    Icons.settings_backup_restore_rounded,
                  ),
                  title: Text(l.backupRestore),
                  onTap: () => _restore(context, ref),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Text(l.backupHint, style: context.text.bodySmall),
          ),
          const SizedBox(height: 20),
          PanelGroup(
            children: [
              Builder(
                builder: (context) => ListTile(
                  leading: const IconBadge(Icons.download_rounded),
                  title: Text(l.exportData),
                  onTap: () => _export(context, ref),
                ),
              ),
              // Angemeldet wäre lokales Löschen wirkungslos: Der nächste
              // Abgleich brächte alles zurück. Dort gilt „Konto löschen“.
              if (!signedIn)
                ListTile(
                  leading: IconBadge(
                    Icons.delete_forever_rounded,
                    color: c.critical,
                  ),
                  title: Text(
                    l.deleteAllData,
                    style: TextStyle(color: c.critical),
                  ),
                  onTap: () => _deleteLocal(context, ref),
                )
              else
                ListTile(
                  leading: IconBadge(
                    Icons.person_remove_rounded,
                    color: c.critical,
                  ),
                  title: Text(
                    l.deleteAccount,
                    style: TextStyle(color: c.critical),
                  ),
                  onTap: () => _deleteAccount(context, ref),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.document});

  /// `privacy` oder `terms`.
  final String document;

  @override
  Widget build(BuildContext context) => AppScaffold(
    appBar: GlassAppBar(
      title: Text(
        document == 'terms' ? context.l.termsOfUse : context.l.privacyPolicy,
      ),
    ),
    body: FutureBuilder(
      future: rootBundle.loadString('assets/legal/${document}_de.md'),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SkeletonList(heights: [60, 300]);
        return PageBody(
          children: [
            Panel(
              child: StatusTag(
                icon: Icons.warning_rounded,
                label: context.l.legalDraft,
                color: context.colors.warning,
              ),
            ),
            for (final block in snapshot.data!.split(RegExp(r'\r?\n\r?\n')))
              if (block.startsWith('# '))
                const SizedBox.shrink()
              else if (block.startsWith('## '))
                SectionTitle(block.substring(3).trim())
              else if (block.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                  child: Text(
                    block.trim().replaceAll(
                      RegExp(r'^- ', multiLine: true),
                      '•  ',
                    ),
                  ),
                ),
          ],
        );
      },
    ),
  );
}

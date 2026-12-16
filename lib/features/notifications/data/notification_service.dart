import 'dart:io';

import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';
import '../../../l10n/app_localizations.dart';
import '../../expenses/data/expense_repository.dart';
import '../../expenses/presentation/expense_labels.dart';
import '../../garage/data/vehicle_repository.dart';
import '../../maintenance/data/maintenance_repository.dart';
import '../../maintenance/presentation/maintenance_labels.dart';
import '../../settings/data/settings_controller.dart';
import '../../trips/data/trip_repository.dart';
import '../domain/reminder_planner.dart';

class ScheduledMessage {
  const ScheduledMessage({
    required this.id,
    required this.title,
    required this.body,
    required this.channel,
    required this.channelName,
    this.at,
  });
  final int id;
  final String title;
  final String body;
  final String channel;
  final String channelName;

  /// `null`: sofort anzeigen.
  final DateTime? at;
}

abstract interface class NotificationService {
  Future<void> init();
  Future<bool> isAllowed();
  Future<bool> requestPermission();

  /// Ersetzt alle geplanten Erinnerungen.
  Future<void> replaceAll(List<ScheduledMessage> messages);
  Future<void> show(ScheduledMessage message);
}

class LocalNotificationService implements NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  @override
  Future<void> init() async {
    tzdata.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } on Object {
      // Unbekannte Zone: UTC bleibt gesetzt, Termine verschieben sich höchstens
      // um Stunden, fallen aber nicht aus.
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }

  @override
  Future<bool> isAllowed() async => Platform.isAndroid
      ? await _android?.areNotificationsEnabled() ?? false
      : (await _ios?.checkPermissions())?.isEnabled ?? false;

  @override
  Future<bool> requestPermission() async => Platform.isAndroid
      ? await _android?.requestNotificationsPermission() ?? false
      : await _ios?.requestPermissions(alert: true, badge: true, sound: true) ??
            false;

  NotificationDetails _details(ScheduledMessage m) => NotificationDetails(
    android: AndroidNotificationDetails(m.channel, m.channelName),
    iOS: const DarwinNotificationDetails(),
  );

  @override
  Future<void> replaceAll(List<ScheduledMessage> messages) async {
    await _plugin.cancelAllPendingNotifications();
    for (final m in messages) {
      await _plugin.zonedSchedule(
        id: m.id,
        title: m.title,
        body: m.body,
        scheduledDate: tz.TZDateTime.from(m.at!, tz.local),
        notificationDetails: _details(m),
        // Auf den Tag genau reicht: keine Sonderberechtigung für exakte Alarme.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  @override
  Future<void> show(ScheduledMessage m) => _plugin.show(
    id: m.id,
    title: m.title,
    body: m.body,
    notificationDetails: _details(m),
  );
}

final notificationServiceProvider = Provider<NotificationService>(
  (ref) => LocalNotificationService(),
);

/// Aktueller Erinnerungsplan als fertige Texte in der Sprache des Nutzers.
final reminderMessagesProvider = Provider<List<ScheduledMessage>>((ref) {
  final l = lookupAppLocalizations(Locale(ref.watch(languageProvider)));
  final fmt = ref.watch(formattersProvider);
  final settings = ref.watch(settingsProvider);
  final now = ref.watch(clockProvider)();
  final vehicles = ref.watch(vehiclesProvider).value ?? const <Vehicle>[];

  final tasks = {
    for (final v in vehicles)
      for (final t in ref.watch(vehicleTasksProvider(v.id))) t.task.id: (v, t),
  };
  final payments = {
    for (final e in ref.watch(allExpensesProvider).value ?? const <Expense>[])
      if (e.entry.nextAfter(now) != null) e.id: e,
  };

  final plan = ReminderPlanner.plan(
    maintenance: [
      for (final (_, t) in tasks.values)
        MaintenanceReminderInput(taskId: t.task.id, type: t.type, due: t.due),
    ],
    payments: [
      for (final e in payments.values)
        PaymentReminderInput(expenseId: e.id, next: e.entry.nextAfter(now)!),
    ],
    enabled: settings.enabledReminders,
    now: now,
  );

  return [
    for (final (index, r) in plan.indexed)
      if (r.kind == ReminderKind.payment)
        ScheduledMessage(
          id: index,
          title: l.remPaymentTitle(
            expenseLabel(l, payments[r.refId]!.entry.category),
          ),
          body:
              '${fmt.money(payments[r.refId]!.amountMinor, code: payments[r.refId]!.currency)} '
              '${l.dueOn(fmt.date(payments[r.refId]!.entry.nextAfter(now)!))}',
          channel: r.category.name,
          channelName: l.notifPayments,
          at: r.at,
        )
      else
        ScheduledMessage(
          id: index,
          title: r.kind == ReminderKind.overdue
              ? l.remOverdueTitle(tasks[r.refId]!.$2.task.label(l))
              : l.remSoonTitle(tasks[r.refId]!.$2.task.label(l)),
          body: [
            tasks[r.refId]!.$1.displayName,
            if (tasks[r.refId]!.$2.due.dueDate case final d?)
              l.dueOn(fmt.date(d)),
            if (tasks[r.refId]!.$2.due.dueAtM case final m?)
              l.dueAt(fmt.odometer(m)),
          ].join(' · '),
          channel: r.category.name,
          channelName: r.category == ReminderCategory.tuv
              ? l.notifTuv
              : l.notifMaintenance,
          at: r.at,
        ),
  ];
});

/// Hält die Systembenachrichtigungen mit dem Datenbestand synchron.
/// Erkannte Fahrten, zu denen das System bereits eine Mitteilung gezeigt hat.
final announcedTripsProvider = Provider<Set<String>>((ref) => {});

final reminderSyncProvider = Provider<void>((ref) {
  final service = ref.watch(notificationServiceProvider);
  var queue = Future<void>.value();
  ref.listen(reminderMessagesProvider, fireImmediately: true, (_, next) {
    queue = queue.then((_) => service.replaceAll(next)).catchError((_) {});
  });
  ref.listen(pendingTripsProvider, (previous, next) async {
    final settings = ref.read(settingsProvider);
    if (!settings.reminderEnabled(ReminderCategory.pendingTrips)) return;
    final known = {
      for (final t in previous ?? const <Trip>[]) t.id,
      ...ref.read(announcedTripsProvider),
    };
    final l = lookupAppLocalizations(Locale(ref.read(languageProvider)));
    final fmt = ref.read(formattersProvider);
    for (final t in next.where((t) => !known.contains(t.id))) {
      await service.show(
        ScheduledMessage(
          id: 100000 + t.id.hashCode % 100000,
          title: l.remPendingTitle,
          body: l.pendingQuestion(fmt.distance(t.distanceM)),
          channel: ReminderCategory.pendingTrips.name,
          channelName: l.notifPendingTrips,
        ),
      );
    }
  });
});

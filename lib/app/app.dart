import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/database/app_database.dart';
import '../core/sync/sync_controller.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/common.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/auth/presentation/auth_screens.dart';
import '../features/dashboard/presentation/home_screen.dart';
import '../features/detection/data/trip_detector.dart';
import '../features/detection/presentation/detection_screen.dart';
import '../features/documents/data/document_repository.dart';
import '../features/documents/presentation/documents_screen.dart';
import '../features/documents/presentation/report_screen.dart';
import '../features/expenses/data/expense_repository.dart';
import '../features/expenses/presentation/costs_screen.dart';
import '../features/expenses/presentation/expense_form_screen.dart';
import '../features/garage/data/vehicle_repository.dart';
import '../features/garage/presentation/garage_screens.dart';
import '../features/garage/presentation/vehicle_form_screen.dart';
import '../features/maintenance/data/maintenance_repository.dart';
import '../features/maintenance/presentation/maintenance_screens.dart';
import '../features/notifications/data/notification_service.dart';
import '../features/onboarding/presentation/onboarding_screen.dart';
import '../features/recap/presentation/recap_screen.dart';
import '../features/settings/data/settings_controller.dart';
import '../features/settings/presentation/settings_screens.dart';
import '../features/surfaces/data/surface_sync.dart';
import '../features/tracking/data/trip_recorder.dart';
import '../features/tracking/presentation/recording_screen.dart';
import '../features/trips/data/trip_repository.dart';
import '../features/trips/presentation/trip_form_screen.dart';
import '../features/trips/presentation/trips_screen.dart';
import '../l10n/app_localizations.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: '/home',
    redirect: (context, state) {
      final path = state.uri.path;
      final onboarded = ref.read(settingsProvider).onboarded;
      if (!onboarded) {
        return path == '/onboarding' || path.startsWith('/legal')
            ? null
            : '/onboarding';
      }
      if (path == '/onboarding') return '/home';
      if (path == '/auth' && ref.read(authRepositoryProvider) == null) {
        return '/profile';
      }
      return null;
    },
    errorBuilder: (context, _) =>
        Scaffold(body: ErrorState(onRetry: () => context.go('/home'))),
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => _Shell(shell: shell),
        branches: [
          for (final (path, screen) in const [
            ('/home', HomeScreen()),
            ('/garage', GarageScreen()),
            ('/trips', TripsScreen()),
            ('/costs', CostsScreen()),
            ('/profile', ProfileScreen()),
          ])
            StatefulShellBranch(
              routes: [GoRoute(path: path, builder: (_, _) => screen)],
            ),
        ],
      ),
      GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
      GoRoute(
        path: '/auth',
        builder: (_, _) => const AuthScreen(),
        routes: [
          GoRoute(
            path: 'new-password',
            builder: (_, _) => const NewPasswordScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/vehicle/new',
        builder: (_, _) => const VehicleFormScreen(),
      ),
      GoRoute(
        path: '/vehicle/:id',
        builder: (_, s) => VehicleDetailScreen(id: s.pathParameters['id']!),
        routes: [
          GoRoute(
            path: 'edit',
            builder: (_, s) => _Loaded<Vehicle>(
              select: (ref) =>
                  ref.watch(vehicleByIdProvider(s.pathParameters['id']!)).value,
              builder: (v) => VehicleFormScreen(vehicle: v),
            ),
          ),
          GoRoute(
            path: 'maintenance',
            builder: (_, s) =>
                MaintenanceScreen(vehicleId: s.pathParameters['id']!),
          ),
          GoRoute(
            path: 'documents',
            builder: (_, s) =>
                DocumentsScreen(vehicleId: s.pathParameters['id']!),
            routes: [
              GoRoute(
                path: 'new',
                // Die gewählte Datei überlebt keinen Neustart der App.
                redirect: (_, s) => s.extra is File
                    ? null
                    : '/vehicle/${s.pathParameters['id']}/documents',
                builder: (_, s) => DocumentFormScreen(
                  vehicleId: s.pathParameters['id']!,
                  file: s.extra! as File,
                ),
              ),
              GoRoute(
                path: ':document',
                builder: (_, s) => _Loaded<Document>(
                  select: (ref) => ref
                      .watch(documentsProvider(s.pathParameters['id']!))
                      .value
                      ?.where((d) => d.id == s.pathParameters['document'])
                      .firstOrNull,
                  builder: (d) =>
                      DocumentFormScreen(vehicleId: d.vehicleId, document: d),
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'report',
            builder: (_, s) => ReportScreen(vehicleId: s.pathParameters['id']!),
          ),
        ],
      ),
      GoRoute(
        path: '/maintenance/new',
        builder: (_, s) => MaintenanceFormScreen(
          vehicleId: s.uri.queryParameters['vehicle'] ?? '',
        ),
      ),
      GoRoute(
        path: '/maintenance/:id',
        builder: (_, s) => _Loaded<MaintenanceTask>(
          select: (ref) => ref
              .watch(allTasksProvider)
              .value
              ?.where((t) => t.id == s.pathParameters['id'])
              .firstOrNull,
          builder: (t) =>
              MaintenanceFormScreen(vehicleId: t.vehicleId, task: t),
        ),
      ),
      GoRoute(path: '/trip/new', builder: (_, _) => const TripFormScreen()),
      GoRoute(
        path: '/trip/:id',
        builder: (_, s) => _Loaded<Trip>(
          select: (ref) => ref
              .watch(tripsProvider)
              .value
              ?.where((t) => t.id == s.pathParameters['id'])
              .firstOrNull,
          builder: (t) => TripFormScreen(trip: t),
        ),
      ),
      GoRoute(path: '/recap', builder: (_, _) => const RecapScreen()),
      GoRoute(path: '/record', builder: (_, _) => const RecordingScreen()),
      GoRoute(
        path: '/expense/new',
        builder: (_, _) => const ExpenseFormScreen(),
      ),
      GoRoute(
        path: '/expense/:id',
        builder: (_, s) => _Loaded<Expense>(
          select: (ref) => ref
              .watch(allExpensesProvider)
              .value
              ?.where((e) => e.id == s.pathParameters['id'])
              .firstOrNull,
          builder: (e) => ExpenseFormScreen(expense: e),
        ),
      ),
      GoRoute(
        path: '/settings/notifications',
        builder: (_, _) => const NotificationSettingsScreen(),
      ),
      GoRoute(
        path: '/settings/detection',
        builder: (_, _) => const DetectionScreen(),
      ),
      GoRoute(
        path: '/settings/privacy',
        builder: (_, _) => const PrivacyScreen(),
      ),
      GoRoute(
        path: '/legal/:doc',
        builder: (_, s) => LegalScreen(
          document: s.pathParameters['doc'] == 'terms' ? 'terms' : 'privacy',
        ),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// Zeigt ein Formular, sobald der Datensatz da ist, und hält danach daran
/// fest. So flackert es nicht, wenn der Datensatz beim Löschen verschwindet.
class _Loaded<T extends Object> extends ConsumerStatefulWidget {
  const _Loaded({required this.select, required this.builder});
  final T? Function(WidgetRef ref) select;
  final Widget Function(T value) builder;

  @override
  ConsumerState<_Loaded<T>> createState() => _LoadedState<T>();
}

class _LoadedState<T extends Object> extends ConsumerState<_Loaded<T>> {
  T? _value;

  @override
  Widget build(BuildContext context) {
    final value = _value ??= widget.select(ref);
    return value == null
        ? AppScaffold(appBar: const GlassAppBar(), body: const SkeletonList())
        : widget.builder(value);
  }
}

class _Shell extends StatelessWidget {
  const _Shell({required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final safe = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      extendBody: true,
      body: shell,
      bottomNavigationBar: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, safe > 0 ? safe - 8 : 12),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Glass(
              radius: 33,
              child: MediaQuery.removePadding(
                context: context,
                // Sonst rechnet die Leiste den Platz der Statusleiste mit ein.
                removeTop: true,
                removeBottom: true,
                child: NavigationBar(
                  selectedIndex: shell.currentIndex,
                  onDestinationSelected: (i) {
                    HapticFeedback.selectionClick();
                    shell.goBranch(i, initialLocation: i == shell.currentIndex);
                  },
                  destinations: [
                    for (final (icon, label) in [
                      (Icons.speed_rounded, l.navHome),
                      (Icons.garage_rounded, l.navGarage),
                      (Icons.route_rounded, l.navTrips),
                      (Icons.bar_chart_rounded, l.navCosts),
                      (Icons.person_rounded, l.navProfile),
                    ])
                      NavigationDestination(icon: Icon(icon), label: label),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AutoBuddyApp extends ConsumerStatefulWidget {
  const AutoBuddyApp({super.key});

  @override
  ConsumerState<AutoBuddyApp> createState() => _AutoBuddyAppState();
}

class _AutoBuddyAppState extends ConsumerState<AutoBuddyApp> {
  StreamSubscription<void>? _recovery;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _recovery = ref
        .read(authRepositoryProvider)
        ?.passwordRecovery
        .listen((_) => ref.read(routerProvider).go('/auth/new-password'));
    final importer = ref.read(detectedTripImporterProvider);
    _lifecycle = AppLifecycleListener(onResume: importer.run);
    unawaited(_housekeeping());
    unawaited(importer.run());
  }

  Future<void> _housekeeping() async {
    await ref.read(tripRecorderProvider.notifier).recover();
    await ref
        .read(tripRepositoryProvider)
        .purgeRoutes(
          olderThanDays: ref.read(settingsProvider).routeRetentionDays,
        );
    if (mounted) await ref.read(documentRepositoryProvider).cleanUp();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _recovery?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Laufen unabhängig vom sichtbaren Bildschirm.
    ref.watch(reminderSyncProvider);
    ref.watch(surfaceSyncProvider);
    ref.watch(detectionSyncProvider);
    ref.watch(syncControllerProvider.select((_) => null));
    final theme = ref.watch(settingsProvider.select((s) => s.theme));
    return MaterialApp.router(
      title: 'AutoBuddy',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: switch (theme) {
        ThemeChoice.system => ThemeMode.system,
        ThemeChoice.light => ThemeMode.light,
        ThemeChoice.dark => ThemeMode.dark,
      },
      locale: Locale(ref.watch(languageProvider)),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      routerConfig: ref.watch(routerProvider),
    );
  }
}

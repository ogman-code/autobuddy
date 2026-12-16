import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'core/database/app_database.dart';
import 'core/providers.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/documents/data/document_repository.dart';
import 'features/garage/presentation/vehicle_photo.dart';
import 'features/notifications/data/notification_service.dart';
import 'features/settings/data/settings_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Barlow',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });

  final database = AppDatabase.onDevice();
  final notifications = LocalNotificationService();
  final settings = await Settings.load(database);
  final photos = await PhotoStore.open();
  final documents = await DocumentStore.open();

  // Beides ist verzichtbar: Ohne Backend läuft der Gastmodus, ohne
  // Benachrichtigungen bleiben die Fälligkeiten in der App sichtbar.
  final client = await initBackend().catchError((_) => null);
  await notifications.init().catchError((_) {});

  runApp(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(database),
        initialSettingsProvider.overrideWithValue(settings),
        photoStoreProvider.overrideWithValue(photos),
        documentStoreProvider.overrideWithValue(documents),
        notificationServiceProvider.overrideWithValue(notifications),
        supabaseClientProvider.overrideWithValue(client),
      ],
      child: const AutoBuddyApp(),
    ),
  );
}

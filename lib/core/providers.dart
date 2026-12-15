import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'database/app_database.dart';

/// Wird in `main` beziehungsweise in Tests überschrieben.
final databaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError('databaseProvider nicht überschrieben'),
);

typedef Clock = DateTime Function();

/// Austauschbare Uhr, damit Tests feste Zeitpunkte verwenden können.
final clockProvider = Provider<Clock>((ref) => DateTime.now);

const _uuid = Uuid();
String newId() => _uuid.v4();

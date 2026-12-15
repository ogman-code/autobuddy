import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/providers.dart';

/// Ablage der Fahrzeugfotos. Gespeichert wird nur der Dateiname, weil sich der
/// absolute Pfad unter iOS mit jedem Update ändert.
class PhotoStore {
  PhotoStore(this.directory);
  final Directory directory;

  File file(String name) => File(p.join(directory.path, name));

  /// Wählt ein Foto und kopiert es verkleinert in den App-Speicher.
  Future<String?> pick(ImageSource source) async {
    final image = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
      requestFullMetadata: false,
    );
    if (image == null) return null;
    await directory.create(recursive: true);
    final name = '${newId()}.jpg';
    await File(image.path).copy(file(name).path);
    return name;
  }

  Future<void> delete(String name) async {
    final f = file(name);
    if (await f.exists()) await f.delete();
  }

  Future<void> deleteAll() async {
    if (await directory.exists()) await directory.delete(recursive: true);
  }

  static Future<PhotoStore> open() async {
    final base = await getApplicationSupportDirectory();
    return PhotoStore(Directory(p.join(base.path, 'vehicle_photos')));
  }
}

final photoStoreProvider = Provider<PhotoStore>(
  (ref) => throw UnimplementedError('photoStoreProvider nicht überschrieben'),
);

class VehiclePhoto extends ConsumerWidget {
  const VehiclePhoto({super.key, required this.name, this.placeholder});
  final String? name;
  final Widget? placeholder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fallback = placeholder ?? const SizedBox.shrink();
    if (name == null) return fallback;
    return Image.file(
      ref.watch(photoStoreProvider).file(name!),
      fit: BoxFit.cover,
      cacheWidth: 1200,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}

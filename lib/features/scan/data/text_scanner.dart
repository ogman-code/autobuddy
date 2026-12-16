import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../domain/scan_parser.dart';

abstract interface class TextScanner {
  /// Ohne Texterkennung blendet die App die Schaltflächen aus.
  bool get isSupported;

  /// `null`, wenn kein Foto gewählt wurde.
  Future<List<ScanLine>?> scan(ImageSource source);
}

/// Texterkennung von iOS. Das Foto wird nur gelesen und danach gelöscht.
class DeviceTextScanner implements TextScanner {
  static const _channel = MethodChannel('autobuddy/scan');

  @override
  bool get isSupported => defaultTargetPlatform == TargetPlatform.iOS;

  @override
  Future<List<ScanLine>?> scan(ImageSource source) async {
    final image = await ImagePicker().pickImage(
      source: source,
      maxWidth: 3000,
      maxHeight: 3000,
      requestFullMetadata: false,
    );
    if (image == null) return null;
    try {
      final lines = await _channel.invokeListMethod<Map<Object?, Object?>>(
        'recognize',
        image.path,
      );
      return [
        for (final l in lines ?? const <Map<Object?, Object?>>[])
          ScanLine(
            l['text']! as String,
            x: l['x']! as double,
            y: l['y']! as double,
            height: l['height']! as double,
          ),
      ];
    } finally {
      // Kopie im temporären Ordner; das Original in der Mediathek bleibt.
      try {
        await File(image.path).delete();
      } on FileSystemException catch (_) {}
    }
  }
}

final textScannerProvider = Provider<TextScanner>((ref) => DeviceTextScanner());

/// Schaltfläche, die ein Foto aufnimmt oder auswählt und den Text liefert.
class ScanButton extends ConsumerStatefulWidget {
  const ScanButton({super.key, required this.label, required this.onScanned});
  final String label;
  final ValueChanged<List<ScanLine>> onScanned;

  @override
  ConsumerState<ScanButton> createState() => _ScanButtonState();
}

class _ScanButtonState extends ConsumerState<ScanButton> {
  bool _busy = false;

  Future<void> _scan() async {
    final l = context.l;
    FocusScope.of(context).unfocus();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      useRootNavigator: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (value, icon, label) in [
              (ImageSource.camera, Icons.photo_camera_rounded, l.photoCamera),
              (
                ImageSource.gallery,
                Icons.photo_library_rounded,
                l.photoGallery,
              ),
            ])
              ListTile(
                leading: IconBadge(icon),
                title: Text(label),
                onTap: () => Navigator.pop(context, value),
              ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final lines = await ref.read(textScannerProvider).scan(source);
      if (mounted && lines != null) widget.onScanned(lines);
    } catch (_) {
      // Zugriff verweigert, keine Kamera oder Bild nicht lesbar.
      if (mounted) showMessage(context, l.errorGeneric);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: _busy ? null : _scan,
    icon: _busy
        ? const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          )
        : const Icon(Icons.document_scanner_rounded, size: 20),
    label: Text(widget.label),
  );
}

import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

enum DocumentSource { scan, camera, gallery, file }

/// Zugriff auf Scanner, Auswahl und Vorschau des Geräts.
abstract interface class DocumentDevice {
  List<DocumentSource> get sources;

  /// `null`, wenn nichts ausgewählt wurde.
  Future<File?> pick(DocumentSource source);

  /// Vorschau des Systems, mit der sich die Datei auch teilen lässt.
  bool get canPreview;
  Future<void> preview(File file, {required String title});

  /// Hängt PDF-Dateien an [base] an. Liefert jene, die sich nicht einfügen
  /// ließen, auf Geräten ohne diese Funktion also alle.
  Future<List<File>> append(File base, List<File> files);
}

class PlatformDocumentDevice implements DocumentDevice {
  static const _channel = MethodChannel('autobuddy/documents');
  bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;

  @override
  List<DocumentSource> get sources => [
    _ios ? DocumentSource.scan : DocumentSource.camera,
    DocumentSource.gallery,
    DocumentSource.file,
  ];

  @override
  Future<File?> pick(DocumentSource source) async {
    final path = switch (source) {
      DocumentSource.scan => await _channel.invokeMethod<String>('scan'),
      DocumentSource.camera => await _image(ImageSource.camera),
      DocumentSource.gallery => await _image(ImageSource.gallery),
      DocumentSource.file => (await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'PDF, JPG, PNG',
            extensions: ['pdf', 'jpg', 'jpeg', 'png'],
            mimeTypes: ['application/pdf', 'image/jpeg', 'image/png'],
            uniformTypeIdentifiers: [
              'com.adobe.pdf',
              'public.jpeg',
              'public.png',
            ],
          ),
        ],
      ))?.path,
    };
    return path == null ? null : File(path);
  }

  /// Verkleinert, ohne dass Kleingedrucktes unleserlich wird. Dabei entsteht
  /// aus HEIC ein JPG.
  Future<String?> _image(ImageSource source) async =>
      (await ImagePicker().pickImage(
        source: source,
        maxWidth: 2400,
        maxHeight: 2400,
        imageQuality: 80,
        requestFullMetadata: false,
      ))?.path;

  @override
  bool get canPreview => _ios;

  @override
  Future<void> preview(File file, {required String title}) =>
      _channel.invokeMethod('preview', {'path': file.path, 'title': title});

  @override
  Future<List<File>> append(File base, List<File> files) async {
    if (files.isEmpty || !_ios) return files;
    final skipped = await _channel.invokeListMethod<String>('append', {
      'base': base.path,
      'paths': [for (final f in files) f.path],
    });
    return [for (final path in skipped ?? const <String>[]) File(path)];
  }
}

final documentDeviceProvider = Provider<DocumentDevice>(
  (ref) => PlatformDocumentDevice(),
);

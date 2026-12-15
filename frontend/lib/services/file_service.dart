import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

class PickedFile {
  PickedFile({required this.bytes, required this.filename, required this.mimeType});

  final Uint8List bytes;
  final String filename;
  final String mimeType;
}

class FileService {
  FileService._();

  static final ImagePicker _picker = ImagePicker();

  static String _mimeFor(String filename) {
    final lower = filename.toLowerCase();
    if (lower.endsWith('.pdf')) return 'application/pdf';
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    return 'application/octet-stream';
  }

  /// Pick a document (image or PDF) using the system file browser.
  static Future<PickedFile?> pickDocument() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    return PickedFile(
      bytes: bytes,
      filename: file.name,
      mimeType: _mimeFor(file.name),
    );
  }

  /// Capture or select an image from the camera or gallery.
  static Future<PickedFile?> pickImage({bool fromCamera = false}) async {
    final file = await _picker.pickImage(
      source: fromCamera ? ImageSource.camera : ImageSource.gallery,
      imageQuality: 88,
      maxWidth: 2000,
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    return PickedFile(
      bytes: bytes,
      filename: file.name.isEmpty ? 'image.jpg' : file.name,
      mimeType: _mimeFor(file.name.isEmpty ? 'image.jpg' : file.name),
    );
  }

  static Future<List<PickedFile>> pickImages() async {
    final files = await _picker.pickMultiImage(imageQuality: 88, maxWidth: 2000);
    final picked = <PickedFile>[];
    for (final file in files) {
      final bytes = await file.readAsBytes();
      picked.add(
        PickedFile(
          bytes: bytes,
          filename: file.name.isEmpty ? 'image.jpg' : file.name,
          mimeType: _mimeFor(file.name.isEmpty ? 'image.jpg' : file.name),
        ),
      );
    }
    return picked;
  }

  static String formatBytes(int? bytes) {
    if (bytes == null) return '—';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'local_video_preview_page.dart';
import 'picked_video_file.dart';

/// On web, never read [PlatformFile.path] — it throws.
String localFilePath(PlatformFile file) {
  if (kIsWeb) return '';
  return file.path ?? '';
}

String? localFilePathOrNull(PlatformFile file) {
  if (kIsWeb) return null;
  return file.path;
}

void openPickedVideoPreview(BuildContext context, {required String title, required PickedVideoFile file}) {
  if (kIsWeb && !file.canPreviewOnWeb) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Preview needs the file loaded in memory. Use a smaller MP4, or upload first and play from Watch videos.',
        ),
      ),
    );
    return;
  }
  final bytes = file.bytes;
  if (bytes == null || bytes.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No video data for preview on this device.')),
    );
    return;
  }
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => LocalVideoPreviewPage(title: title, bytes: bytes, mimeType: file.mimeType),
    ),
  );
}

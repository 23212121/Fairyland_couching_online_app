import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

/// Snapshot of a picked video — never holds [PlatformFile] (web [PlatformFile.path] throws).
class PickedVideoFile {
  PickedVideoFile({
    required this.name,
    required this.size,
    this.bytes,
    this.readStream,
    this.diskPath,
  });

  factory PickedVideoFile.fromPlatform(PlatformFile file) {
    return PickedVideoFile(
      name: file.name,
      size: file.size,
      bytes: file.bytes,
      readStream: file.readStream,
      diskPath: kIsWeb ? null : file.path,
    );
  }

  final String name;
  final int size;
  final Uint8List? bytes;
  final Stream<List<int>>? readStream;
  final String? diskPath;

  bool get hasUploadSource {
    if (bytes != null && bytes!.isNotEmpty) return true;
    if (readStream != null) return true;
    if (!kIsWeb && diskPath != null && diskPath!.isNotEmpty) return true;
    return false;
  }

  bool get canPreviewOnWeb => bytes != null && bytes!.isNotEmpty;

  String get mimeType {
    final dot = name.lastIndexOf('.');
    final ext = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
    return switch (ext) {
      'webm' => 'video/webm',
      'mov' => 'video/quicktime',
      _ => 'video/mp4',
    };
  }
}

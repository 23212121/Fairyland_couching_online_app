import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../picked_video_file.dart';

/// Reads a byte range without loading the whole file into memory.
Future<Uint8List> readVideoChunk(PickedVideoFile file, int start, int length) async {
  if (start < 0 || length <= 0) {
    return Uint8List(0);
  }
  if (!kIsWeb && file.diskPath != null && file.diskPath!.isNotEmpty) {
    final access = await File(file.diskPath!).open(mode: FileMode.read);
    try {
      await access.setPosition(start);
      final buffer = Uint8List(length);
      var read = 0;
      while (read < length) {
        final n = await access.readInto(buffer, read, length);
        if (n <= 0) break;
        read += n;
      }
      return read == length ? buffer : Uint8List.sublistView(buffer, 0, read);
    } finally {
      await access.close();
    }
  }
  if (file.readStream != null) {
    return _readFromStream(file.readStream!, start, length);
  }
  if (file.bytes != null) {
    final end = (start + length).clamp(0, file.bytes!.length);
    if (start >= file.bytes!.length) return Uint8List(0);
    return Uint8List.sublistView(file.bytes!, start, end);
  }
  throw StateError('This file cannot be read in chunks. Pick the video again.');
}

Future<Uint8List> _readFromStream(Stream<List<int>> stream, int start, int length) async {
  var skipped = 0;
  final out = BytesBuilder(copy: false);
  await for (final chunk in stream) {
    if (skipped < start) {
      final need = start - skipped;
      if (chunk.length <= need) {
        skipped += chunk.length;
        continue;
      }
      final from = need;
      skipped = start;
      final slice = chunk.sublist(from);
      if (out.length < length) {
        final take = (length - out.length).clamp(0, slice.length);
        out.add(slice.sublist(0, take));
      }
    } else {
      if (out.length >= length) break;
      final take = (length - out.length).clamp(0, chunk.length);
      out.add(chunk.sublist(0, take));
    }
    if (out.length >= length) break;
  }
  return out.toBytes();
}
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../picked_video_file.dart';
import 'video_chunk_reader.dart';
import 'web_video_blob.dart';

/// Reads multipart video parts sequentially (required for single-use web file streams).
class VideoPartByteReader {
  VideoPartByteReader(this.video);

  final PickedVideoFile video;
  StreamIterator<List<int>>? _streamIt;
  int _streamOffset = 0;

  bool get usesSequentialStream =>
      kIsWeb && !video.allowsParallelChunkReads && video.readStream != null;

  Future<void> prepare() async {
    if (!usesSequentialStream) return;
    _streamIt = StreamIterator(video.readStream!);
    _streamOffset = 0;
  }

  Future<Uint8List> readPart(int partNumber, int partSize, int totalParts) async {
    final start = (partNumber - 1) * partSize;
    final len = partNumber < totalParts ? partSize : (video.size - start);
    if (len <= 0) return Uint8List(0);

    if (video.webBlob != null) {
      return (video.webBlob as WebVideoBlob).readRange(start, len);
    }
    if (!usesSequentialStream) {
      return readVideoChunk(video, start, len);
    }
    if (_streamIt == null) {
      await prepare();
    }
    if (start < _streamOffset) {
      throw StateError('Cannot read part $partNumber again on web — upload parts in order or re-pick the file.');
    }
    while (_streamOffset < start) {
      final skip = start - _streamOffset;
      await _discard(skip);
    }
    return _take(len);
  }

  Future<void> _discard(int bytes) async {
    var left = bytes;
    while (left > 0) {
      if (!await _streamIt!.moveNext()) {
        throw StateError('Video stream ended before expected offset');
      }
      final chunk = _streamIt!.current;
      if (chunk.length <= left) {
        _streamOffset += chunk.length;
        left -= chunk.length;
      } else {
        _streamOffset += left;
        left = 0;
      }
    }
  }

  Future<Uint8List> _take(int length) async {
    final out = BytesBuilder(copy: false);
    while (out.length < length) {
      if (!await _streamIt!.moveNext()) {
        break;
      }
      final chunk = _streamIt!.current;
      final need = length - out.length;
      if (chunk.length <= need) {
        out.add(chunk);
        _streamOffset += chunk.length;
      } else {
        out.add(chunk.sublist(0, need));
        _streamOffset += need;
      }
    }
    return out.toBytes();
  }
}
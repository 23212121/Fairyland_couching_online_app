import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart';

/// Random-access reads from an in-memory [File] via Blob.slice (enables parallel multipart upload on web).
class WebVideoBlob {
  WebVideoBlob(this._file);

  final File _file;

  int get size => _file.size;

  Future<Uint8List> readRange(int start, int length) async {
    if (start < 0 || length <= 0) return Uint8List(0);
    final end = start + length;
    final blob = _file.slice(start, end);
    final reader = FileReader();
    final completer = Completer<Uint8List>();

    void onLoadEnd(Event _) {
      final result = reader.result;
      if (result != null && result.isA<JSArrayBuffer>()) {
        completer.complete((result as JSArrayBuffer).toDart.asUint8List());
      } else if (!completer.isCompleted) {
        completer.completeError(StateError('Could not read video chunk'));
      }
    }

    void onError(Event _) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('Browser failed to read video chunk'));
      }
    }

    reader.addEventListener('loadend', onLoadEnd.toJS);
    reader.addEventListener('error', onError.toJS);
    reader.readAsArrayBuffer(blob);
    try {
      return await completer.future;
    } finally {
      reader.removeEventListener('loadend', onLoadEnd.toJS);
      reader.removeEventListener('error', onError.toJS);
    }
  }
}
import 'dart:typed_data';

/// Web-only handle for random-access reads from a picked browser File (see [web_video_blob_web.dart]).
class WebVideoBlob {
  WebVideoBlob._();

  int get size => 0;

  Future<Uint8List> readRange(int start, int length) async {
    throw UnsupportedError('WebVideoBlob is only available on Flutter web');
  }
}
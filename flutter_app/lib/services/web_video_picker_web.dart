import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart';

import '../picked_video_file.dart';
import 'web_video_blob_web.dart';

/// Picks a video on Flutter web and keeps the [File] for parallel Blob.slice reads.
Future<PickedVideoFile?> pickLargeVideoForUpload({
  required List<String> allowedExtensions,
}) async {
  final completer = Completer<PickedVideoFile?>();
  final input = HTMLInputElement()
    ..type = 'file'
    ..style.display = 'none'
    ..accept = allowedExtensions.map((e) => '.$e').join(',');

  var done = false;

  void finish(PickedVideoFile? file) {
    if (done) return;
    done = true;
    input.remove();
    if (!completer.isCompleted) completer.complete(file);
  }

  void onChange(Event _) {
    final file = input.files?.item(0);
    if (file == null) {
      finish(null);
      return;
    }
    finish(PickedVideoFile(
      name: file.name,
      size: file.size,
      webBlob: WebVideoBlob(file),
    ));
  }

  void onCancel(Event _) {
    Future<void>.delayed(const Duration(milliseconds: 400), () {
      if (!done) finish(null);
    });
  }

  input.addEventListener('change', onChange.toJS);
  input.addEventListener('cancel', onCancel.toJS);
  document.body?.appendChild(input);
  input.click();

  return completer.future;
}
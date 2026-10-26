import 'dart:html' as html;
import 'dart:typed_data';

String? webVideoObjectUrl(Uint8List bytes, String mime) {
  final blob = html.Blob([bytes], mime);
  return html.Url.createObjectUrlFromBlob(blob);
}

void revokeWebVideoObjectUrl(String url) {
  html.Url.revokeObjectUrl(url);
}

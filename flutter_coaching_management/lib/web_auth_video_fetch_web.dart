import 'dart:html' as html;
import 'dart:typed_data';

/// Loads a video through the API with [Authorization] (works when presigned S3 is blocked in the browser).
Future<String?> fetchAuthorizedVideoBlobUrl({
  required String fileUrl,
  required String accessToken,
  String mimeType = 'video/mp4',
}) async {
  if (accessToken.isEmpty) return null;
  try {
    final request = await html.HttpRequest.request(
      fileUrl,
      method: 'GET',
      requestHeaders: {'Authorization': 'Bearer $accessToken'},
      responseType: 'arraybuffer',
    );
    if (request.status != 200) return null;
    final buffer = request.response;
    if (buffer is! ByteBuffer) return null;
    final blob = html.Blob([buffer], mimeType);
    return html.Url.createObjectUrlFromBlob(blob);
  } catch (_) {
    return null;
  }
}

void revokeAuthorizedVideoBlobUrl(String url) {
  html.Url.revokeObjectUrl(url);
}

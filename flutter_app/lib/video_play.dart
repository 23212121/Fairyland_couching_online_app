import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api.dart';
import 'format.dart';
import 'session.dart';
import 'video_player_page.dart';

/// Browsers cannot play S3 presigned URLs without bucket CORS, and the HTML video tag cannot send Authorization headers.
String videoStreamUrl({
  required String apiBase,
  required String accessToken,
  required String path,
  required String presignedUrl,
}) {
  // Browsers cannot attach Authorization on <video src>. Use presigned S3 only when reachable
  // (local MinIO URLs fail in Chrome). Otherwise stream via gateway ?access_token=.
  if (kIsWeb && presignedUrl.isNotEmpty && presignedUrlReachableOnDevice(presignedUrl)) {
    return presignedUrl;
  }
  if (kIsWeb && accessToken.isNotEmpty) {
    final base = apiBase.endsWith('/') ? apiBase.substring(0, apiBase.length - 1) : apiBase;
    return '$base$path?access_token=${Uri.encodeComponent(accessToken)}';
  }
  // Mobile/emulator: presigned URLs often point at localhost/minio (unreachable). Stream via API gateway.
  if (!kIsWeb && accessToken.isNotEmpty) {
    final base = apiBase.endsWith('/') ? apiBase.substring(0, apiBase.length - 1) : apiBase;
    return '$base$path';
  }
  if (accessToken.isNotEmpty) {
    final base = apiBase.endsWith('/') ? apiBase.substring(0, apiBase.length - 1) : apiBase;
    return '$base$path?access_token=${Uri.encodeComponent(accessToken)}';
  }
  return presignedUrl;
}

Map<String, String> videoAuthHeaders(String? accessToken) {
  if (accessToken == null || accessToken.isEmpty) return const {};
  return {'Authorization': 'Bearer $accessToken'};
}

bool presignedUrlReachableOnDevice(String url) {
  if (url.isEmpty) return false;
  final host = Uri.tryParse(url)?.host.toLowerCase();
  if (host == null || host.isEmpty) return false;
  const local = {'localhost', '127.0.0.1', 'minio', 'host.docker.internal'};
  return !local.contains(host);
}

String apiFileStreamUrl(String apiBase, String path) {
  final base = apiBase.endsWith('/') ? apiBase.substring(0, apiBase.length - 1) : apiBase;
  return '$base$path';
}

bool isVideoEntry(Map<String, dynamic> file) {
  final kind = file['kind']?.toString().toUpperCase();
  if (kind == 'VIDEO') return true;
  final type = file['contentType']?.toString() ?? '';
  return type.startsWith('video/');
}

Future<void> openMaterialVideo(BuildContext context, WidgetRef ref, Map<String, dynamic> video) async {
  try {
    final session = ref.read(sessionProvider);
    final play = await ref.read(apiProvider).materialPlayUrl(video['id'].toString());
    if (!context.mounted) return;
    final id = video['id'].toString();
    final url = videoStreamUrl(
      apiBase: session.apiBase,
      accessToken: session.accessToken ?? '',
      path: '/api/materials/$id/file',
      presignedUrl: play['playUrl']?.toString() ?? '',
    );
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) => S3MediaPlayerPage(
          title: play['title']?.toString() ?? video['name']?.toString() ?? 'Video',
          playUrl: url,
          authFileUrl: apiFileStreamUrl(session.apiBase, '/api/materials/$id/file'),
          accessToken: session.accessToken,
          qualityLabel: videoQualityLabel(
            fileName: video['name']?.toString() ?? video['fileName']?.toString(),
            contentType: play['contentType']?.toString() ?? video['contentType']?.toString(),
            sizeBytes: video['sizeBytes'] as num?,
          ),
        ),
      ),
    );
  } catch (err) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorText(err))));
    }
  }
}

Future<void> openMenuVideo(BuildContext context, WidgetRef ref, Map<String, dynamic> video) async {
  try {
    final session = ref.read(sessionProvider);
    final play = await ref.read(apiProvider).menuFilePlayUrl(video['id'].toString());
    if (!context.mounted) return;
    final id = video['id'].toString();
    final url = videoStreamUrl(
      apiBase: session.apiBase,
      accessToken: session.accessToken ?? '',
      path: '/api/menu-files/$id/file',
      presignedUrl: play['playUrl']?.toString() ?? '',
    );
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) => S3MediaPlayerPage(
          title: play['title']?.toString() ?? video['title']?.toString() ?? 'Video',
          playUrl: url,
          authFileUrl: apiFileStreamUrl(session.apiBase, '/api/menu-files/$id/file'),
          accessToken: session.accessToken,
          qualityLabel: '${video['menuPath'] ?? 'Study menu'} · ${videoQualityLabel(
            fileName: video['fileName']?.toString(),
            contentType: play['contentType']?.toString() ?? video['contentType']?.toString(),
            sizeBytes: video['sizeBytes'] as num?,
          )}',
        ),
      ),
    );
  } catch (err) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorText(err))));
    }
  }
}

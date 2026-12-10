import 'dart:async';

import 'package:dio/dio.dart';
import '../api.dart';
import '../picked_video_file.dart';
import 'video_chunk_reader.dart';

class MultipartUploadProgress {
  MultipartUploadProgress({
    required this.uploadedBytes,
    required this.totalBytes,
    required this.uploadedParts,
    required this.totalParts,
    required this.status,
    this.bytesPerSecond = 0,
    this.etaSeconds,
  });

  final int uploadedBytes;
  final int totalBytes;
  final int uploadedParts;
  final int totalParts;
  final String status;
  final double bytesPerSecond;
  final int? etaSeconds;

  double get fraction => totalBytes == 0 ? 0 : (uploadedBytes / totalBytes).clamp(0, 1);
}

class MultipartVideoUploadService {
  MultipartVideoUploadService(this.api);

  final Api api;
  final Dio _s3 = Dio(BaseOptions(
    connectTimeout: const Duration(minutes: 2),
    receiveTimeout: const Duration(minutes: 30),
    sendTimeout: const Duration(minutes: 30),
    validateStatus: (code) => code != null && code >= 200 && code < 300,
  ));

  bool _paused = false;
  bool _cancelled = false;
  String? _sessionId;

  String? get sessionId => _sessionId;

  void pause() => _paused = true;

  void resumeUpload() => _paused = false;

  void cancel() {
    _cancelled = true;
    _paused = false;
  }

  Future<Map<String, dynamic>> upload({
    required PickedVideoFile video,
    required String menuId,
    required String title,
    String? description,
    String? catalogCourseId,
    String? catalogChapterId,
    String? existingSessionId,
    void Function(MultipartUploadProgress progress)? onProgress,
  }) async {
    _cancelled = false;
    _paused = false;

    late int partSize;
    late int totalParts;
    late int parallel;
    late int retries;

    if (existingSessionId != null) {
      _sessionId = existingSessionId;
      final status = await api.videoUploadStatus(existingSessionId);
      partSize = (status['partSizeBytes'] as num).toInt();
      totalParts = (status['totalParts'] as num).toInt();
      parallel = 4;
      retries = 3;
    } else {
      final session = await api.initiateVideoUpload(
        fileName: video.name,
        fileSize: video.size,
        contentType: video.mimeType,
        menuId: menuId,
        title: title,
        description: description,
        catalogCourseId: catalogCourseId,
        catalogChapterId: catalogChapterId,
      );
      _sessionId = session['sessionId']?.toString();
      partSize = (session['partSizeBytes'] as num).toInt();
      totalParts = (session['totalParts'] as num).toInt();
      parallel = (session['parallelParts'] as num?)?.toInt() ?? 4;
      retries = (session['retryAttempts'] as num?)?.toInt() ?? 3;
    }

    final started = DateTime.now();
    void emit(String status, int uploadedBytes, int uploadedPartCount) {
      final now = DateTime.now();
      final overall = now.difference(started).inMilliseconds;
      final speed = overall > 0 ? (uploadedBytes * 1000) / overall : 0.0;
      int? eta;
      if (speed > 0) {
        eta = ((video.size - uploadedBytes) / speed).round();
      }
      onProgress?.call(MultipartUploadProgress(
        uploadedBytes: uploadedBytes,
        totalBytes: video.size,
        uploadedParts: uploadedPartCount,
        totalParts: totalParts,
        status: status,
        bytesPerSecond: speed,
        etaSeconds: eta,
      ));
    }

    while (true) {
      if (_cancelled) {
        await api.abortVideoUpload(_sessionId!);
        throw DioException(requestOptions: RequestOptions(path: '/upload'), message: 'Upload cancelled');
      }
      while (_paused) {
        final status = await api.videoUploadStatus(_sessionId!);
        emit('Paused', (status['uploadedBytes'] as num?)?.toInt() ?? 0, (status['uploadedParts'] as num?)?.toInt() ?? 0);
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }

      final status = await api.videoUploadStatus(_sessionId!);
      final missing = (status['missingParts'] as List? ?? []).map((e) => (e as num).toInt()).toList();
      final uploadedBytes = (status['uploadedBytes'] as num?)?.toInt() ?? 0;
      final uploadedParts = (status['uploadedParts'] as num?)?.toInt() ?? 0;
      emit('Uploading', uploadedBytes, uploadedParts);
      if (missing.isEmpty) break;

      for (var offset = 0; offset < missing.length; offset += parallel) {
        final batch = missing.skip(offset).take(parallel).toList();
        final signed = await api.videoUploadPartUrls(_sessionId!, batch);
        await _uploadBatch(
          video: video,
          sessionId: _sessionId!,
          signed: signed,
          partSize: partSize,
          totalParts: totalParts,
          retries: retries,
        );
      }
    }

    emit('Finishing', video.size, totalParts);
    return api.completeVideoUpload(_sessionId!);
  }

  Future<void> _uploadBatch({
    required PickedVideoFile video,
    required String sessionId,
    required Map<String, dynamic> signed,
    required int partSize,
    required int totalParts,
    required int retries,
  }) async {
    final items = (signed['parts'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    await Future.wait(items.map((row) async {
      final partNumber = (row['partNumber'] as num).toInt();
      final url = row['uploadUrl']?.toString() ?? '';
      final start = (partNumber - 1) * partSize;
      final len = partNumber < totalParts ? partSize : (video.size - start);
      await _uploadOne(
        video: video,
        start: start,
        length: len,
        url: url,
        contentType: video.mimeType,
        retries: retries,
        refreshUrl: () async {
          final fresh = await api.videoUploadPartUrls(sessionId, [partNumber]);
          final parts = fresh['parts'] as List? ?? [];
          if (parts.isEmpty) throw StateError('No upload URL');
          return Map<String, dynamic>.from(parts.first as Map)['uploadUrl']?.toString() ?? '';
        },
      );
    }));
  }

  Future<void> _uploadOne({
    required PickedVideoFile video,
    required int start,
    required int length,
    required String url,
    required String contentType,
    required int retries,
    required Future<String> Function() refreshUrl,
  }) async {
    var attempt = 0;
    var currentUrl = url;
    while (true) {
      if (_cancelled) return;
      try {
        final chunk = await readVideoChunk(video, start, length);
        final response = await _s3.put(
          currentUrl,
          data: chunk,
          options: Options(
            headers: {
              Headers.contentTypeHeader: contentType,
              Headers.contentLengthHeader: chunk.length,
            },
            responseType: ResponseType.plain,
          ),
        );
        final etag = response.headers.value('etag');
        if (etag == null || etag.isEmpty) {
          throw DioException(requestOptions: RequestOptions(path: url), message: 'S3 did not return an ETag');
        }
        return;
      } catch (err) {
        attempt++;
        if (attempt > retries) rethrow;
        await Future<void>.delayed(Duration(seconds: attempt));
        currentUrl = await refreshUrl();
      }
    }
  }
}

bool useMultipartVideoUpload(int bytes) => bytes > 80 * 1024 * 1024;
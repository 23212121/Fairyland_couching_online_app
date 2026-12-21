import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../api.dart';
import '../picked_video_file.dart';
import 'video_part_byte_reader.dart';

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
    sendTimeout: const Duration(minutes: 90),
    validateStatus: (code) => code != null && code >= 200 && code < 300,
  ));

  bool _paused = false;
  bool _cancelled = false;
  bool _useApiProxy = false;
  DateTime? _lastAuthRefresh;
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
    String? menuId,
    bool contentLibrary = false,
    required String title,
    String? description,
    String? catalogSubjectId,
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
    final partReader = VideoPartByteReader(video);
    await partReader.prepare();
    _useApiProxy = false;
    _lastAuthRefresh = null;
    await _maybeRefreshAuth();

    if (existingSessionId != null) {
      _sessionId = existingSessionId;
      final status = await api.videoUploadStatus(existingSessionId);
      partSize = (status['partSizeBytes'] as num).toInt();
      totalParts = (status['totalParts'] as num).toInt();
      parallel = (status['parallelParts'] as num?)?.toInt() ?? 6;
      retries = 3;
    } else {
      final session = await api.initiateVideoUpload(
        fileName: video.name,
        fileSize: video.size,
        contentType: video.mimeType,
        menuId: menuId,
        contentLibrary: contentLibrary,
        title: title,
        description: description,
        catalogSubjectId: catalogSubjectId,
        catalogCourseId: catalogCourseId,
        catalogChapterId: catalogChapterId,
      );
      _sessionId = session['sessionId']?.toString();
      partSize = (session['partSizeBytes'] as num).toInt();
      totalParts = (session['totalParts'] as num).toInt();
      parallel = (session['parallelParts'] as num?)?.toInt() ?? 6;
      retries = (session['retryAttempts'] as num?)?.toInt() ?? 3;
    }
    if (partReader.usesSequentialStream) {
      parallel = 1;
    } else if (kIsWeb) {
      parallel = parallel.clamp(1, 6);
    }
    if (_useApiProxy && partReader.usesSequentialStream) {
      parallel = 1;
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
      await _maybeRefreshAuth();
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

      final ordered = List<int>.from(missing)..sort();
      for (var offset = 0; offset < ordered.length; offset += parallel) {
        final batch = ordered.skip(offset).take(parallel).toList();
        if (_useApiProxy) {
          await _uploadBatchProxy(
            sessionId: _sessionId!,
            partReader: partReader,
            partNumbers: batch,
            partSize: partSize,
            totalParts: totalParts,
            retries: retries,
          );
        } else {
          final signed = await api.videoUploadPartUrls(_sessionId!, batch);
          try {
            await _uploadBatch(
              video: video,
              partReader: partReader,
              sessionId: _sessionId!,
              signed: signed,
              partSize: partSize,
              totalParts: totalParts,
              retries: retries,
            );
          } catch (err) {
            if (!kIsWeb || _useApiProxy || !_isDirectStorageFailure(err)) rethrow;
            _useApiProxy = true;
            parallel = 1;
            await _uploadBatchProxy(
              sessionId: _sessionId!,
              partReader: partReader,
              partNumbers: batch,
              partSize: partSize,
              totalParts: totalParts,
              retries: retries,
            );
          }
        }
      }
    }

    emit('Finishing', video.size, totalParts);
    return api.completeVideoUpload(_sessionId!);
  }

  Future<void> _uploadBatchProxy({
    required String sessionId,
    required VideoPartByteReader partReader,
    required List<int> partNumbers,
    required int partSize,
    required int totalParts,
    required int retries,
  }) async {
    if (partReader.usesSequentialStream) {
      for (final partNumber in partNumbers) {
        await _uploadOneProxy(
          sessionId: sessionId,
          partReader: partReader,
          partNumber: partNumber,
          partSize: partSize,
          totalParts: totalParts,
          retries: retries,
        );
      }
      return;
    }
    await Future.wait(partNumbers.map((partNumber) => _uploadOneProxy(
          sessionId: sessionId,
          partReader: partReader,
          partNumber: partNumber,
          partSize: partSize,
          totalParts: totalParts,
          retries: retries,
        )));
  }

  Future<void> _uploadBatch({
    required PickedVideoFile video,
    required VideoPartByteReader partReader,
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
      await _uploadOne(
        partReader: partReader,
        partNumber: partNumber,
        partSize: partSize,
        totalParts: totalParts,
        video: video,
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

  Future<void> _uploadOneProxy({
    required String sessionId,
    required VideoPartByteReader partReader,
    required int partNumber,
    required int partSize,
    required int totalParts,
    required int retries,
  }) async {
    var attempt = 0;
    while (true) {
      if (_cancelled) return;
      try {
        final chunk = await partReader.readPart(partNumber, partSize, totalParts);
        await api.uploadVideoPartProxy(sessionId, partNumber, chunk);
        return;
      } catch (err) {
        attempt++;
        if (attempt > retries) rethrow;
        await Future<void>.delayed(Duration(seconds: attempt));
      }
    }
  }

  Future<void> _uploadOne({
    required PickedVideoFile video,
    required VideoPartByteReader partReader,
    required int partNumber,
    required int partSize,
    required int totalParts,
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
        final chunk = await partReader.readPart(partNumber, partSize, totalParts);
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

  Future<void> _maybeRefreshAuth() async {
    final now = DateTime.now();
    if (_lastAuthRefresh != null && now.difference(_lastAuthRefresh!) < const Duration(minutes: 8)) {
      return;
    }
    _lastAuthRefresh = now;
    await api.refreshAuthForLongRunning();
  }
}

bool useMultipartVideoUpload(int bytes) => bytes > 80 * 1024 * 1024;

bool _isDirectStorageFailure(Object err) {
  if (err is! DioException) return false;
  final status = err.response?.statusCode;
  if (status == 401 || status == 403) return false;
  final path = err.requestOptions.uri.path;
  if (path.contains('/api/videos/upload') || path.contains('/api/auth/')) return false;
  return true;
}
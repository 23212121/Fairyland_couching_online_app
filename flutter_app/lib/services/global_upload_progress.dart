import '../format.dart';
import '../pages/video_library/upload_video_session.dart';

/// Reports byte progress into [UploadVideoSession] for [GlobalUploadProgressBar].
void reportGlobalUploadBytes(
  UploadVideoSession session, {
  required int sent,
  required int total,
  required String fileLabel,
  DateTime? startedAt,
  bool uploading = true,
}) {
  if (total <= 0) return;
  final started = startedAt ?? session.uploadStartedAt ?? DateTime.now();
  session.uploadLabel = fileLabel;
  session.uploadTotalBytes = total;
  session.uploadStartedAt ??= started;
  final elapsedSec = DateTime.now().difference(started).inMilliseconds / 1000.0;
  final fraction = (sent / total).clamp(0.0, 1.0);
  final speed = elapsedSec > 0.3 ? sent / elapsedSec : 0.0;
  final remaining = total - sent;
  final eta = speed > 0 && remaining > 0 ? (remaining / speed).round() : null;
  final elapsedLabel = formatUploadElapsed(started);
  final status = '${uploadProgressLabel(fraction)} · ${formatBytes(sent)} / ${formatBytes(total)} · $elapsedLabel'
      '${eta != null && eta > 0 ? ' · ~${formatUploadEta(eta)} left' : ''}';
  session.patchUploadProgress(
    uploading: uploading,
    progress: fraction,
    uploadedBytes: sent,
    uploadSpeed: speed,
    uploadEtaSeconds: eta,
    videoStatus: status,
  );
}

void beginGlobalUpload(UploadVideoSession session, {required String fileLabel, required int totalBytes}) {
  session.uploadLabel = fileLabel;
  session.uploadTotalBytes = totalBytes;
  session.uploadStartedAt = DateTime.now();
  session.patchUploadProgress(
    uploading: true,
    failed: false,
    done: false,
    progress: 0,
    uploadedBytes: 0,
    uploadSpeed: 0,
    uploadEtaSeconds: null,
    videoStatus: 'Starting upload…',
  );
}

void finishGlobalUpload(UploadVideoSession session, {bool failed = false}) {
  session.patchUploadProgress(
    uploading: false,
    done: !failed,
    failed: failed,
    progress: failed ? session.progress : 1,
    videoStatus: failed ? (session.videoStatus ?? 'Upload failed') : 'Upload complete',
  );
  session.uploadStartedAt = null;
}
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../picked_video_file.dart';

/// Persists upload form state when navigating away from the upload page.
final uploadVideoSessionProvider = ChangeNotifierProvider<UploadVideoSession>((ref) => UploadVideoSession());

class UploadVideoSession extends ChangeNotifier {
  PickedVideoFile? video;
  String? videoStatus;
  double progress = 0;
  bool uploading = false;
  bool failed = false;
  bool done = false;

  String title = '';
  String topic = '';
  String description = '';
  String? academicYear;
  String? classMenuId;
  String? sectionMenuId;
  String? subjectMenuId;
  /// Child folder under [subjectMenuId] when topics are nested (upload target).
  String? subjectSubfolderMenuId;
  String visibility = 'all';
  bool notifyStudents = true;
  DateTime? publishAt;
  String workflowStatus = 'Draft';
  List<int>? thumbnailBytes;
  String? thumbnailName;
  String? multipartSessionId;
  int uploadedBytes = 0;
  double uploadSpeed = 0;
  int? uploadEtaSeconds;
  String? catalogClassId;
  String? catalogSectionId;
  String? catalogCourseId;
  String? catalogChapterId;
  String? catalogSubjectId;
  /// Display name for uploads not tied to [video] (bulk / study menu).
  String? uploadLabel;
  int? uploadTotalBytes;
  DateTime? uploadStartedAt;
  bool notifyTeachers = true;

  String get activeUploadName =>
      (uploadLabel != null && uploadLabel!.isNotEmpty) ? uploadLabel! : (video?.name ?? title);

  int get activeUploadTotalBytes => uploadTotalBytes ?? video?.size ?? 0;

  void patchUploadProgress({
    double? progress,
    String? videoStatus,
    int? uploadedBytes,
    double? uploadSpeed,
    int? uploadEtaSeconds,
    bool? uploading,
    bool? failed,
    bool? done,
    String? multipartSessionId,
  }) {
    if (progress != null) this.progress = progress;
    if (videoStatus != null) this.videoStatus = videoStatus;
    if (uploadedBytes != null) this.uploadedBytes = uploadedBytes;
    if (uploadSpeed != null) this.uploadSpeed = uploadSpeed;
    if (uploadEtaSeconds != null) this.uploadEtaSeconds = uploadEtaSeconds;
    if (uploading != null) this.uploading = uploading;
    if (failed != null) this.failed = failed;
    if (done != null) this.done = done;
    if (multipartSessionId != null) this.multipartSessionId = multipartSessionId;
    notifyListeners();
  }

  void resetFile() {
    video = null;
    progress = 0;
    videoStatus = null;
    uploading = false;
    failed = false;
    done = false;
    multipartSessionId = null;
    uploadedBytes = 0;
    uploadSpeed = 0;
    uploadEtaSeconds = null;
    uploadLabel = null;
    uploadTotalBytes = null;
    uploadStartedAt = null;
    notifyListeners();
  }

  void clearAll() {
    resetFile();
    title = '';
    topic = '';
    description = '';
    thumbnailBytes = null;
    thumbnailName = null;
    workflowStatus = 'Draft';
    notifyListeners();
  }
}

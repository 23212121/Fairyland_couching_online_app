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
  String visibility = 'all';
  bool notifyStudents = true;
  DateTime? publishAt;
  String workflowStatus = 'Draft';
  List<int>? thumbnailBytes;
  String? thumbnailName;

  void resetFile() {
    video = null;
    progress = 0;
    videoStatus = null;
    uploading = false;
    failed = false;
    done = false;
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

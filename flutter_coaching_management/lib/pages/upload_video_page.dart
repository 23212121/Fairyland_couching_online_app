import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../picked_video_file.dart';
import '../session.dart';
import '../widgets.dart';
import '../widgets/coaching_menu_shell.dart';
import '../services/multipart_video_upload_service.dart';
import '../services/web_video_picker.dart';
import 'video_library/upload_video_session.dart';

const _videoTypes = ['mp4', 'mov', 'webm', 'mkv', 'avi', 'm4v'];
const _thumbTypes = ['jpg', 'jpeg', 'png', 'webp'];

abstract final class _UploadTheme {
  static const navy = Color(0xFF14213D);
  static const primary = Color(0xFF4F46E5);
  static const pageBg = Color(0xFFF8FAFC);
  static const success = Color(0xFF22C55E);
  static const error = Color(0xFFEF4444);
  static const slate = Color(0xFF64748B);
}

class UploadVideoPage extends ConsumerStatefulWidget {
  const UploadVideoPage({super.key});

  @override
  ConsumerState<UploadVideoPage> createState() => _UploadVideoPageState();
}

class _UploadVideoPageState extends ConsumerState<UploadVideoPage> {
  List<Map<String, dynamic>> catalogSubjects = [];
  List<Map<String, dynamic>> catalogCourses = [];
  List<Map<String, dynamic>> subjectChapters = [];
  bool loadingSubjects = false;
  bool loadingChapters = false;
  Map<String, dynamic>? storage;
  bool loading = true;
  String? error;
  bool _cancelRequested = false;
  MultipartVideoUploadService? _multipart;
  bool _uploadPaused = false;
  DateTime? _uploadStartedAt;

  final _topicCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  static const _titleMax = 500;
  static const _descMax = 500;

  @override
  void initState() {
    super.initState();
    _restoreFromSession();
    _topicCtrl.addListener(_syncSession);
    _descCtrl.addListener(_syncSession);
    load();
  }

  void _restoreFromSession() {
    final s = ref.read(uploadVideoSessionProvider);
    _topicCtrl.text = s.topic.isNotEmpty ? s.topic : s.title;
    _descCtrl.text = s.description;
  }

  void _syncSession() {
    final s = ref.read(uploadVideoSessionProvider);
    s.topic = _topicCtrl.text;
    s.title = _topicCtrl.text.trim();
    s.description = _descCtrl.text;
  }

  @override
  void dispose() {
    _topicCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> load() async {
    final role = ref.read(sessionProvider).role;
    if (!isAdmin(role) && role != 'TEACHER') {
      setState(() {
        loading = false;
        error = 'Only a teacher or administrator can upload videos';
      });
      return;
    }
    try {
      final api = ref.read(apiProvider);
      final session = ref.read(uploadVideoSessionProvider);
      List<Map<String, dynamic>> courseRows = [];
      try {
        courseRows = await api.courseManagementList();
      } catch (_) {}
      if (courseRows.isEmpty) {
        try {
          courseRows = await api.courses();
        } catch (_) {
          try {
            courseRows = await api.myCourses();
          } catch (_) {}
        }
      }
      final storageStatus = await api.storageStatus();
      if (!mounted) return;
      setState(() {
        catalogCourses = courseRows;
        storage = storageStatus;
        loading = false;
      });
      if (session.catalogCourseId != null &&
          courseRows.isNotEmpty &&
          !courseRows.any((c) => c['id']?.toString() == session.catalogCourseId)) {
        session.catalogCourseId = null;
        session.catalogSubjectId = null;
        session.catalogChapterId = null;
      }
      if (session.catalogCourseId == null && courseRows.length == 1) {
        session.catalogCourseId = courseRows.first['id']?.toString();
      }
      if (session.catalogCourseId != null) {
        await _loadCourseSubjects(session.catalogCourseId!);
      }
      await _applyUploadDeepLink(session);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        loading = false;
      });
    }
  }

  String _courseTitle(Map<String, dynamic> course) =>
      course['title']?.toString() ?? course['name']?.toString() ?? 'Course';

  String _subjectTitle(Map<String, dynamic> subject) =>
      subject['title']?.toString() ?? subject['subjectName']?.toString() ?? 'Subject';

  List<Map<String, dynamic>> _chaptersOf(Map<String, dynamic> subject) {
    final raw = subject['chapters'];
    if (raw is! List) return [];
    return raw.whereType<Map>().map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> _loadCourseSubjects(String courseId) async {
    setState(() => loadingSubjects = true);
    try {
      final rows = await ref.read(apiProvider).catalogCourseSubjects(courseId);
      if (!mounted) return;
      final session = ref.read(uploadVideoSessionProvider);
      final active = rows.where((row) => row['active'] != false).toList();
      setState(() {
        catalogSubjects = active;
        loadingSubjects = false;
      });
      if (session.catalogSubjectId != null &&
          !active.any((row) => row['id']?.toString() == session.catalogSubjectId)) {
        session.catalogSubjectId = null;
        session.catalogChapterId = null;
        subjectChapters = [];
      } else if (session.catalogSubjectId != null) {
        _showSubjectChapters(session.catalogSubjectId!);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          catalogSubjects = [];
          subjectChapters = [];
          loadingSubjects = false;
        });
      }
    }
  }

  void _showSubjectChapters(String subjectId) {
    Map<String, dynamic>? subject;
    for (final row in catalogSubjects) {
      if (row['id']?.toString() == subjectId) {
        subject = row;
        break;
      }
    }
    final chapters = subject == null ? <Map<String, dynamic>>[] : _chaptersOf(subject);
    final session = ref.read(uploadVideoSessionProvider);
    if (session.catalogChapterId != null &&
        !chapters.any((row) => row['id']?.toString() == session.catalogChapterId)) {
      session.catalogChapterId = null;
    }
    setState(() {
      subjectChapters = chapters;
      loadingChapters = false;
    });
  }

  Future<void> _onCourseChanged(UploadVideoSession session, String? courseId) async {
    session.catalogCourseId = courseId;
    session.catalogSubjectId = null;
    session.catalogChapterId = null;
    session.catalogSectionId = null;
    session.catalogClassId = null;
    catalogSubjects = [];
    subjectChapters = [];
    if (courseId != null) await _loadCourseSubjects(courseId);
    if (mounted) setState(() {});
  }

  Future<void> _applyUploadDeepLink(UploadVideoSession session) async {
    final q = GoRouterState.of(context).uri.queryParameters;
    final courseId = q['courseId'];
    final subjectId = q['subjectId'];
    final chapterId = q['chapterId'];
    if (courseId == null && subjectId == null && chapterId == null) return;
    if (courseId != null) {
      session.catalogCourseId = courseId;
      await _loadCourseSubjects(courseId);
    }
    if (subjectId != null) {
      session.catalogSubjectId = subjectId;
      _showSubjectChapters(subjectId);
    }
    if (chapterId != null) session.catalogChapterId = chapterId;
    if (mounted) setState(() {});
  }

  Future<void> _addSubjectChapter(UploadVideoSession session) async {
    final courseId = session.catalogCourseId;
    final subjectId = session.catalogSubjectId;
    if (courseId == null || courseId.isEmpty || subjectId == null || subjectId.isEmpty) {
      showMessage(context, 'Choose a course and subject first');
      return;
    }
    final ctrl = TextEditingController();
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add chapter'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Chapter name',
            hintText: 'e.g. Quadratic Equations',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (value) => Navigator.pop(ctx, value.trim()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Add')),
        ],
      ),
    );
    ctrl.dispose();
    if (title == null || title.isEmpty) return;
    try {
      final created = await ref.read(apiProvider).addCatalogChapter(courseId, title, subjectId: subjectId);
      await _loadCourseSubjects(courseId);
      if (!mounted) return;
      setState(() => session.catalogChapterId = created['id']?.toString());
      showMessage(context, 'Chapter added');
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> pickVideo() async {
    PickedVideoFile? video;
    if (kIsWeb) {
      video = await pickLargeVideoForUpload(allowedExtensions: _videoTypes);
    } else {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: _videoTypes,
        withData: false,
        withReadStream: true,
      );
      final file = picked?.files.single;
      if (file != null) video = PickedVideoFile.fromPlatform(file);
    }
    if (video == null) return;
    const maxBytes = 5 * 1024 * 1024 * 1024;
    if (video.size > maxBytes) {
      showMessage(context, 'Video must be 5 GB or smaller.');
      return;
    }
    if (!video.hasUploadSource) {
      showMessage(context, 'Could not read this file. Try again or use another format.');
      return;
    }
    final session = ref.read(uploadVideoSessionProvider);
    session.video = video;
    session.resetFile();
    session.video = video;
    session.videoStatus = 'File ready';
    if (_topicCtrl.text.trim().isEmpty) {
      _topicCtrl.text = video.name.replaceAll(RegExp(r'\.[^.]+$'), '');
    }
    setState(() {});
  }

  Future<void> pickThumbnail() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: _thumbTypes, withData: true);
    final file = picked?.files.single;
    if (file == null) return;
    ref.read(uploadVideoSessionProvider).thumbnailBytes = file.bytes;
    ref.read(uploadVideoSessionProvider).thumbnailName = file.name;
    setState(() {});
  }

  List<String> _validate({required bool publish}) {
    final errs = <String>[];
    final s = ref.read(uploadVideoSessionProvider);
    if (s.video == null) errs.add('Choose a video file.');
    if (s.video != null && s.video!.size > 5 * 1024 * 1024 * 1024) errs.add('Video must be 5 GB or smaller.');
    if (_topicCtrl.text.trim().isEmpty) errs.add('Topic is required.');
    if (_topicCtrl.text.trim().length > _titleMax) errs.add('Topic is too long.');
    if (_descCtrl.text.trim().length > _descMax) errs.add('Description is too long.');
    if (s.catalogCourseId == null) errs.add('Select a course.');
    if (s.catalogSubjectId == null) errs.add('Select a subject.');
    if (s.catalogChapterId == null) errs.add('Select a chapter name.');
    return errs;
  }

  Future<void> _upload({required bool draft}) async {
    final session = ref.read(uploadVideoSessionProvider);
    final errs = _validate(publish: !draft);
    if (errs.isNotEmpty) {
      showMessage(context, errs.first);
      return;
    }
    if (session.video == null || session.catalogCourseId == null || session.catalogChapterId == null) {
      showMessage(context, 'Select a course, subject, and chapter name.');
      return;
    }

    _uploadStartedAt = DateTime.now();
    session.uploadStartedAt = _uploadStartedAt;
    session.patchUploadProgress(
      uploading: true,
      failed: false,
      done: false,
      progress: 0,
      uploadedBytes: 0,
      uploadSpeed: 0,
      uploadEtaSeconds: 0,
      videoStatus: 'Uploading…',
    );
    setState(() {
      _cancelRequested = false;
      session.workflowStatus = draft ? 'Draft' : 'Processing';
    });

    final description = _descCtrl.text.trim();

    try {
      final api = ref.read(apiProvider);
      final title = _topicCtrl.text.trim();
      _multipart = MultipartVideoUploadService(api);
      _uploadPaused = false;
      final complete = await _multipart!.upload(
        video: session.video!,
        title: title,
        description: description.isEmpty ? null : description,
        catalogSubjectId: session.catalogSubjectId,
        catalogCourseId: session.catalogCourseId,
        catalogChapterId: session.catalogChapterId,
        catalogPublish: !draft,
        existingSessionId: session.multipartSessionId,
        onProgress: (p) {
          var status = '${uploadProgressLabel(p.fraction)} · ${formatBytes(p.uploadedBytes)} / ${formatBytes(p.totalBytes)}';
          if (p.etaSeconds != null && p.etaSeconds! > 0) {
            status = '$status · ~${p.etaSeconds! ~/ 60}m left';
          }
          session.patchUploadProgress(
            multipartSessionId: _multipart?.sessionId,
            progress: p.fraction,
            uploadedBytes: p.uploadedBytes,
            uploadSpeed: p.bytesPerSecond,
            uploadEtaSeconds: p.etaSeconds,
            videoStatus: p.status == 'Paused' ? 'Paused · $status' : status,
          );
          if (mounted) setState(() {});
        },
      );
      if (_cancelRequested) return;
      final lessonRaw = complete['catalogLesson'];
      final lesson = lessonRaw is Map ? Map<String, dynamic>.from(lessonRaw) : null;
      final lessonId = lesson?['id']?.toString();
      if (lessonId != null && session.thumbnailBytes != null && session.thumbnailName != null) {
        await api.uploadCatalogLessonThumbnail(
          lessonId,
          bytes: session.thumbnailBytes!,
          filename: session.thumbnailName!,
        );
      }
      if (!mounted) return;
      session.uploading = false;
      session.done = true;
      session.progress = 1;
      session.workflowStatus = draft ? 'Draft' : 'Published';
      session.videoStatus = draft ? 'Saved as draft' : 'Upload complete — processing for playback';
      setState(() {});
      if (!draft) {
        showMessage(context, 'Video uploaded to the selected course chapter.');
        context.push('/menu/videos');
      } else {
        showMessage(context, 'Draft saved to the selected chapter.');
      }
    } catch (err) {
      if (!mounted) return;
      session.uploading = false;
      session.failed = true;
      session.workflowStatus = 'Failed';
      session.videoStatus = errorText(err);
      setState(() {});
    }
  }

  void _applyTemplate(String key) {
    switch (key) {
      case 'lecture':
        _topicCtrl.text = 'Recorded lecture';
      case 'concept':
        _topicCtrl.text = 'Concept explanation';
      case 'problem':
        _topicCtrl.text = 'Problem solving';
      case 'revision':
        _topicCtrl.text = 'Revision class';
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(uploadVideoSessionProvider);
    if (loading) {
      return Scaffold(backgroundColor: _UploadTheme.pageBg, body: const Center(child: CircularProgressIndicator()));
    }
    final connected = storage?['connected'] == true;
    return Scaffold(
      backgroundColor: _UploadTheme.pageBg,
      body: SafeArea(
        child: Column(
          children: [
            _header(context, session),
            if (error != null) Padding(padding: const EdgeInsets.all(12), child: Text(error!, style: const TextStyle(color: _UploadTheme.error))),
            Expanded(
              child: LayoutBuilder(
                builder: (context, c) {
                  final wide = c.maxWidth >= 1000;
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: wide ? 7 : 1,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (!connected) _storageBanner(connected),
                              _dropZone(session),
                              if (session.video != null) _fileStatus(session),
                              const SizedBox(height: 20),
                              _detailsCard(session),
                              const SizedBox(height: 16),
                              _publishingCard(session),
                            ],
                          ),
                        ),
                      ),
                      if (wide)
                        SizedBox(
                          width: 320,
                          child: _sidebar(context),
                        ),
                    ],
                  );
                },
              ),
            ),
            _footer(session),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context, UploadVideoSession session) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 20, 12),
      color: Colors.white,
      child: Column(
        children: [
          Row(
            children: [
              IconButton(onPressed: () => openCoachingSideMenu(context), icon: const Icon(Icons.menu)),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Upload Video', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: _UploadTheme.navy)),
                    Text('Online Classes › Upload Video', style: TextStyle(color: _UploadTheme.slate, fontSize: 13)),
                  ],
                ),
              ),
              TextButton(onPressed: () => context.push('/menu/videos'), child: const Text('Video library')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _storageBanner(bool connected) {
    return Card(
      color: connected ? const Color(0xFFECFDF5) : const Color(0xFFFEF2F2),
      child: ListTile(
        leading: Icon(connected ? Icons.cloud_done_outlined : Icons.cloud_off_outlined, color: connected ? _UploadTheme.success : _UploadTheme.error),
        title: Text(connected ? 'AWS storage ready' : 'Storage unavailable'),
        subtitle: Text(storage?['message']?.toString() ?? ''),
      ),
    );
  }

  Widget _dropZone(UploadVideoSession session) {
    return InkWell(
      onTap: session.uploading ? null : pickVideo,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _UploadTheme.primary.withValues(alpha: 0.45), width: 2, strokeAlign: BorderSide.strokeAlignInside),
        ),
        child: Column(
          children: [
            Icon(Icons.cloud_upload_outlined, size: 48, color: _UploadTheme.primary.withValues(alpha: 0.85)),
            const SizedBox(height: 12),
            const Text('Drag & drop video here', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
            const SizedBox(height: 4),
            Text(
              kIsWeb
                  ? 'MP4, MOV, AVI, MKV · up to 5 GB · large files may take 15–40 min on web (keep this tab open)'
                  : 'MP4, MOV, AVI, MKV · up to 5 GB · fastest: direct upload to storage (6 parallel × 128 MB parts). Need ~70+ Mbps upload for ~2–3 min/GB.',
              style: const TextStyle(color: _UploadTheme.slate),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: session.uploading ? null : pickVideo,
              style: FilledButton.styleFrom(backgroundColor: _UploadTheme.primary, padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14)),
              icon: const Icon(Icons.video_file_outlined),
              label: const Text('Choose Video'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fileStatus(UploadVideoSession session) {
    final v = session.video!;
    final ext = v.name.split('.').last.toUpperCase();
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.movie_outlined, color: _UploadTheme.primary),
                const SizedBox(width: 10),
                Expanded(child: Text(v.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                if (session.done)
                  const Icon(Icons.check_circle, color: _UploadTheme.success)
                else if (session.failed)
                  const Icon(Icons.error_outline, color: _UploadTheme.error),
              ],
            ),
            const SizedBox(height: 6),
            Text('$ext · ${formatBytes(v.size)} · ${session.videoStatus ?? ''}', style: const TextStyle(color: _UploadTheme.slate, fontSize: 13)),
            if (session.uploading || session.progress > 0) ...[
              const SizedBox(height: 10),
              LinearProgressIndicator(value: session.progress == 0 ? null : session.progress, color: _UploadTheme.primary),
              const SizedBox(height: 4),
              Text(
                '${(session.progress * 100).round()}% · ${formatBytes(session.uploadedBytes > 0 ? session.uploadedBytes : (v.size * session.progress).round())} / ${formatBytes(v.size)}',
                style: const TextStyle(fontSize: 12),
              ),
              if (_uploadStartedAt != null)
                Text(
                  [
                    if (session.uploadSpeed > 0) '${formatBytes(session.uploadSpeed.round())}/s',
                    formatUploadElapsed(_uploadStartedAt!),
                    if (session.uploadEtaSeconds != null && session.uploadEtaSeconds! > 0) '~${formatUploadEta(session.uploadEtaSeconds!)} remaining',
                  ].join(' · '),
                  style: const TextStyle(fontSize: 12, color: _UploadTheme.slate),
                ),
            ],
            Wrap(
              spacing: 8,
              children: [
                if (session.failed)
                  TextButton(onPressed: () => _upload(draft: session.workflowStatus == 'Draft'), child: const Text('Retry')),
                if (session.uploading && _multipart != null && !_uploadPaused)
                  TextButton(
                    onPressed: () {
                      _multipart?.pause();
                      setState(() => _uploadPaused = true);
                    },
                    child: const Text('Pause'),
                  ),
                if (session.uploading && _multipart != null && _uploadPaused)
                  TextButton(
                    onPressed: () {
                      _multipart?.resumeUpload();
                      setState(() => _uploadPaused = false);
                    },
                    child: const Text('Resume'),
                  ),
                if (session.uploading)
                  TextButton(
                    onPressed: () async {
                      _cancelRequested = true;
                      _multipart?.cancel();
                      if (_multipart?.sessionId != null) {
                        try {
                          await ref.read(apiProvider).abortVideoUpload(_multipart!.sessionId!);
                        } catch (_) {}
                      }
                      session.uploading = false;
                      session.videoStatus = 'Cancelled';
                      setState(() {});
                    },
                    child: const Text('Cancel'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailsCard(UploadVideoSession session) {
    final courseValue = catalogCourses.any((c) => c['id']?.toString() == session.catalogCourseId) ? session.catalogCourseId : null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Video details', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: _UploadTheme.navy)),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: courseValue,
              decoration: InputDecoration(
                labelText: 'Course',
                border: const OutlineInputBorder(),
                helperText: catalogCourses.isEmpty ? 'No courses available' : 'Choose the course for this video',
              ),
              items: [
                for (final row in catalogCourses)
                  DropdownMenuItem(value: row['id']?.toString(), child: Text(_courseTitle(row))),
              ],
              onChanged: catalogCourses.isEmpty ? null : (v) => _onCourseChanged(session, v),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, c) {
                final stack = c.maxWidth < 640;
                final subjectValue = catalogSubjects.any((s) => s['id']?.toString() == session.catalogSubjectId)
                    ? session.catalogSubjectId
                    : null;
                final subjectField = DropdownButtonFormField<String?>(
                  value: subjectValue,
                  decoration: InputDecoration(
                    labelText: 'Subject',
                    border: const OutlineInputBorder(),
                    helperText: session.catalogCourseId == null
                        ? 'Choose a course first'
                        : loadingSubjects
                            ? 'Loading subjects…'
                            : catalogSubjects.isEmpty
                                ? 'No subjects in this course'
                                : 'Choose the subject for this video',
                  ),
                  items: [
                    for (final row in catalogSubjects)
                      DropdownMenuItem(
                        value: row['id']?.toString(),
                        child: Text(_subjectTitle(row)),
                      ),
                  ],
                  onChanged: catalogSubjects.isEmpty
                      ? null
                      : (v) {
                          session.catalogSubjectId = v;
                          session.catalogChapterId = null;
                          if (v == null) {
                            setState(() => subjectChapters = []);
                            return;
                          }
                          _showSubjectChapters(v);
                        },
                );
                final chapterField = DropdownButtonFormField<String?>(
                  value: subjectChapters.any((r) => r['id']?.toString() == session.catalogChapterId) ? session.catalogChapterId : null,
                  decoration: InputDecoration(
                    labelText: 'Chapter name',
                    border: const OutlineInputBorder(),
                    helperText: session.catalogSubjectId == null
                        ? 'Choose a subject first'
                        : subjectChapters.isEmpty
                            ? 'No chapters yet. Add a chapter name for this subject'
                            : 'Choose the chapter name for this video',
                  ),
                  items: [
                    for (final row in subjectChapters)
                      DropdownMenuItem(value: row['id']?.toString(), child: Text(row['title']?.toString() ?? 'Chapter')),
                  ],
                  onChanged: subjectChapters.isEmpty ? null : (v) => setState(() => session.catalogChapterId = v),
                );
                final addChapterBtn = session.catalogSubjectId == null
                    ? const SizedBox.shrink()
                    : Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () => _addSubjectChapter(session),
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('Add chapter'),
                        ),
                      );
                if (stack) {
                  return Column(children: [subjectField, const SizedBox(height: 12), chapterField, addChapterBtn]);
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [Expanded(child: subjectField), const SizedBox(width: 12), Expanded(child: chapterField)]),
                    addChapterBtn,
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            _labeledField('Topic', _topicCtrl, maxLength: _titleMax, hint: 'e.g. Quadratic Equations', required: true),
            const SizedBox(height: 12),
            _labeledField('Description', _descCtrl, maxLength: _descMax, maxLines: 4),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Thumbnail', style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(onPressed: pickThumbnail, icon: const Icon(Icons.image_outlined), label: const Text('Upload thumbnail')),
                    ],
                  ),
                ),
                if (session.thumbnailBytes != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(Uint8List.fromList(session.thumbnailBytes!), width: 96, height: 64, fit: BoxFit.cover),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _labeledField(String label, TextEditingController ctrl, {int? maxLength, int maxLines = 1, String? hint, bool required = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [Text(label, style: const TextStyle(fontWeight: FontWeight.w600)), if (required) const Text(' *', style: TextStyle(color: _UploadTheme.error))]),
        const SizedBox(height: 8),
        AppTextField(
          controller: ctrl,
          maxLines: maxLines,
          maxLength: maxLength,
          hintText: hint,
        ),
      ],
    );
  }

  Widget _publishingCard(UploadVideoSession session) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Publishing', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: _UploadTheme.navy)),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Publish date (optional)'),
              subtitle: Text(session.publishAt == null ? 'Publish immediately after upload' : formatWhen(session.publishAt!.toUtc().toIso8601String())),
              trailing: const Icon(Icons.calendar_today_outlined),
              onTap: () async {
                final date = await showDatePicker(context: context, firstDate: DateTime.now(), lastDate: DateTime(2100), initialDate: session.publishAt ?? DateTime.now());
                if (date == null || !mounted) return;
                final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(session.publishAt ?? DateTime.now()));
                if (time == null) return;
                setState(() {
                  session.publishAt = DateTime(date.year, date.month, date.day, time.hour, time.minute);
                });
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Notify students in this course'),
              subtitle: const Text('Inbox and email to students who purchased this course'),
              value: session.notifyStudents,
              onChanged: (v) => setState(() => session.notifyStudents = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Notify teachers'),
              subtitle: const Text('Course and subject teachers (inbox and email)'),
              value: session.notifyTeachers,
              onChanged: (v) => setState(() => session.notifyTeachers = v),
            ),
            const SizedBox(height: 8),
            Text('Status: ${session.workflowStatus}', style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Widget _sidebar(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Upload guidelines', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          _guide('Use MP4 (H.264) for best compatibility'),
          _guide('Keep file size under 2GB when possible'),
          _guide('Upload goes to S3; playback may show Processing briefly'),
          _guide('Do not upload copyrighted content'),
          const Divider(height: 28),
          const Text('Quick templates', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          _templateTile('Recorded lecture', 'lecture'),
          _templateTile('Concept explanation', 'concept'),
          _templateTile('Problem solving', 'problem'),
          _templateTile('Revision class', 'revision'),
          const Divider(height: 28),
          OutlinedButton(onPressed: () => context.push('/menu/upload-advanced'), child: const Text('Bulk upload')),
        ],
      ),
    );
  }

  Widget _guide(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.check_circle_outline, size: 16, color: _UploadTheme.success),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
          ],
        ),
      );

  Widget _templateTile(String label, String key) {
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _applyTemplate(key),
    );
  }

  Widget _footer(UploadVideoSession session) {
    return Material(
      elevation: 8,
      color: Colors.white,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + MediaQuery.paddingOf(context).bottom),
        child: Wrap(
          spacing: 10,
          alignment: WrapAlignment.end,
          children: [
            TextButton(onPressed: session.uploading ? null : () => context.pop(), child: const Text('Cancel')),
            OutlinedButton(onPressed: session.uploading ? null : () => _upload(draft: true), child: const Text('Save as Draft')),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: _UploadTheme.primary),
              onPressed: session.uploading ? null : () => _upload(draft: false),
              icon: session.uploading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.cloud_upload_outlined),
              label: Text(session.uploading ? 'Uploading…' : 'Upload Video'),
            ),
          ],
        ),
      ),
    );
  }
}

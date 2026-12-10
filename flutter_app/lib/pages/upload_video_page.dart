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
import 'catalog/catalog_format.dart';
import 'video_library/upload_video_session.dart';
import 'video_library/video_library_sync.dart';
import 'video_library/video_library_tree.dart';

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
  VideoLibraryTree? tree;
  List<Map<String, dynamic>> catalogClasses = [];
  List<Map<String, dynamic>> catalogSections = [];
  List<Map<String, dynamic>> catalogSubjects = [];
  List<Map<String, dynamic>> catalogCourses = [];
  List<Map<String, dynamic>> courseChapters = [];
  bool loadingBatches = false;
  bool loadingChapters = false;
  bool syncingFolders = false;
  Map<String, dynamic>? storage;
  bool loading = true;
  String? error;
  bool _cancelRequested = false;
  MultipartVideoUploadService? _multipart;
  bool _uploadPaused = false;
  DateTime? _uploadStartedAt;

  final _titleCtrl = TextEditingController();
  final _topicCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  static const _titleMax = 500;
  static const _descMax = 500;

  @override
  void initState() {
    super.initState();
    _restoreFromSession();
    _titleCtrl.addListener(_syncSession);
    _topicCtrl.addListener(_syncSession);
    _descCtrl.addListener(_syncSession);
    load();
  }

  void _restoreFromSession() {
    final s = ref.read(uploadVideoSessionProvider);
    _titleCtrl.text = s.title;
    _topicCtrl.text = s.topic;
    _descCtrl.text = s.description;
  }

  void _syncSession() {
    final s = ref.read(uploadVideoSessionProvider);
    s.title = _titleCtrl.text;
    s.topic = _topicCtrl.text;
    s.description = _descCtrl.text;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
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
      List<Map<String, dynamic>> catalogRows = [];
      try {
        catalogRows = await api.classCatalogClasses();
      } catch (_) {}
      List<Map<String, dynamic>> courseRows = [];
      try {
        courseRows = await api.courses();
      } catch (_) {
        try {
          courseRows = await api.myCourses();
        } catch (_) {}
      }
      final results = await Future.wait([
        VideoLibraryTree.load(api),
        Future.value(catalogRows),
        api.storageStatus(),
      ]);
      if (!mounted) return;
      catalogRows = List<Map<String, dynamic>>.from(results[1] as List);
      final years = catalogRows.map((c) => c['academicYear']?.toString()).whereType<String>().toSet().toList()..sort();
      final session = ref.read(uploadVideoSessionProvider);
      var loadedTree = results[0] as VideoLibraryTree;
      if (loadedTree.classMenus.isEmpty && catalogRows.isNotEmpty) {
        try {
          await VideoLibrarySync.syncFromCatalog(api);
          loadedTree = await VideoLibraryTree.load(api);
        } catch (_) {}
      }
      setState(() {
        tree = loadedTree;
        catalogClasses = catalogRows;
        catalogCourses = courseRows;
        storage = results[2] as Map<String, dynamic>;
        loading = false;
        session.academicYear ??= years.isNotEmpty ? years.last : null;
      });
      if (session.catalogClassId != null) {
        await _loadCatalogSections(session.catalogClassId!);
        await _loadCatalogSubjects(session.catalogClassId!);
      }
      if (session.catalogCourseId != null) {
        await _loadCatalogChapters(session.catalogCourseId!);
      }
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        loading = false;
      });
    }
  }

  List<String> get _years {
    final y = catalogClasses.map((c) => c['academicYear']?.toString()).whereType<String>().toSet().toList()..sort();
    return y;
  }

  String? get _targetMenuId {
    final s = ref.read(uploadVideoSessionProvider);
    return s.subjectMenuId;
  }

  Future<void> _loadCatalogSubjects(String classId) async {
    try {
      final rows = await ref.read(apiProvider).classCatalogSubjects(classId);
      if (!mounted) return;
      setState(() => catalogSubjects = rows);
    } catch (_) {
      if (mounted) setState(() => catalogSubjects = []);
    }
  }

  Future<void> _loadCatalogSections(String classId) async {
    setState(() => loadingBatches = true);
    try {
      final rows = await ref.read(apiProvider).classCatalogSections(classId);
      if (!mounted) return;
      setState(() {
        catalogSections = rows;
        loadingBatches = false;
      });
      await _loadCatalogSubjects(classId);
    } catch (_) {
      if (mounted) setState(() {
        catalogSections = [];
        loadingBatches = false;
      });
    }
  }

  Future<void> _loadCatalogChapters(String courseId) async {
    setState(() => loadingChapters = true);
    try {
      final detail = await ref.read(apiProvider).catalogCourse(courseId);
      if (!mounted) return;
      setState(() {
        courseChapters = catalogChapters(detail);
        loadingChapters = false;
      });
    } catch (_) {
      if (mounted) setState(() {
        courseChapters = [];
        loadingChapters = false;
      });
    }
  }

  Future<void> _syncVideoFolders() async {
    setState(() => syncingFolders = true);
    try {
      final n = await VideoLibrarySync.syncFromCatalog(ref.read(apiProvider));
      final loaded = await VideoLibraryTree.load(ref.read(apiProvider));
      if (!mounted) return;
      setState(() {
        tree = loaded;
        syncingFolders = false;
      });
      showMessage(context, n > 0 ? 'Created $n folder(s). Class, section, and subject lists are ready.' : 'Folders are up to date with your programs.');
    } catch (err) {
      if (mounted) {
        setState(() => syncingFolders = false);
        showMessage(context, errorText(err));
      }
    }
  }

  void _applyCatalogToMenuSelection(UploadVideoSession session) {
    if (tree == null) return;
    if (session.catalogClassId == null) return;
    Map<String, dynamic>? program;
    for (final c in catalogClasses) {
      if (c['id']?.toString() == session.catalogClassId) {
        program = c;
        break;
      }
    }
    if (program == null) return;
    final programName = program['name']?.toString();
    for (final c in tree!.classMenus) {
      if (c['name']?.toString() == programName) {
        session.classMenuId = c['id']?.toString();
        break;
      }
    }
    if (session.catalogSectionId != null) {
      final batchName = _batchLabel(session.catalogSectionId);
      if (batchName != null) {
        for (final s in tree!.sectionsFor(session.classMenuId)) {
          if (s['name']?.toString().toLowerCase() == batchName.toLowerCase()) {
            session.sectionMenuId = s['id']?.toString();
            break;
          }
        }
      }
    }
  }

  void _onCatalogSubjectSelected(UploadVideoSession session, String? subjectId) {
    if (subjectId == null) return;
    session.catalogSubjectId = subjectId;
    String name = '';
    for (final s in catalogSubjects) {
      if (s['id']?.toString() == subjectId) {
        name = s['subjectName']?.toString() ?? '';
        break;
      }
    }
    _applyCatalogToMenuSelection(session);
    if (name.isNotEmpty) _pickSubjectMenuByName(session, name);
  }

  void _pickSubjectMenuByName(UploadVideoSession session, String subjectName) {
    if (tree == null || subjectName.isEmpty) return;
    if (session.sectionMenuId == null) return;
    for (final sub in tree!.subjectsFor(session.sectionMenuId)) {
      if (sub['name']?.toString().toLowerCase() == subjectName.toLowerCase()) {
        session.subjectMenuId = sub['id']?.toString();
        return;
      }
    }
  }

  String? _batchLabel(String? sectionId) {
    if (sectionId == null) return null;
    for (final s in catalogSections) {
      if (s['id']?.toString() == sectionId) {
        final d = s['displayName']?.toString();
        if (d != null && d.isNotEmpty) return d;
        return s['name']?.toString();
      }
    }
    return null;
  }

  Future<void> pickVideo() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: _videoTypes,
      withData: false,
      withReadStream: true,
    );
    final file = picked?.files.single;
    if (file == null) return;
    const maxBytes = 5 * 1024 * 1024 * 1024;
    if (file.size > maxBytes) {
      showMessage(context, 'Video must be 5 GB or smaller.');
      return;
    }
    final video = PickedVideoFile.fromPlatform(file);
    if (!video.hasUploadSource) {
      showMessage(context, 'Could not read this file. Try again or use another format.');
      return;
    }
    final session = ref.read(uploadVideoSessionProvider);
    session.video = video;
    session.resetFile();
    session.video = video;
    session.videoStatus = 'File ready';
    if (_titleCtrl.text.trim().isEmpty) {
      _titleCtrl.text = video.name.replaceAll(RegExp(r'\.[^.]+$'), '');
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
    if (_titleCtrl.text.trim().isEmpty) errs.add('Video title is required.');
    if (_titleCtrl.text.trim().length > _titleMax) errs.add('Title is too long.');
    if (_descCtrl.text.trim().length > _descMax) errs.add('Description is too long.');
    if (publish && s.catalogClassId == null) errs.add('Select a program.');
    if (publish && s.catalogSectionId == null) errs.add('Select the batch this video is published to.');
    if (publish && s.catalogSubjectId == null && catalogSubjects.isNotEmpty) errs.add('Select a subject.');
    if (s.subjectMenuId == null) errs.add('Select subject folder (sync from programs if lists are empty).');
    if (publish && s.visibility == 'section' && s.sectionMenuId == null) errs.add('Choose a menu section for limited visibility.');
    return errs;
  }

  Future<void> _upload({required bool draft}) async {
    final session = ref.read(uploadVideoSessionProvider);
    final errs = _validate(publish: !draft);
    if (errs.isNotEmpty) {
      showMessage(context, errs.first);
      return;
    }
    if (tree != null && session.catalogClassId != null) {
      _applyCatalogToMenuSelection(session);
    }
    final menuId = _targetMenuId;
    if (menuId == null || session.video == null) {
      if (session.subjectMenuId == null) {
        showMessage(
          context,
          tree?.classMenus.isEmpty ?? true
              ? 'Sync video folders from programs, then select class, section, and subject.'
              : 'Select subject folder (or program, batch, and subject folder).',
        );
      }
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

    final sectionName = _batchLabel(session.catalogSectionId) ?? _labelForMenu(session.sectionMenuId);
    final batchScoped = session.catalogSectionId != null;
    final visibility = batchScoped
        ? 'section_only'
        : (session.visibility == 'section' ? 'section_only' : 'all_students');
    final meta = tree!.buildDescription(
      topic: _topicCtrl.text.trim(),
      visibility: visibility,
      sectionLabel: sectionName,
      status: draft ? 'draft' : 'published',
      publishAtIso: session.publishAt?.toUtc().toIso8601String(),
      academicYear: session.academicYear,
      notifyStudents: !draft && session.notifyStudents,
      notifyTeachers: !draft && session.notifyTeachers,
      catalogSectionId: session.catalogSectionId,
      catalogSubjectId: session.catalogSubjectId,
    );
    final description = [_descCtrl.text.trim(), meta].where((s) => s.isNotEmpty).join('\n\n');

    try {
      final api = ref.read(apiProvider);
      final title = _titleCtrl.text.trim();
      final large = useMultipartVideoUpload(session.video!.size);
      if (large) {
        _multipart = MultipartVideoUploadService(api);
        _uploadPaused = false;
        await _multipart!.upload(
          video: session.video!,
          menuId: menuId,
          title: title,
          description: description,
          catalogCourseId: session.catalogCourseId,
          catalogChapterId: session.catalogChapterId,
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
        session.uploading = false;
        session.done = true;
        session.progress = 1;
        session.workflowStatus = draft ? 'Draft' : 'Published';
        session.videoStatus = draft ? 'Saved as draft' : 'Upload complete — processing for playback';
        setState(() {});
        if (!draft) {
          showMessage(
            context,
            session.notifyStudents
                ? 'Video published. Enrolled students and teachers for this batch get inbox and email alerts.'
                : 'Video uploaded successfully.',
          );
          context.push('/menu/videos');
        } else {
          showMessage(context, 'Draft saved to the selected subject folder.');
        }
        return;
      }
      if (session.thumbnailBytes != null) {
        await api.uploadMenuFile(
          menuId,
          title,
          '',
          picked: session.video,
          description: description,
          imageBytes: session.thumbnailBytes,
          imageName: session.thumbnailName,
          onProgress: _onProgress,
        );
      } else {
        await api.uploadMenuVideo(menuId, title, session.video!, description: description, onProgress: _onProgress);
      }
      if (!mounted || _cancelRequested) return;
      session.uploading = false;
      session.done = true;
      session.progress = 1;
      session.workflowStatus = draft ? 'Draft' : 'Published';
      session.videoStatus = draft ? 'Saved as draft' : 'Upload complete — processing for playback';
      setState(() {});
      if (!draft) {
        showMessage(
          context,
          session.notifyStudents
              ? 'Video published. Enrolled students and teachers for this batch get inbox and email alerts.'
              : 'Video uploaded successfully.',
        );
        context.push('/menu/videos');
      } else {
        showMessage(context, 'Draft saved to the selected subject folder.');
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

  void _onProgress(int sent, int total) {
    if (!mounted || total <= 0) return;
    final session = ref.read(uploadVideoSessionProvider);
    final started = _uploadStartedAt ?? DateTime.now();
    _uploadStartedAt ??= started;
    final elapsedSec = DateTime.now().difference(started).inMilliseconds / 1000.0;
    final fraction = sent / total;
    final speed = elapsedSec > 0.3 ? sent / elapsedSec : 0.0;
    final remaining = total - sent;
    final eta = speed > 0 && remaining > 0 ? (remaining / speed).round() : null;
    session.patchUploadProgress(
      progress: fraction,
      uploadedBytes: sent,
      uploadSpeed: speed,
      uploadEtaSeconds: eta,
      videoStatus:
          '${uploadProgressLabel(fraction)} · ${formatBytes(sent)} / ${formatBytes(total)} · ${formatUploadElapsed(started)}${eta != null && eta > 0 ? ' · ~${formatUploadEta(eta)} left' : ''}',
    );
    setState(() {});
  }

  String? _labelForMenu(String? menuId) {
    if (menuId == null || tree == null) return null;
    for (final c in tree!.classMenus) {
      if (c['id']?.toString() == menuId) return c['name']?.toString();
      for (final s in tree!.sectionsFor(c['id']?.toString())) {
        if (s['id']?.toString() == menuId) return s['name']?.toString();
        for (final sub in tree!.subjectsFor(s['id']?.toString())) {
          if (sub['id']?.toString() == menuId) return sub['name']?.toString();
        }
      }
    }
    return null;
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
              if (_years.isNotEmpty)
                SizedBox(
                  width: 140,
                  child: DropdownButtonFormField<String>(
                    value: session.academicYear,
                    decoration: const InputDecoration(labelText: 'Academic year', isDense: true),
                    items: [for (final y in _years) DropdownMenuItem(value: y, child: Text(y))],
                    onChanged: (v) => setState(() => session.academicYear = v),
                  ),
                ),
              const SizedBox(width: 8),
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
            const Text('MP4, MOV, AVI, MKV · up to 5 GB (direct S3 multipart upload)', style: TextStyle(color: _UploadTheme.slate)),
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
    final t = tree;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Publish to batch', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: _UploadTheme.navy)),
            const SizedBox(height: 8),
            Text(
              'Choose program, batch, and subject. Students enrolled in that batch receive inbox and email when the upload finishes.',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
            ),
            if ((t?.classMenus ?? []).isEmpty) ...[
              const SizedBox(height: 12),
              Card(
                color: const Color(0xFFFFF7ED),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('No class / section / subject folders yet', style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      const Text(
                        'Create a program under School or Coaching → Batches, add subjects, then sync folders here.',
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: syncingFolders ? null : _syncVideoFolders,
                            icon: syncingFolders
                                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.sync),
                            label: const Text('Sync from programs'),
                          ),
                          OutlinedButton(
                            onPressed: () => context.push('/menu/video-library-setup'),
                            child: const Text('Manage folders'),
                          ),
                          OutlinedButton(
                            onPressed: () => context.go('/coaching/batches'),
                            child: const Text('Create batch'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, c) {
                final stack = c.maxWidth < 640;
                final programField = DropdownButtonFormField<String>(
                  value: session.catalogClassId,
                  decoration: const InputDecoration(
                    labelText: 'Program',
                    border: OutlineInputBorder(),
                    helperText: 'Required — e.g. NEET 2026',
                  ),
                  items: [
                    for (final row in catalogClasses)
                      DropdownMenuItem(
                        value: row['id']?.toString(),
                        child: Text('${row['name']} (${row['academicYear'] ?? ''})'),
                      ),
                  ],
                  onChanged: (v) {
                    setState(() {
                      session.catalogClassId = v;
                      session.catalogSectionId = null;
                      session.catalogSubjectId = null;
                      catalogSections = [];
                      catalogSubjects = [];
                      _applyCatalogToMenuSelection(session);
                    });
                    if (v != null) _loadCatalogSections(v);
                  },
                );
                final batchField = DropdownButtonFormField<String>(
                  value: session.catalogSectionId,
                  decoration: InputDecoration(
                    labelText: 'Batch',
                    border: const OutlineInputBorder(),
                    helperText: loadingBatches ? 'Loading batches…' : 'Required — who receives this video',
                  ),
                  items: [
                    for (final row in catalogSections)
                      DropdownMenuItem(
                        value: row['id']?.toString(),
                        child: Text(row['displayName']?.toString() ?? row['name']?.toString() ?? 'Batch'),
                      ),
                  ],
                  onChanged: catalogSections.isEmpty
                      ? null
                      : (v) => setState(() {
                            session.catalogSectionId = v;
                            _applyCatalogToMenuSelection(session);
                          }),
                );
                if (stack) {
                  return Column(children: [programField, const SizedBox(height: 12), batchField]);
                }
                return Row(children: [Expanded(child: programField), const SizedBox(width: 12), Expanded(child: batchField)]);
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: session.catalogSubjectId,
              decoration: InputDecoration(
                labelText: 'Subject',
                border: const OutlineInputBorder(),
                helperText: catalogSubjects.isEmpty
                    ? 'Add subjects under Classes → Subjects for this program'
                    : 'Required — maps to the subject folder below',
              ),
              items: [
                for (final sub in catalogSubjects)
                  DropdownMenuItem(
                    value: sub['id']?.toString(),
                    child: Text(sub['subjectName']?.toString() ?? 'Subject'),
                  ),
              ],
              onChanged: catalogSubjects.isEmpty
                  ? null
                  : (v) => setState(() => _onCatalogSubjectSelected(session, v)),
            ),
            const SizedBox(height: 20),
            const Text('Video library folder', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: _UploadTheme.navy)),
            const SizedBox(height: 8),
            Text(
              'Where the file is stored in the library (auto-filled when you pick program, batch, and subject).',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 12),
            _labeledField('Video title', _titleCtrl, maxLength: _titleMax, required: true),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, c) {
                final stack = c.maxWidth < 640;
                final classField = DropdownButtonFormField<String>(
                  value: session.classMenuId,
                  decoration: const InputDecoration(labelText: 'Class folder', border: OutlineInputBorder()),
                  items: [
                    for (final c in t?.classMenus ?? []) DropdownMenuItem(value: c['id']?.toString(), child: Text(c['name']?.toString() ?? '')),
                  ],
                  onChanged: (v) => setState(() {
                    session.classMenuId = v;
                    session.sectionMenuId = null;
                    session.subjectMenuId = null;
                  }),
                );
                final sectionField = DropdownButtonFormField<String>(
                  value: session.sectionMenuId,
                  decoration: const InputDecoration(labelText: 'Batch / section folder', border: OutlineInputBorder()),
                  items: [
                    for (final s in t?.sectionsFor(session.classMenuId) ?? []) DropdownMenuItem(value: s['id']?.toString(), child: Text(s['name']?.toString() ?? '')),
                  ],
                  onChanged: (v) => setState(() {
                    session.sectionMenuId = v;
                    session.subjectMenuId = null;
                  }),
                );
                if (stack) {
                  return Column(children: [classField, const SizedBox(height: 12), sectionField]);
                }
                return Row(children: [Expanded(child: classField), const SizedBox(width: 12), Expanded(child: sectionField)]);
              },
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, c) {
                final stack = c.maxWidth < 640;
                final courseField = DropdownButtonFormField<String>(
                  value: session.catalogCourseId,
                  decoration: const InputDecoration(
                    labelText: 'Catalog course',
                    border: OutlineInputBorder(),
                    helperText: 'Optional — for catalog lessons',
                  ),
                  items: [
                    for (final row in catalogCourses)
                      DropdownMenuItem(value: row['id']?.toString(), child: Text(row['title']?.toString() ?? 'Course')),
                  ],
                  onChanged: (v) {
                    setState(() {
                      session.catalogCourseId = v;
                      session.catalogChapterId = null;
                      courseChapters = [];
                    });
                    if (v != null) _loadCatalogChapters(v);
                  },
                );
                final chapterField = DropdownButtonFormField<String>(
                  value: session.catalogChapterId,
                  decoration: InputDecoration(
                    labelText: 'Chapter',
                    border: const OutlineInputBorder(),
                    helperText: loadingChapters ? 'Loading chapters…' : 'Select after choosing a catalog course',
                  ),
                  items: [
                    for (final row in courseChapters)
                      DropdownMenuItem(value: row['id']?.toString(), child: Text(row['title']?.toString() ?? 'Chapter')),
                  ],
                  onChanged: courseChapters.isEmpty ? null : (v) => setState(() => session.catalogChapterId = v),
                );
                if (stack) {
                  return Column(children: [courseField, const SizedBox(height: 12), chapterField]);
                }
                return Row(children: [Expanded(child: courseField), const SizedBox(width: 12), Expanded(child: chapterField)]);
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: session.subjectMenuId,
              decoration: const InputDecoration(labelText: 'Subject folder', border: OutlineInputBorder(), helperText: 'Required for upload path'),
              items: [
                for (final s in t?.subjectsFor(session.sectionMenuId) ?? []) DropdownMenuItem(value: s['id']?.toString(), child: Text(s['name']?.toString() ?? '')),
              ],
              onChanged: (v) => setState(() => session.subjectMenuId = v),
            ),
            if ((t?.classMenus ?? []).isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextButton(onPressed: () => context.push('/menu/video-library-setup'), child: const Text('Set up class & subject folders')),
              ),
            const SizedBox(height: 12),
            _labeledField('Topic', _topicCtrl, hint: 'e.g. Quadratic Equations'),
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
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'all', label: Text('All students'), icon: Icon(Icons.groups_outlined)),
                ButtonSegment(value: 'section', label: Text('Section only'), icon: Icon(Icons.class_outlined)),
              ],
              selected: {session.visibility},
              onSelectionChanged: (s) => setState(() => session.visibility = s.first),
            ),
            const SizedBox(height: 12),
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
              title: const Text('Notify students in this batch'),
              subtitle: const Text('Inbox and email to everyone enrolled in the selected batch'),
              value: session.notifyStudents,
              onChanged: (v) => setState(() => session.notifyStudents = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Notify teachers'),
              subtitle: const Text('Batch class teacher and subject teachers (inbox and email)'),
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
          TextButton(onPressed: () => context.push('/menu/video-library-setup'), child: const Text('Manage video folders')),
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

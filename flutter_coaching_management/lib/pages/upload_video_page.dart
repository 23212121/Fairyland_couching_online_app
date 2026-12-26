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
  List<Map<String, dynamic>> subjectChapters = [];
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
      List<Map<String, dynamic>> catalogRows = [];
      try {
        catalogRows = await api.classCatalogClasses(
          academicYear: session.academicYear,
        );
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
      var loadedTree = results[0] as VideoLibraryTree;
      if (catalogRows.isNotEmpty && _videoFoldersMissingForCatalog(loadedTree, catalogRows)) {
        try {
          await VideoLibrarySync.syncFromCatalog(api, academicYear: session.academicYear);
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
      final programs = _programsVisible;
      if (session.catalogClassId == null && programs.length == 1) {
        session.catalogClassId = programs.first['id']?.toString();
      } else if (session.catalogClassId != null &&
          programs.isNotEmpty &&
          !programs.any((c) => c['id']?.toString() == session.catalogClassId)) {
        session.catalogClassId = null;
        session.catalogSectionId = null;
      }
      if (session.catalogClassId != null) {
        await _loadCatalogSections(session.catalogClassId!);
      } else if (tree != null) {
        _syncMenuFoldersFromCatalog(session);
      }
      if (session.catalogCourseId != null) {
        await _loadCatalogChapters(session.catalogCourseId!);
      }
      if (session.catalogSubjectId != null) {
        await _loadSubjectChapters(session.catalogSubjectId!);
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

  List<String> get _years {
    final y = catalogClasses.map((c) => c['academicYear']?.toString()).whereType<String>().toSet().toList()..sort();
    return y;
  }

  bool _videoFoldersMissingForCatalog(VideoLibraryTree tree, List<Map<String, dynamic>> programs) {
    if (programs.isEmpty) return false;
    for (final p in programs) {
      final cid = p['id']?.toString();
      final name = p['name']?.toString().toLowerCase() ?? '';
      if (cid == null || cid.isEmpty) continue;
      final found = tree.classMenus.any((m) {
        final route = _menuRoute(m) ?? '';
        if (route.contains(cid)) return true;
        return m['name']?.toString().toLowerCase() == name;
      });
      if (!found) return true;
    }
    return false;
  }

  List<Map<String, dynamic>> get _programsVisible {
    final session = ref.read(uploadVideoSessionProvider);
    final year = session.academicYear;
    if (year == null || year.isEmpty) return catalogClasses;
    return catalogClasses.where((c) => c['academicYear']?.toString() == year).toList();
  }

  String? get _targetMenuId {
    final s = ref.read(uploadVideoSessionProvider);
    return s.subjectSubfolderMenuId ?? s.subjectMenuId ?? s.sectionMenuId ?? s.classMenuId;
  }

  String? _menuRoute(Map<String, dynamic> menu) =>
      menu['routePath']?.toString() ?? menu['route_path']?.toString();

  bool _routeContains(Map<String, dynamic> menu, String id) {
    final route = _menuRoute(menu);
    return route != null && route.contains(id);
  }

  String? _uuidFromRoute(String? route, String param) {
    if (route == null || route.isEmpty) return null;
    final match = RegExp('$param=([0-9a-fA-F-]{36})').firstMatch(route);
    return match?.group(1);
  }

  void _applyCatalogIdsFromMenus(UploadVideoSession session) {
    if (tree == null) return;
    session.catalogClassId = null;
    session.catalogSectionId = null;
    if (session.classMenuId != null) {
      for (final c in tree!.classMenus) {
        if (c['id']?.toString() == session.classMenuId) {
          session.catalogClassId = _uuidFromRoute(_menuRoute(c), 'classId');
          break;
        }
      }
    }
    if (session.sectionMenuId != null) {
      for (final s in tree!.sectionsFor(session.classMenuId)) {
        if (s['id']?.toString() == session.sectionMenuId) {
          session.catalogSectionId = _uuidFromRoute(_menuRoute(s), 'sectionId');
          break;
        }
      }
    }
  }

  String? _classMenuIdForSection(String? sectionMenuId) {
    if (sectionMenuId == null || tree == null) return null;
    for (final c in tree!.classMenus) {
      final classMenuId = c['id']?.toString();
      if (classMenuId == null) continue;
      if (tree!.sectionsFor(classMenuId).any((s) => s['id']?.toString() == sectionMenuId)) {
        return classMenuId;
      }
    }
    return null;
  }

  /// Batches across all video library classes (no separate class picker).
  List<({String sectionId, String label})> _batchDropdownOptions(VideoLibraryTree? t) {
    if (t == null) return [];
    final out = <({String sectionId, String label})>[];
    for (final c in t.classMenus) {
      final classMenuId = c['id']?.toString();
      final classLabel = c['name']?.toString() ?? 'Class';
      if (classMenuId == null) continue;
      for (final s in t.sectionsFor(classMenuId)) {
        final sid = s['id']?.toString();
        if (sid == null) continue;
        final secName = s['name']?.toString() ?? 'Batch';
        out.add((sectionId: sid, label: '$classLabel — $secName'));
      }
    }
    return out;
  }

  Future<void> _onBatchFolderChanged(UploadVideoSession session, String? sectionMenuId) async {
    session.sectionMenuId = sectionMenuId;
    session.classMenuId = _classMenuIdForSection(sectionMenuId);
    session.subjectMenuId = null;
    session.subjectSubfolderMenuId = null;
    session.catalogSubjectId = null;
    session.catalogChapterId = null;
    subjectChapters = [];
    _applyCatalogIdsFromMenus(session);
    await _refreshSubjectsForBatch(session);
    final subs = tree?.subjectsFor(sectionMenuId) ?? [];
    if (subs.length == 1) {
      session.subjectMenuId = subs.first['id']?.toString();
      _applySubjectSubfolderDefault(session);
    }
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

  /// Prefers subjects assigned to the selected batch; falls back to program-wide subjects.
  Future<void> _refreshSubjectsForBatch(UploadVideoSession session) async {
    final sectionId = session.catalogSectionId;
    if (sectionId == null) {
      if (mounted) setState(() => catalogSubjects = []);
      return;
    }
    Map<String, dynamic>? batch;
    for (final b in catalogSections) {
      if (b['id']?.toString() == sectionId) {
        batch = b;
        break;
      }
    }
    final batchSubjects = batch?['subjects'];
    if (batchSubjects is List && batchSubjects.isNotEmpty) {
      final mapped = <Map<String, dynamic>>[];
      for (final entry in batchSubjects) {
        if (entry is! Map) continue;
        final m = Map<String, dynamic>.from(entry);
        final id = m['subjectId']?.toString() ?? m['id']?.toString();
        if (id == null) continue;
        mapped.add({
          'id': id,
          'subjectName': m['subjectName']?.toString() ?? 'Subject',
        });
      }
      if (mounted) {
        setState(() => catalogSubjects = mapped);
        if (session.catalogSubjectId != null &&
            !mapped.any((s) => s['id']?.toString() == session.catalogSubjectId)) {
          session.catalogSubjectId = null;
          session.subjectMenuId = null;
        }
      }
      return;
    }
    final classId = session.catalogClassId ?? batch?['classId']?.toString();
    if (classId != null) {
      await _loadCatalogSubjects(classId);
      if (session.catalogSubjectId != null &&
          !catalogSubjects.any((s) => s['id']?.toString() == session.catalogSubjectId)) {
        session.catalogSubjectId = null;
        session.subjectMenuId = null;
      }
    } else if (mounted) {
      setState(() => catalogSubjects = []);
    }
  }

  Future<void> _loadCatalogSections(String classId) async {
    setState(() => loadingBatches = true);
    try {
      final api = ref.read(apiProvider);
      List<Map<String, dynamic>> rows = [];
      try {
        final allBatches = await api.myClassCatalogBatches();
        rows = allBatches.where((b) => b['classId']?.toString() == classId).toList();
      } catch (_) {}
      if (rows.isEmpty) {
        rows = await api.classCatalogSections(classId);
      }
      if (!mounted) return;
      final session = ref.read(uploadVideoSessionProvider);
      if (session.catalogSectionId != null && !rows.any((b) => b['id']?.toString() == session.catalogSectionId)) {
        session.catalogSectionId = null;
      }
      setState(() {
        catalogSections = rows;
        loadingBatches = false;
      });
      await _refreshSubjectsForBatch(session);
      _syncMenuFoldersFromCatalog(session);
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() {
        catalogSections = [];
        loadingBatches = false;
      });
    }
  }

  Future<void> _onAcademicYearChanged(String? year) async {
    final session = ref.read(uploadVideoSessionProvider);
    setState(() {
      session.academicYear = year;
      session.catalogClassId = null;
      session.catalogSectionId = null;
      session.catalogSubjectId = null;
      catalogSections = [];
      catalogSubjects = [];
      loading = true;
    });
    try {
      final rows = await ref.read(apiProvider).classCatalogClasses(academicYear: year);
      if (!mounted) return;
      setState(() {
        catalogClasses = rows;
        loading = false;
      });
      if (rows.length == 1) {
        final onlyId = rows.first['id']?.toString();
        session.catalogClassId = onlyId;
        if (onlyId != null) await _loadCatalogSections(onlyId);
      }
    } catch (err) {
      if (mounted) setState(() => loading = false);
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

  Future<void> _applyUploadDeepLink(UploadVideoSession session) async {
    final q = GoRouterState.of(context).uri.queryParameters;
    final classId = q['classId'];
    final sectionId = q['sectionId'];
    final subjectId = q['subjectId'];
    final chapterId = q['chapterId'];
    if (classId == null && sectionId == null && subjectId == null) return;
    if (classId != null) {
      session.catalogClassId = classId;
      await _loadCatalogSections(classId);
    }
    if (sectionId != null) {
      session.catalogSectionId = sectionId;
      await _refreshSubjectsForBatch(session);
      _applyCatalogToMenuSelection(session);
      if (session.sectionMenuId == null && tree != null) {
        for (final s in catalogSections) {
          if (s['id']?.toString() != sectionId) continue;
          final needles = _sectionMenuNameCandidates(s).map((n) => n.toLowerCase()).toSet();
          final classMenuId = session.classMenuId;
          if (classMenuId == null) break;
          for (final sec in tree!.sectionsFor(classMenuId)) {
            final menuName = sec['name']?.toString().toLowerCase() ?? '';
            if (needles.contains(menuName) || _routeContains(sec, sectionId)) {
              session.sectionMenuId = sec['id']?.toString();
              break;
            }
          }
          break;
        }
      }
    }
    if (subjectId != null) {
      _onCatalogSubjectSelected(session, subjectId);
      await _loadSubjectChapters(subjectId);
      session.catalogChapterId = chapterId;
    }
    if (mounted) setState(() {});
  }

  Future<void> _loadSubjectChapters(String subjectId, {bool refresh = false}) async {
    setState(() => loadingChapters = true);
    try {
      if (!refresh) {
        for (final s in catalogSubjects) {
          if (s['id']?.toString() != subjectId) continue;
          final embedded = s['chapters'];
          if (embedded is List && embedded.isNotEmpty) {
            if (!mounted) return;
            setState(() {
              subjectChapters = embedded.whereType<Map<String, dynamic>>().toList();
              loadingChapters = false;
            });
            return;
          }
          break;
        }
      }
      final rows = await ref.read(apiProvider).classCatalogSubjectChapters(subjectId);
      if (!mounted) return;
      setState(() {
        subjectChapters = rows;
        loadingChapters = false;
      });
    } catch (_) {
      if (mounted) setState(() {
        subjectChapters = [];
        loadingChapters = false;
      });
    }
  }

  Future<void> _addSubjectChapter(UploadVideoSession session) async {
    final subjectId = session.catalogSubjectId;
    if (subjectId == null || subjectId.isEmpty) {
      showMessage(context, 'Choose a subject first');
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
      final created = await ref.read(apiProvider).addClassCatalogSubjectChapter(subjectId, title);
      await _loadSubjectChapters(subjectId, refresh: true);
      if (!mounted) return;
      setState(() => session.catalogChapterId = created['id']?.toString());
      showMessage(context, 'Chapter added');
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> _syncVideoFolders() async {
    setState(() => syncingFolders = true);
    try {
      final session = ref.read(uploadVideoSessionProvider);
      final n = await VideoLibrarySync.syncFromCatalog(
        ref.read(apiProvider),
        academicYear: session.academicYear,
      );
      final loaded = await VideoLibraryTree.load(ref.read(apiProvider));
      if (!mounted) return;
      _syncMenuFoldersFromCatalog(session);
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

  List<String> _sectionMenuNameCandidates(Map<String, dynamic> batch) {
    final names = <String>[];
    final display = batch['displayName']?.toString();
    final name = batch['name']?.toString();
    if (display != null && display.trim().isNotEmpty) names.add(display.trim());
    if (name != null && name.trim().isNotEmpty) {
      names.add(name.trim());
      names.add('Section $name'.trim());
    }
    return names;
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
    final classId = session.catalogClassId!;
    for (final c in tree!.classMenus) {
      if (_routeContains(c, classId)) {
        session.classMenuId = c['id']?.toString();
        break;
      }
    }
    if (session.classMenuId == null) {
      final programName = program['name']?.toString();
      for (final c in tree!.classMenus) {
        if (c['name']?.toString() == programName) {
          session.classMenuId = c['id']?.toString();
          break;
        }
      }
    }
    if (session.catalogSectionId != null && session.classMenuId != null) {
      final sectionId = session.catalogSectionId!;
      for (final s in tree!.sectionsFor(session.classMenuId)) {
        if (_routeContains(s, sectionId)) {
          session.sectionMenuId = s['id']?.toString();
          break;
        }
      }
      if (session.sectionMenuId == null) {
        Map<String, dynamic>? batchRow;
        for (final s in catalogSections) {
          if (s['id']?.toString() == sectionId) {
            batchRow = s;
            break;
          }
        }
        if (batchRow != null) {
          final needles = _sectionMenuNameCandidates(batchRow).map((n) => n.toLowerCase()).toSet();
          for (final s in tree!.sectionsFor(session.classMenuId)) {
            final menuName = s['name']?.toString().toLowerCase() ?? '';
            if (needles.contains(menuName)) {
              session.sectionMenuId = s['id']?.toString();
              break;
            }
          }
        }
      }
    }
  }

  void _applySubjectSubfolderDefault(UploadVideoSession session) {
    session.subjectSubfolderMenuId = null;
    if (tree == null || session.subjectMenuId == null) return;
    final kids = tree!.subfoldersFor(session.subjectMenuId);
    if (kids.length == 1) {
      session.subjectSubfolderMenuId = kids.first['id']?.toString();
    }
  }

  void _onCatalogSubjectSelected(UploadVideoSession session, String? subjectId) {
    if (subjectId == null) return;
    session.catalogSubjectId = subjectId;
    session.catalogChapterId = null;
    subjectChapters = [];
    String name = '';
    for (final s in catalogSubjects) {
      if (s['id']?.toString() == subjectId) {
        name = s['subjectName']?.toString() ?? '';
        break;
      }
    }
    _applyCatalogToMenuSelection(session);
    if (name.isNotEmpty) _pickSubjectMenuByName(session, name);
    _applySubjectSubfolderDefault(session);
  }

  void _pickSubjectMenuByName(UploadVideoSession session, String subjectName) {
    if (tree == null || subjectName.isEmpty) return;
    if (session.sectionMenuId == null) return;
    final needle = subjectName.toLowerCase();
    final subjects = tree!.subjectsFor(session.sectionMenuId);
    if (session.catalogSubjectId != null) {
      for (final sub in subjects) {
        if (_routeContains(sub, session.catalogSubjectId!)) {
          session.subjectMenuId = sub['id']?.toString();
          _applySubjectSubfolderDefault(session);
          return;
        }
      }
    }
    for (final sub in subjects) {
      if (sub['name']?.toString().toLowerCase() == needle) {
        session.subjectMenuId = sub['id']?.toString();
        _applySubjectSubfolderDefault(session);
        return;
      }
    }
    if (subjects.length == 1) {
      session.subjectMenuId = subjects.first['id']?.toString();
      _applySubjectSubfolderDefault(session);
    }
  }

  void _syncMenuFoldersFromCatalog(UploadVideoSession session) {
    _applyCatalogToMenuSelection(session);
    if (session.catalogSubjectId != null) {
      _onCatalogSubjectSelected(session, session.catalogSubjectId);
    } else if (session.sectionMenuId != null) {
      final subs = tree?.subjectsFor(session.sectionMenuId) ?? [];
      if (subs.length == 1) {
        session.subjectMenuId = subs.first['id']?.toString();
        _applySubjectSubfolderDefault(session);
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
    if (publish && s.sectionMenuId == null) errs.add('Select batch.');
    if (_targetMenuId == null) {
      errs.add('Select a batch (sync folders from programs if the list is empty).');
    }
    if (tree != null && s.subjectMenuId != null) {
      final nested = tree!.subfoldersFor(s.subjectMenuId);
      if (nested.length > 1 && s.subjectSubfolderMenuId == null) {
        errs.add('Choose a topic subfolder under the subject.');
      }
    }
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
    _applyCatalogIdsFromMenus(session);
    if (tree != null && session.catalogClassId != null) {
      _syncMenuFoldersFromCatalog(session);
    }
    final menuId = _targetMenuId;
    if (menuId == null || session.video == null) {
      if (session.subjectMenuId == null) {
        showMessage(
          context,
          tree?.classMenus.isEmpty ?? true
              ? 'Sync video folders from programs, then select a batch.'
              : 'Select a batch.',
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
      final title = _topicCtrl.text.trim();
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
      final cid = c['id']?.toString();
      if (cid == menuId) return c['name']?.toString();
      for (final s in tree!.sectionsFor(cid)) {
        final sid = s['id']?.toString();
        if (sid == menuId) return s['name']?.toString();
        for (final sub in tree!.subjectsFor(sid)) {
          final subjId = sub['id']?.toString();
          if (subjId == menuId) return sub['name']?.toString();
          for (final child in tree!.subfoldersFor(subjId)) {
            if (child['id']?.toString() == menuId) {
              return '${sub['name']} › ${child['name']}';
            }
          }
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
                    onChanged: _onAcademicYearChanged,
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
    final t = tree;
    final batchOptions = _batchDropdownOptions(t);
    final batchMenuValue =
        batchOptions.any((o) => o.sectionId == session.sectionMenuId) ? session.sectionMenuId : null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Video details', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: _UploadTheme.navy)),
            if ((t?.classMenus ?? []).isEmpty) ...[
              const SizedBox(height: 12),
              Card(
                color: const Color(0xFFFFF7ED),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('No video folders yet', style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        onPressed: syncingFolders ? null : _syncVideoFolders,
                        icon: syncingFolders
                            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.sync),
                        label: const Text('Sync folders from programs'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: batchMenuValue,
              decoration: InputDecoration(
                labelText: 'Batch',
                border: const OutlineInputBorder(),
                helperText: batchOptions.isEmpty
                    ? 'No batches — tap Sync folders from programs or add batches under Coaching → Batches'
                    : 'Pick batch / section (class name is shown in the label)',
              ),
              items: [
                for (final opt in batchOptions)
                  DropdownMenuItem(value: opt.sectionId, child: Text(opt.label)),
              ],
              onChanged: batchOptions.isEmpty
                  ? null
                  : (v) async {
                      await _onBatchFolderChanged(session, v);
                      if (mounted) setState(() {});
                    },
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
                    helperText: catalogSubjects.isEmpty
                        ? 'Choose a batch — subjects come from that program / batch'
                        : 'e.g. History, Geography',
                  ),
                  items: [
                    for (final row in catalogSubjects)
                      DropdownMenuItem(
                        value: row['id']?.toString(),
                        child: Text(row['subjectName']?.toString() ?? 'Subject'),
                      ),
                  ],
                  onChanged: catalogSubjects.isEmpty
                      ? null
                      : (v) async {
                          if (v == null) {
                            setState(() {
                              session.catalogSubjectId = null;
                              session.catalogChapterId = null;
                              subjectChapters = [];
                            });
                            return;
                          }
                          _onCatalogSubjectSelected(session, v);
                          await _loadSubjectChapters(v);
                          if (mounted) setState(() {});
                        },
                );
                final chapterRows = subjectChapters.isNotEmpty ? subjectChapters : courseChapters;
                final chapterField = DropdownButtonFormField<String?>(
                  value: chapterRows.any((r) => r['id']?.toString() == session.catalogChapterId) ? session.catalogChapterId : null,
                  decoration: InputDecoration(
                    labelText: 'Chapter',
                    border: const OutlineInputBorder(),
                    helperText: loadingChapters
                        ? 'Loading chapters…'
                        : chapterRows.isEmpty
                            ? 'No chapters yet. Add a chapter for this subject'
                            : 'Pick the chapter this video belongs to',
                  ),
                  items: [
                    for (final row in chapterRows)
                      DropdownMenuItem(value: row['id']?.toString(), child: Text(row['title']?.toString() ?? 'Chapter')),
                  ],
                  onChanged: chapterRows.isEmpty ? null : (v) => setState(() => session.catalogChapterId = v),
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

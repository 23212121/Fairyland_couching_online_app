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
import 'video_library/upload_video_session.dart';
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
  Map<String, dynamic>? storage;
  bool loading = true;
  String? error;
  bool _cancelRequested = false;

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
      final results = await Future.wait([
        VideoLibraryTree.load(api),
        Future.value(catalogRows),
        api.storageStatus(),
      ]);
      if (!mounted) return;
      catalogRows = List<Map<String, dynamic>>.from(results[1] as List);
      final years = catalogRows.map((c) => c['academicYear']?.toString()).whereType<String>().toSet().toList()..sort();
      final session = ref.read(uploadVideoSessionProvider);
      setState(() {
        tree = results[0] as VideoLibraryTree;
        catalogClasses = catalogRows;
        storage = results[2] as Map<String, dynamic>;
        loading = false;
        session.academicYear ??= years.isNotEmpty ? years.last : null;
      });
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

  Future<void> pickVideo() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: _videoTypes,
      withData: kIsWeb,
      withReadStream: kIsWeb,
    );
    final file = picked?.files.single;
    if (file == null) return;
    final video = PickedVideoFile.fromPlatform(file);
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
    if (_titleCtrl.text.trim().isEmpty) errs.add('Video title is required.');
    if (_titleCtrl.text.trim().length > _titleMax) errs.add('Title is too long.');
    if (_descCtrl.text.trim().length > _descMax) errs.add('Description is too long.');
    if (s.subjectMenuId == null) errs.add('Select class, section, and subject folder.');
    if (publish && s.visibility == 'section' && s.sectionMenuId == null) errs.add('Choose a section for limited visibility.');
    return errs;
  }

  Future<void> _upload({required bool draft}) async {
    final session = ref.read(uploadVideoSessionProvider);
    final errs = _validate(publish: !draft);
    if (errs.isNotEmpty) {
      showMessage(context, errs.first);
      return;
    }
    final menuId = _targetMenuId;
    if (menuId == null || session.video == null) return;

    setState(() {
      _cancelRequested = false;
      session.uploading = true;
      session.failed = false;
      session.progress = 0;
      session.workflowStatus = draft ? 'Draft' : 'Processing';
      session.videoStatus = 'Uploading…';
    });

    final sectionName = _labelForMenu(session.sectionMenuId);
    final meta = tree!.buildDescription(
      topic: _topicCtrl.text.trim(),
      visibility: session.visibility == 'section' ? 'section_only' : 'all_students',
      sectionLabel: sectionName,
      status: draft ? 'draft' : 'published',
      publishAtIso: session.publishAt?.toUtc().toIso8601String(),
      academicYear: session.academicYear,
      notifyStudents: session.notifyStudents,
    );
    final description = [_descCtrl.text.trim(), meta].where((s) => s.isNotEmpty).join('\n\n');

    try {
      final api = ref.read(apiProvider);
      final title = _titleCtrl.text.trim();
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
              ? 'Video uploaded. Students assigned to this subject will be notified.'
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
    session.progress = sent / total;
    session.videoStatus = uploadProgressLabel(session.progress);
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
            const Text('MP4, MOV, AVI, MKV · max 2GB recommended', style: TextStyle(color: _UploadTheme.slate)),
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
              Text('${(session.progress * 100).round()}%', style: const TextStyle(fontSize: 12)),
            ],
            Wrap(
              spacing: 8,
              children: [
                if (session.failed)
                  TextButton(onPressed: () => _upload(draft: session.workflowStatus == 'Draft'), child: const Text('Retry')),
                if (session.uploading)
                  TextButton(
                    onPressed: () {
                      _cancelRequested = true;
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
            const Text('Video Details', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: _UploadTheme.navy)),
            const SizedBox(height: 16),
            _labeledField('Video title', _titleCtrl, maxLength: _titleMax, required: true),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, c) {
                final stack = c.maxWidth < 640;
                final classField = DropdownButtonFormField<String>(
                  value: session.classMenuId,
                  decoration: const InputDecoration(labelText: 'Class', border: OutlineInputBorder()),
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
                  decoration: const InputDecoration(labelText: 'Section', border: OutlineInputBorder()),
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
            DropdownButtonFormField<String>(
              value: session.subjectMenuId,
              decoration: const InputDecoration(labelText: 'Subject folder', border: OutlineInputBorder()),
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
              title: const Text('Notify assigned students'),
              subtitle: const Text('Inbox alert for students in this class, section, and subject'),
              value: session.notifyStudents,
              onChanged: (v) => setState(() => session.notifyStudents = v),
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

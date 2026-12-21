import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../widgets.dart';

/// Batch → Subject → Topic (chapter) tree — single place to upload content.
class BatchContentTreePanel extends ConsumerStatefulWidget {
  const BatchContentTreePanel({
    super.key,
    required this.classId,
    required this.sectionId,
    required this.batchLabel,
  });

  final String classId;
  final String sectionId;
  final String batchLabel;

  @override
  ConsumerState<BatchContentTreePanel> createState() => _BatchContentTreePanelState();
}

class _BatchContentTreePanelState extends ConsumerState<BatchContentTreePanel> {
  List<Map<String, dynamic>> subjects = [];
  final Map<String, List<Map<String, dynamic>>> chaptersBySubject = {};
  bool loading = true;
  String? error;
  final Set<String> expandedSubjects = {};
  final Set<String> expandedChapters = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      final subs = await api.classCatalogSubjects(widget.classId);
      final chMap = <String, List<Map<String, dynamic>>>{};
      for (final s in subs) {
        final id = s['id']?.toString();
        if (id == null) continue;
        var chapters = <Map<String, dynamic>>[];
        final embedded = s['chapters'];
        if (embedded is List && embedded.isNotEmpty) {
          chapters = embedded.whereType<Map<String, dynamic>>().toList();
        } else {
          try {
            chapters = await api.classCatalogSubjectChapters(id);
          } catch (_) {}
        }
        chMap[id] = chapters;
      }
      if (!mounted) return;
      setState(() {
        subjects = subs;
        chaptersBySubject
          ..clear()
          ..addAll(chMap);
        loading = false;
        if (subs.isNotEmpty) expandedSubjects.add(subs.first['id'].toString());
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        loading = false;
      });
    }
  }

  void _upload({String? subjectId, String? chapterId}) {
    final q = {
      'classId': widget.classId,
      'sectionId': widget.sectionId,
      if (subjectId != null) 'subjectId': subjectId,
      if (chapterId != null) 'chapterId': chapterId,
    };
    final uri = Uri(path: '/menu/upload-video', queryParameters: q);
    context.push(uri.toString());
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            EmptyView(title: error!),
            FilledButton(onPressed: _load, child: const Text('Retry')),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(Icons.layers_outlined, color: Color(0xFF2563EB)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Batch: ${widget.batchLabel}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      const SizedBox(height: 4),
                      const Text(
                        'Hierarchy: Batch → Subject → Topic → Videos & files',
                        style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => _upload(),
                  icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                  label: const Text('Upload'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (subjects.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('Add subjects to this program under the Subjects tab, then add topics (chapters).'),
            ),
          )
        else
          Expanded(
            child: Card(
              margin: EdgeInsets.zero,
              child: ListView(
                children: [
                  for (final s in subjects) _subjectNode(s),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _subjectNode(Map<String, dynamic> subject) {
    final sid = subject['id']?.toString() ?? '';
    final open = expandedSubjects.contains(sid);
    final chapters = chaptersBySubject[sid] ?? [];
  final name = subject['subjectName']?.toString() ?? 'Subject';
    return Column(
      children: [
        ListTile(
          leading: Icon(Icons.menu_book_outlined, color: Colors.blue.shade700),
          title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Upload to subject',
                icon: const Icon(Icons.add_circle_outline),
                onPressed: () => _upload(subjectId: sid),
              ),
              Icon(open ? Icons.expand_less : Icons.expand_more),
            ],
          ),
          onTap: () => setState(() {
            if (open) {
              expandedSubjects.remove(sid);
            } else {
              expandedSubjects.add(sid);
            }
          }),
        ),
        if (open)
          Padding(
            padding: const EdgeInsets.only(left: 16),
            child: chapters.isEmpty
                ? const ListTile(
                    dense: true,
                    title: Text('No topics yet — add chapters in Subject Management'),
                  )
                : Column(
                    children: [
                      for (final ch in chapters) _chapterNode(sid, ch),
                    ],
                  ),
          ),
        const Divider(height: 1),
      ],
    );
  }

  Widget _chapterNode(String subjectId, Map<String, dynamic> chapter) {
    final cid = chapter['id']?.toString() ?? '';
    final open = expandedChapters.contains(cid);
    final title = chapter['title']?.toString() ?? 'Topic';
    return Column(
      children: [
        ListTile(
          dense: true,
          leading: Icon(Icons.folder_outlined, color: Colors.amber.shade800),
          title: Text(title),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Upload video here',
                icon: const Icon(Icons.videocam_outlined, size: 20),
                onPressed: () => _upload(subjectId: subjectId, chapterId: cid),
              ),
              Icon(open ? Icons.expand_less : Icons.expand_more, size: 20),
            ],
          ),
          onTap: () => setState(() {
            if (open) {
              expandedChapters.remove(cid);
            } else {
              expandedChapters.add(cid);
            }
          }),
        ),
        if (open)
          Padding(
            padding: const EdgeInsets.only(left: 48, bottom: 8),
            child: Column(
              children: [
                ListTile(
                  dense: true,
                  leading: Icon(Icons.play_circle_outline, color: Colors.green.shade700, size: 20),
                  title: const Text('Videos', style: TextStyle(fontSize: 13)),
                  subtitle: const Text('Use Upload — files are tagged to this topic', style: TextStyle(fontSize: 12)),
                  onTap: () => _upload(subjectId: subjectId, chapterId: cid),
                ),
                ListTile(
                  dense: true,
                  leading: Icon(Icons.picture_as_pdf_outlined, color: Colors.red.shade700, size: 20),
                  title: const Text('Notes & PDFs', style: TextStyle(fontSize: 13)),
                  subtitle: const Text('Content library upload with same batch & subject', style: TextStyle(fontSize: 12)),
                  onTap: () => context.push(
                    '/lms/content-library/upload?classId=${widget.classId}&sectionId=${widget.sectionId}&subjectId=$subjectId',
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
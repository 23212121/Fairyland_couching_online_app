import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../video_play.dart';
import '../widgets.dart';
import 'student_home_dashboard.dart';

class PortalVideosPage extends ConsumerStatefulWidget {
  const PortalVideosPage({super.key, this.embeddedInStudentShell = false});

  final bool embeddedInStudentShell;

  @override
  ConsumerState<PortalVideosPage> createState() => _PortalVideosPageState();
}

class _PortalVideosPageState extends ConsumerState<PortalVideosPage> {
  List<Map<String, dynamic>> rows = [];
  bool loading = true;
  String? error;
  String subjectFilter = 'All';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = rows.isEmpty;
      error = null;
    });
    try {
      final loaded = await ref.read(apiProvider).portalVideos();
      if (!mounted) return;
      setState(() {
        rows = loaded;
        loading = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        loading = false;
      });
    }
  }

  Future<void> play(Map<String, dynamic> row) async {
    final source = row['source']?.toString().toUpperCase();
    final id = row['id']?.toString();
    if (id == null) return;
    if (source == 'MENU') {
      await openMenuVideo(context, ref, {
        'id': id,
        'title': row['title'],
        'fileName': row['fileName'],
        'contentType': row['contentType'],
        'sizeBytes': row['sizeBytes'],
        'menuPath': row['subtitle'],
      });
    } else if (source == 'CATALOG') {
      if (!context.mounted) return;
      context.push('/content/lesson/$id', extra: row['title']);
    } else {
      await openMaterialVideo(context, ref, {
        'id': id,
        'name': row['title'],
        'fileName': row['fileName'],
        'contentType': row['contentType'],
        'sizeBytes': row['sizeBytes'],
      });
    }
  }

  List<String> get _subjects {
    final names = <String>{};
    for (final row in rows) {
      final name = row['subjectName']?.toString().trim();
      if (name != null && name.isNotEmpty) names.add(name);
    }
    final list = names.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return ['All', ...list];
  }

  List<Map<String, dynamic>> get _visibleRows {
    if (subjectFilter == 'All') return rows;
    return [
      for (final row in rows)
        if ((row['subjectName']?.toString() ?? '') == subjectFilter) row,
    ];
  }

  Map<String, List<Map<String, dynamic>>> _grouped(List<Map<String, dynamic>> items) {
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final row in items) {
      final key = (row['subjectName']?.toString().trim().isNotEmpty == true)
          ? row['subjectName'].toString()
          : 'Other videos';
      groups.putIfAbsent(key, () => []).add(row);
    }
    return groups;
  }

  Widget _buildBody(BuildContext context, {required bool canUpload, required bool embedded, required bool student}) {
    final visible = _visibleRows;
    final groups = _grouped(visible);
    final subjectNames = _subjects;
    return loading
        ? Center(child: CircularProgressIndicator(color: embedded ? StudentCoachColors.header : null))
        : RefreshIndicator(
            color: embedded ? StudentCoachColors.header : null,
            onRefresh: load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                if (error != null) ...[
                  Text(error!, style: const TextStyle(color: AppColors.error)),
                  const SizedBox(height: 12),
                ],
                Text(
                  student
                      ? 'Videos for subjects assigned to you. New uploads also appear in Inbox.'
                      : 'Videos grouped by subject. Students only see subjects assigned to their class and section.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey.shade700),
                ),
                const SizedBox(height: 12),
                if (subjectNames.length > 2)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final name in subjectNames)
                        ChoiceChip(
                          label: Text(name),
                          selected: subjectFilter == name,
                          onSelected: (_) => setState(() => subjectFilter = name),
                        ),
                    ],
                  ),
                if (subjectNames.length > 2) const SizedBox(height: 12),
                if (rows.isEmpty)
                  EmptyView(
                    title: student ? 'No videos for your subjects yet' : 'No videos yet',
                    detail: student
                        ? 'When your teacher uploads a video for a subject assigned to you, it will show here.'
                        : 'Upload from Upload video and choose a course, subject, and chapter name so enrolled students can watch.',
                  )
                else if (visible.isEmpty)
                  const EmptyView(title: 'No videos in this subject', detail: 'Choose another subject or upload a video.')
                else
                  for (final entry in groups.entries) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
                      child: Text(
                        '${entry.key} · ${entry.value.length} video${entry.value.length == 1 ? '' : 's'}',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    for (final row in entry.value)
                      Card(
                        color: Colors.white,
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: StudentCoachColors.header.withValues(alpha: 0.1),
                            child: Icon(
                              row['source']?.toString().toUpperCase() == 'COURSE'
                                  ? Icons.menu_book_outlined
                                  : Icons.video_library_outlined,
                              color: StudentCoachColors.header,
                            ),
                          ),
                          title: Text(row['title']?.toString() ?? 'Video'),
                          subtitle: Text(
                            '${row['preview'] == true && row['entitled'] != true ? 'Free preview · ' : ''}${row['subtitle'] ?? ''}\n${videoQualityLabel(
                              fileName: row['fileName']?.toString(),
                              contentType: row['contentType']?.toString(),
                              sizeBytes: row['sizeBytes'] as num?,
                            )}',
                          ),
                          isThreeLine: true,
                          trailing: IconButton(
                            tooltip: 'Play',
                            icon: const Icon(Icons.play_circle_outline, color: StudentCoachColors.header),
                            onPressed: () => play(row),
                          ),
                          onTap: () => play(row),
                        ),
                      ),
                  ],
              ],
            ),
          );
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(sessionProvider).role;
    final canUpload = isAdmin(role) || role == 'TEACHER';
    final embedded = widget.embeddedInStudentShell;
    final student = role == 'STUDENT';

    if (embedded) {
      return ColoredBox(
        color: StudentCoachColors.pageBg,
        child: _buildBody(context, canUpload: canUpload, embedded: true, student: student),
      );
    }

    return Scaffold(
      appBar: fairylandAppBar(
        context,
        title: 'Videos',
        actions: [
          IconButton(tooltip: 'Refresh', onPressed: load, icon: const Icon(Icons.refresh_outlined)),
          if (canUpload)
            IconButton(
              tooltip: 'Upload video',
              onPressed: () => context.push('/menu/upload-video'),
              icon: const Icon(Icons.cloud_upload_outlined),
            ),
        ],
      ),
      floatingActionButton: canUpload
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/menu/upload-video'),
              icon: const Icon(Icons.cloud_upload_outlined),
              label: const Text('Upload video'),
            )
          : null,
      body: _buildBody(context, canUpload: canUpload, embedded: false, student: student),
    );
  }
}

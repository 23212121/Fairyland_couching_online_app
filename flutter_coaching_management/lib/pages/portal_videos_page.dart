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

  Widget _buildBody(BuildContext context, {required bool canUpload, required bool embedded, required bool student}) {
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
                if (rows.isEmpty)
                  EmptyView(
                    title: student ? 'No videos for your subjects yet' : 'No videos yet',
                    detail: student
                        ? 'When your teacher uploads a video for a subject assigned to you, it will show here.'
                        : 'Upload from Upload video and choose a course, subject, and chapter name so enrolled students can watch.',
                  )
                else
                  CoachRecordTable(
                    rows: rows,
                    minWidth: 980,
                    empty: 'No videos match these filters',
                    onRowTap: play,
                    valueFor: (row, field) {
                      switch (field) {
                        case 'title':
                          return row['title']?.toString() ?? '';
                        case 'subject':
                          return row['subjectName']?.toString() ?? '';
                        case 'detail':
                          return row['subtitle']?.toString() ?? '';
                        case 'quality':
                          return videoQualityLabel(
                            fileName: row['fileName']?.toString(),
                            contentType: row['contentType']?.toString(),
                            sizeBytes: row['sizeBytes'] as num?,
                          );
                        case 'access':
                          return row['preview'] == true && row['entitled'] != true ? 'Free preview' : 'Enrolled';
                        default:
                          return '';
                      }
                    },
                    columns: const [
                      CoachTableColumn(label: 'Video', field: 'title', flex: 3),
                      CoachTableColumn(label: 'Subject', field: 'subject', flex: 2),
                      CoachTableColumn(label: 'Details', field: 'detail', flex: 3),
                      CoachTableColumn(label: 'Quality', field: 'quality', flex: 2),
                      CoachTableColumn(label: 'Access', field: 'access', flex: 2),
                    ],
                    actions: (row) => TextButton(onPressed: () => play(row), child: const Text('Play')),
                  ),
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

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

  Widget _buildBody(BuildContext context, {required bool canUpload, required bool embedded}) {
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
                if (!embedded)
                  Text(
                    'All portal videos — study menus and course uploads. Use H.264 MP4 for best playback in the browser.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey.shade700),
                  ),
                if (!embedded) const SizedBox(height: 16),
                if (rows.isEmpty)
                  const EmptyView(
                    title: 'No videos yet',
                    detail: 'Teachers and admins can upload from Upload video in the menu.',
                  )
                else
                  for (final row in rows)
                    Card(
                      color: Colors.white,
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: StudentCoachColors.header.withValues(alpha: 0.1),
                          child: Icon(
                            row['source']?.toString().toUpperCase() == 'MENU'
                                ? Icons.video_library_outlined
                                : Icons.menu_book_outlined,
                            color: StudentCoachColors.header,
                          ),
                        ),
                        title: Text(row['title']?.toString() ?? 'Video'),
                        subtitle: Text(
                          '${row['subtitle'] ?? ''}\n${videoQualityLabel(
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
            ),
          );
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(sessionProvider).role;
    final canUpload = isAdmin(role) || role == 'TEACHER';
    final embedded = widget.embeddedInStudentShell;

    if (embedded) {
      return ColoredBox(
        color: StudentCoachColors.pageBg,
        child: _buildBody(context, canUpload: canUpload, embedded: true),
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
      body: _buildBody(context, canUpload: canUpload, embedded: false),
    );
  }
}

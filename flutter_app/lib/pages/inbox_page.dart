import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../widgets.dart';
import 'student_home_dashboard.dart';

class InboxPage extends ConsumerStatefulWidget {
  const InboxPage({super.key, this.embeddedInStudentShell = false, this.embeddedInSchoolShell = false, this.onOpenVideos});

  final bool embeddedInStudentShell;
  final bool embeddedInSchoolShell;
  final VoidCallback? onOpenVideos;

  @override
  ConsumerState<InboxPage> createState() => _InboxPageState();
}

class _InboxPageState extends ConsumerState<InboxPage> {
  late Future<List<List<Map<String, dynamic>>>> future;

  @override
  void initState() {
    super.initState();
    future = _load();
  }

  Future<List<List<Map<String, dynamic>>>> _load() async {
    final api = ref.read(apiProvider);
    final results = await Future.wait([api.announcements(), api.notifications()]);
    return results;
  }

  Future<void> compose() async {
    final title = TextEditingController();
    final body = TextEditingController();
    var audience = ref.read(sessionProvider).role == 'TEACHER' ? 'COURSE' : 'ALL';
    String? courseId;
    String? subjectId;
    List<Map<String, dynamic>> courses = [];
    try {
      courses = await ref.read(apiProvider).courses();
    } catch (_) {}
    if (!mounted) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Announcement'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppTextField(label: 'Title', controller: title, prefixIconData: Icons.title),
                const AppFormFieldGap(height: 12),
                AppTextField(label: 'Message', controller: body, maxLines: 3, prefixIconData: Icons.message_outlined),
                const AppFormFieldGap(height: 12),
                AppDropdownField<String>(
                  label: 'Audience',
                  value: audience,
                  prefixIconData: Icons.campaign_outlined,
                  items: [
                    if (isAdmin(ref.read(sessionProvider).role)) const DropdownMenuItem(value: 'ALL', child: Text('Everyone')),
                    const DropdownMenuItem(value: 'COURSE', child: Text('One course')),
                    const DropdownMenuItem(value: 'SUBJECT', child: Text('One subject')),
                  ],
                  onChanged: (value) => setLocal(() => audience = value ?? audience),
                ),
                if (audience != 'ALL') ...[
                  const AppFormFieldGap(height: 12),
                  AppDropdownField<String>(
                    label: 'Course',
                    value: courseId,
                    prefixIconData: Icons.menu_book_outlined,
                    items: [for (final course in courses) DropdownMenuItem(value: course['id'].toString(), child: Text(course['title']?.toString() ?? 'Course'))],
                    onChanged: (value) => setLocal(() => courseId = value),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Publish')),
          ],
        ),
      ),
    );
    if (saved != true) return;
    if (audience == 'SUBJECT' && courseId != null) {
      final course = await ref.read(apiProvider).course(courseId!);
      final subjects = (course['subjects'] as List? ?? []);
      if (subjects.isNotEmpty) subjectId = Map<String, dynamic>.from(subjects.first as Map)['id'].toString();
    }
    try {
      await ref.read(apiProvider).createAnnouncement({
        'title': title.text.trim(),
        'body': body.text.trim(),
        'audience': audience,
        if (courseId != null) 'courseId': courseId,
        if (subjectId != null) 'subjectId': subjectId,
      });
      setState(() => future = _load());
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(sessionProvider).role;
    final canPost = isAdmin(role) || role == 'TEACHER';
    final body = FutureBuilder(
      future: future,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return snapshot.hasError
              ? EmptyView(title: errorText(snapshot.error!))
              : Center(child: CircularProgressIndicator(color: widget.embeddedInStudentShell ? StudentCoachColors.header : null));
        }
        final announcements = snapshot.data![0];
        final notices = snapshot.data![1];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const SectionLabel('Announcements'),
            if (announcements.isEmpty) const Text('No announcements'),
            for (final item in announcements)
              Card(
                color: Colors.white,
                child: ListTile(
                  title: Text(item['title']?.toString() ?? ''),
                  subtitle: Text('${item['body']}\n${item['createdByName'] ?? ''} · ${formatWhen(item['createdAt'])}'),
                  isThreeLine: true,
                ),
              ),
            const SectionLabel('Notifications'),
            if (notices.isEmpty) const Text('No notifications'),
            for (final item in notices)
              Card(
                color: Colors.white,
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(item['title']?.toString() ?? ''),
                  subtitle: Text(item['body']?.toString() ?? ''),
                  onTap: item['type']?.toString() == 'VIDEO'
                      ? () {
                          if (widget.onOpenVideos != null) {
                            widget.onOpenVideos!();
                          } else {
                            context.push('/menu/videos');
                          }
                        }
                      : null,
                  trailing: item['read'] == true
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.mark_email_read_outlined, color: StudentCoachColors.header),
                          onPressed: () async {
                            await ref.read(apiProvider).markRead(item['id'].toString());
                            setState(() => future = _load());
                          },
                        ),
                ),
              ),
          ],
        );
      },
    );

    if (widget.embeddedInStudentShell) {
      return ColoredBox(color: StudentCoachColors.pageBg, child: body);
    }
    if (widget.embeddedInSchoolShell) {
      return body;
    }

    return Scaffold(
      floatingActionButton: canPost ? FloatingActionButton.extended(onPressed: compose, icon: const Icon(Icons.campaign_outlined), label: const Text('Announce')) : null,
      body: body,
    );
  }
}

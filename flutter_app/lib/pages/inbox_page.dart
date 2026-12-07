import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
  int generation = 0;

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
      if (mounted) setState(() => generation++);
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(sessionProvider).role;
    final canPost = isAdmin(role) || role == 'TEACHER';
    final body = NotificationsPageBody(
      key: ValueKey('notices-$generation'),
      onOpenVideos: widget.onOpenVideos,
      canCompose: canPost,
      onCompose: compose,
      pageColor: widget.embeddedInStudentShell ? StudentCoachColors.pageBg : Colors.white,
    );

    if (widget.embeddedInStudentShell || widget.embeddedInSchoolShell) {
      return body;
    }

    return Scaffold(body: body);
  }
}

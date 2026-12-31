import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../widgets.dart';

class CourseManagementListPage extends ConsumerStatefulWidget {
  const CourseManagementListPage({super.key});

  @override
  ConsumerState<CourseManagementListPage> createState() => _CourseManagementListPageState();
}

class _CourseManagementListPageState extends ConsumerState<CourseManagementListPage> {
  List<Map<String, dynamic>> courses = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = courses.isEmpty;
      error = null;
    });
    try {
      final rows = await ref.read(apiProvider).courseManagementList();
      if (!mounted) return;
      setState(() {
        courses = rows;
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

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final isAdminRole = isAdmin(session.role);
    final title = isAdminRole ? 'All courses' : 'My courses';

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: fairylandAppBar(context, title: 'Course management'),
      body: RefreshIndicator(
        onRefresh: load,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(
              isAdminRole
                  ? 'Review and manage every coaching course.'
                  : 'Courses assigned to you only.',
              style: const TextStyle(color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 16),
            if (loading)
              const Center(child: Padding(padding: EdgeInsets.all(48), child: CircularProgressIndicator()))
            else if (error != null)
              EmptyView(title: error!)
            else if (courses.isEmpty)
              const EmptyView(title: 'No courses', detail: 'Create a catalog course or ask admin for assignment.')
            else
              CoachRecordTable(
                rows: courses,
                minWidth: 1080,
                empty: 'No courses match these filters',
                onRowTap: (course) => context.push('/coaching/courses/${course['id']}'),
                valueFor: (course, field) {
                  switch (field) {
                    case 'title':
                      return course['title']?.toString() ?? '';
                    case 'subject':
                      return course['subjectName']?.toString() ?? '';
                    case 'teacher':
                      return course['teacherName']?.toString() ?? '';
                    case 'chapters':
                      return '${course['chapterCount'] ?? 0}';
                    case 'videos':
                      return '${course['videoCount'] ?? 0}';
                    case 'students':
                      return '${course['studentCount'] ?? 0}';
                    case 'status':
                      return course['status']?.toString() ?? '';
                    default:
                      return '';
                  }
                },
                columns: const [
                  CoachTableColumn(label: 'Course', field: 'title', flex: 3),
                  CoachTableColumn(label: 'Subject', field: 'subject', flex: 2),
                  CoachTableColumn(label: 'Teacher', field: 'teacher', flex: 2),
                  CoachTableColumn(label: 'Chapters', field: 'chapters', flex: 1),
                  CoachTableColumn(label: 'Videos', field: 'videos', flex: 1),
                  CoachTableColumn(label: 'Students', field: 'students', flex: 1),
                  CoachTableColumn(label: 'Status', field: 'status', flex: 2),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
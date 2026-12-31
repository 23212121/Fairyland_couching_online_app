import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../widgets.dart';

class SubjectManagementPage extends ConsumerStatefulWidget {
  const SubjectManagementPage({super.key});

  @override
  ConsumerState<SubjectManagementPage> createState() => _SubjectManagementPageState();
}

class _SubjectManagementPageState extends ConsumerState<SubjectManagementPage> {
  List<Map<String, dynamic>> subjects = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = subjects.isEmpty;
      error = null;
    });
    try {
      final rows = await ref.read(apiProvider).managedCourseSubjects();
      if (!mounted) return;
      setState(() {
        subjects = rows;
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
    final admin = isAdmin(ref.watch(sessionProvider).role);
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: fairylandAppBar(context, title: 'Subject Management'),
      floatingActionButton: admin
          ? FloatingActionButton.extended(
              onPressed: () async {
                await context.push('/coaching/manage-subjects/new');
                if (mounted) await load();
              },
              icon: const Icon(Icons.add),
              label: const Text('Create Subject'),
            )
          : null,
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: error!)
              : RefreshIndicator(
                  onRefresh: load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Subject Management',
                              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          if (admin)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFFDBEAFE),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text('Admin', style: TextStyle(color: Color(0xFF1D4ED8), fontWeight: FontWeight.w700)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        admin
                            ? 'All subjects grouped by course.'
                            : 'Subjects assigned to you, grouped by course.',
                        style: const TextStyle(color: Color(0xFF64748B)),
                      ),
                      const SizedBox(height: 16),
                      if (subjects.isEmpty)
                        const EmptyView(title: 'No subjects yet', detail: 'Create a subject under a course to get started.')
                      else
                        CoachRecordTable(
                          rows: subjects,
                          minWidth: 900,
                          empty: 'No subjects match these filters',
                          onRowTap: (subject) async {
                            await context.push('/coaching/manage-subjects/${subject['id']}');
                            if (mounted) await load();
                          },
                          valueFor: (subject, field) {
                            switch (field) {
                              case 'title':
                                return subject['title']?.toString() ?? '';
                              case 'course':
                                return subject['courseTitle']?.toString() ?? '';
                              case 'code':
                                return subject['code']?.toString() ?? '';
                              case 'chapters':
                                return '${subject['chapterCount'] ?? 0}';
                              case 'status':
                                return subject['active'] != false ? 'Active' : 'Inactive';
                              default:
                                return '';
                            }
                          },
                          columns: const [
                            CoachTableColumn(label: 'Subject', field: 'title', flex: 3),
                            CoachTableColumn(label: 'Course', field: 'course', flex: 3),
                            CoachTableColumn(label: 'Code', field: 'code', flex: 2),
                            CoachTableColumn(label: 'Chapters', field: 'chapters', flex: 1),
                            CoachTableColumn(label: 'Status', field: 'status', flex: 2),
                          ],
                        ),
                    ],
                  ),
                ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../widgets.dart';
import 'catalog_dialogs.dart';
import 'catalog_format.dart';

class ContentStudioPage extends ConsumerStatefulWidget {
  const ContentStudioPage({super.key, this.embedded = false});

  final bool embedded;

  @override
  ConsumerState<ContentStudioPage> createState() => _ContentStudioPageState();
}

class _ContentStudioPageState extends ConsumerState<ContentStudioPage> with SingleTickerProviderStateMixin {
  late final TabController tabs;
  Map<String, dynamic> stats = {};
  List<Map<String, dynamic>> subjects = [];
  List<Map<String, dynamic>> courses = [];
  List<Map<String, dynamic>> purchases = [];
  final Map<String, Map<String, dynamic>> details = {};
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    tabs = TabController(length: 6, vsync: this);
    load();
  }

  @override
  void dispose() {
    tabs.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = subjects.isEmpty;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      final loadedStats = await api.catalogStats();
      final loadedSubjects = await api.catalogSubjects();
      final loadedCourses = await api.catalogExplore();
      final loadedPurchases = await api.catalogPurchases();
      final loadedDetails = <String, Map<String, dynamic>>{};
      for (final course in loadedCourses.take(20)) {
        final id = course['id']?.toString();
        if (id == null) continue;
        try {
          loadedDetails[id] = await api.catalogCourse(id);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        stats = loadedStats;
        subjects = loadedSubjects;
        courses = loadedCourses;
        purchases = loadedPurchases;
        details
          ..clear()
          ..addAll(loadedDetails);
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

  Future<void> _createCourse() async {
    final course = await showCreateCatalogCourseDialog(context, ref, subjects: subjects);
    if (course == null || !mounted) return;
    await load();
    if (!mounted) return;
    final id = course['id']?.toString();
    if (id != null) context.push('/content/course/$id/manage');
  }

  @override
  Widget build(BuildContext context) {
    final admin = isAdmin(ref.watch(sessionProvider).role);
    final tabBar = TabBar(
      controller: tabs,
      isScrollable: true,
      tabs: const [
        Tab(text: 'Subjects'),
        Tab(text: 'Courses'),
        Tab(text: 'Chapters'),
        Tab(text: 'Video Library'),
        Tab(text: 'Student Purchases'),
        Tab(text: 'Course Analytics'),
      ],
    );
    final body = ColoredBox(
      color: const Color(0xFFF8FAFC),
      child: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: error!)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Material(
                      color: Colors.white,
                      elevation: 0,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                        child: Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            _StatChip(label: 'Total Subjects', value: '${stats['subjects'] ?? subjects.length}', color: const Color(0xFF1D4ED8)),
                            _StatChip(label: 'Total Courses', value: '${stats['courses'] ?? courses.length}', color: const Color(0xFF0F766E)),
                            _StatChip(label: 'Total Videos', value: '${stats['videos'] ?? 0}', color: const Color(0xFF7C3AED)),
                            _StatChip(label: 'Enrolled Students', value: '${stats['enrolledStudents'] ?? 0}', color: const Color(0xFFC2410C)),
                            if ((stats['pendingApprovals'] as num?)?.toInt() != 0)
                              _StatChip(label: 'Pending approval', value: '${stats['pendingApprovals']}', color: const Color(0xFFB45309)),
                          ],
                        ),
                      ),
                    ),
                    if (widget.embedded || CoachingHeaderScope.maybeOf(context) != null)
                      Material(color: Colors.white, child: tabBar),
                    Expanded(
                      child: TabBarView(
                        controller: tabs,
                        children: [
                          _SubjectsTab(subjects: subjects, courses: courses, admin: admin, onCreateSubject: () async {
                            await showCreateCatalogSubjectDialog(context, ref, onSaved: load);
                          }, onRefresh: load),
                          _CoursesTab(courses: courses, onRefresh: load, admin: admin),
                          _ChaptersTab(courses: courses, details: details, onRefresh: load),
                          _VideoLibraryTab(courses: courses, details: details),
                          _PurchasesTab(purchases: purchases),
                          _AnalyticsTab(courses: courses, stats: stats),
                        ],
                      ),
                    ),
                  ],
                ),
    );
    if (widget.embedded) return body;
    if (CoachingHeaderScope.maybeOf(context) != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: FilledButton.tonalIcon(
                onPressed: _createCourse,
                icon: const Icon(Icons.add, size: 20),
                label: const Text('Create Course'),
              ),
            ),
          ),
          Expanded(child: body),
        ],
      );
    }
    return Scaffold(
      appBar: fairylandAppBar(
        context,
        title: 'Content & Video Management',
        actions: [
          FilledButton.tonalIcon(
            onPressed: _createCourse,
            icon: const Icon(Icons.add, size: 20),
            label: const Text('Create Course'),
          ),
          const SizedBox(width: 8),
        ],
        bottom: tabBar,
      ),
      body: body,
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 160,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFE2E8F0))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: color)),
          Text(label, style: const TextStyle(color: Color(0xFF64748B), fontSize: 12)),
        ],
      ),
    );
  }
}

class _SubjectsTab extends StatelessWidget {
  const _SubjectsTab({
    required this.subjects,
    required this.courses,
    required this.admin,
    required this.onCreateSubject,
    required this.onRefresh,
  });

  final List<Map<String, dynamic>> subjects;
  final List<Map<String, dynamic>> courses;
  final bool admin;
  final VoidCallback onCreateSubject;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (admin)
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.tonalIcon(onPressed: onCreateSubject, icon: const Icon(Icons.add), label: const Text('Create subject')),
            ),
          const SizedBox(height: 12),
          CoachRecordTable(
            rows: subjects,
            minWidth: 860,
            empty: 'No subjects match these filters',
            valueFor: (subject, field) {
              final subjectCourses = courses.where((course) => course['catalogSubjectId']?.toString() == subject['id']?.toString()).toList();
              switch (field) {
                case 'title':
                  return subject['title']?.toString() ?? '';
                case 'courses':
                  return '${subjectCourses.length}';
                case 'videos':
                  return '${subjectCourses.fold<int>(0, (total, course) => total + ((course['videoCount'] as num?)?.toInt() ?? 0))}';
                case 'status':
                  return subject['published'] == true ? 'Published' : 'Hidden';
                default:
                  return '';
              }
            },
            columns: const [
              CoachTableColumn(label: 'Subject', field: 'title', flex: 3),
              CoachTableColumn(label: 'Courses', field: 'courses', flex: 1),
              CoachTableColumn(label: 'Videos', field: 'videos', flex: 1),
              CoachTableColumn(label: 'Status', field: 'status', flex: 2),
            ],
          ),
        ],
      ),
    );
  }
}

class _CoursesTab extends ConsumerWidget {
  const _CoursesTab({required this.courses, required this.onRefresh, required this.admin});
  final List<Map<String, dynamic>> courses;
  final Future<void> Function() onRefresh;
  final bool admin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          CoachRecordTable(
            rows: courses,
            minWidth: 900,
            empty: 'No courses match these filters',
            onRowTap: (course) => context.push('/content/course/${course['id']}/manage'),
            valueFor: (course, field) {
              switch (field) {
                case 'title':
                  return course['title']?.toString() ?? '';
                case 'subject':
                  return course['catalogSubjectTitle']?.toString() ?? '';
                case 'videos':
                  return '${course['videoCount'] ?? 0}';
                case 'status':
                  return course['approvalStatus']?.toString() ?? '';
                default:
                  return '';
              }
            },
            columns: const [
              CoachTableColumn(label: 'Course', field: 'title', flex: 3),
              CoachTableColumn(label: 'Subject', field: 'subject', flex: 3),
              CoachTableColumn(label: 'Videos', field: 'videos', flex: 1),
              CoachTableColumn(label: 'Status', field: 'status', flex: 2),
            ],
            actions: admin
                ? (course) => course['approvalStatus'] == 'PENDING'
                    ? TextButton(
                        onPressed: () async {
                          try {
                            await ref.read(apiProvider).approveCatalogCourse(course['id'].toString());
                            await onRefresh();
                          } catch (err) {
                            if (context.mounted) showMessage(context, errorText(err));
                          }
                        },
                        child: const Text('Approve'),
                      )
                    : const SizedBox.shrink()
                : null,
          ),
        ],
      ),
    );
  }
}

class _ChaptersTab extends StatelessWidget {
  const _ChaptersTab({required this.courses, required this.details, required this.onRefresh});
  final List<Map<String, dynamic>> courses;
  final Map<String, Map<String, dynamic>> details;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          CoachRecordTable(
            rows: [
              for (final course in courses)
                for (final chapter in catalogChapters(details[course['id']?.toString()] ?? {}))
                  {
                    ...chapter,
                    'courseId': course['id'],
                    'courseTitle': course['title'],
                  },
            ],
            minWidth: 860,
            empty: 'No chapters match these filters',
            onRowTap: (chapter) => context.push('/content/course/${chapter['courseId']}/manage'),
            valueFor: (chapter, field) {
              switch (field) {
                case 'title':
                  return chapter['title']?.toString() ?? '';
                case 'course':
                  return chapter['courseTitle']?.toString() ?? '';
                case 'videos':
                  return '${chapter['videoCount'] ?? 0}';
                default:
                  return '';
              }
            },
            columns: const [
              CoachTableColumn(label: 'Chapter', field: 'title', flex: 3),
              CoachTableColumn(label: 'Course', field: 'course', flex: 3),
              CoachTableColumn(label: 'Videos', field: 'videos', flex: 1),
            ],
          ),
        ],
      ),
    );
  }
}

class _VideoLibraryTab extends StatelessWidget {
  const _VideoLibraryTab({required this.courses, required this.details});
  final List<Map<String, dynamic>> courses;
  final Map<String, Map<String, dynamic>> details;

  @override
  Widget build(BuildContext context) {
    final lessons = <Map<String, dynamic>>[];
    for (final course in courses) {
      final detail = details[course['id']?.toString()];
      if (detail == null) continue;
      for (final chapter in catalogChapters(detail)) {
        for (final lesson in catalogLessonsOf(chapter)) {
          lessons.add({...lesson, 'courseTitle': course['title'], 'chapterTitle': chapter['title']});
        }
      }
      for (final lesson in catalogLooseLessons(detail)) {
        lessons.add({...lesson, 'courseTitle': course['title'], 'chapterTitle': 'Ungrouped'});
      }
    }
    if (lessons.isEmpty) return const EmptyView(title: 'No videos yet');
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        CoachRecordTable(
          rows: lessons,
          minWidth: 980,
          empty: 'No videos match these filters',
          onRowTap: (lesson) => context.push('/content/lesson/${lesson['id']}', extra: lesson['title']),
          valueFor: (lesson, field) {
            switch (field) {
              case 'title':
                return lesson['title']?.toString() ?? '';
              case 'course':
                return lesson['courseTitle']?.toString() ?? '';
              case 'chapter':
                return lesson['chapterTitle']?.toString() ?? '';
              case 'status':
                return lesson['status']?.toString() ?? '';
              case 'duration':
                return catalogDuration(lesson['durationSeconds']);
              default:
                return '';
            }
          },
          columns: const [
            CoachTableColumn(label: 'Video', field: 'title', flex: 3),
            CoachTableColumn(label: 'Course', field: 'course', flex: 3),
            CoachTableColumn(label: 'Chapter', field: 'chapter', flex: 2),
            CoachTableColumn(label: 'Status', field: 'status', flex: 2),
            CoachTableColumn(label: 'Duration', field: 'duration', flex: 2),
          ],
        ),
      ],
    );
  }
}

class _PurchasesTab extends StatelessWidget {
  const _PurchasesTab({required this.purchases});
  final List<Map<String, dynamic>> purchases;

  @override
  Widget build(BuildContext context) {
    if (purchases.isEmpty) return const EmptyView(title: 'No student purchases yet');
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        CoachRecordTable(
          rows: purchases,
          minWidth: 900,
          empty: 'No purchases match these filters',
          valueFor: (row, field) {
            switch (field) {
              case 'course':
                return row['courseTitle']?.toString() ?? '';
              case 'student':
                return row['studentName']?.toString() ?? row['studentId']?.toString() ?? '';
              case 'status':
                return row['status']?.toString() ?? 'ACTIVE';
              case 'expires':
                return row['expiresAt'] == null ? '' : formatWhen(row['expiresAt']);
              default:
                return '';
            }
          },
          columns: const [
            CoachTableColumn(label: 'Course', field: 'course', flex: 3),
            CoachTableColumn(label: 'Student', field: 'student', flex: 3),
            CoachTableColumn(label: 'Status', field: 'status', flex: 2),
            CoachTableColumn(label: 'Expires', field: 'expires', flex: 3),
          ],
        ),
      ],
    );
  }
}

class _AnalyticsTab extends StatelessWidget {
  const _AnalyticsTab({required this.courses, required this.stats});
  final List<Map<String, dynamic>> courses;
  final Map<String, dynamic> stats;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Catalog overview', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text('${stats['videos'] ?? 0} videos across ${stats['courses'] ?? courses.length} courses. ${stats['enrolledStudents'] ?? 0} enrollments.'),
        const SizedBox(height: 16),
        CoachRecordTable(
          rows: courses,
          minWidth: 900,
          empty: 'No courses match these filters',
          valueFor: (course, field) {
            switch (field) {
              case 'title':
                return course['title']?.toString() ?? '';
              case 'videos':
                return '${course['videoCount'] ?? 0}';
              case 'duration':
                return catalogDuration(course['durationSeconds']);
              case 'price':
                return course['free'] == true ? 'Free' : money(course['priceInr']);
              case 'status':
                return course['published'] == true ? 'Live' : 'Hidden';
              default:
                return '';
            }
          },
          columns: const [
            CoachTableColumn(label: 'Course', field: 'title', flex: 3),
            CoachTableColumn(label: 'Videos', field: 'videos', flex: 1),
            CoachTableColumn(label: 'Duration', field: 'duration', flex: 2),
            CoachTableColumn(label: 'Price', field: 'price', flex: 2),
            CoachTableColumn(label: 'Status', field: 'status', flex: 2),
          ],
        ),
      ],
    );
  }
}

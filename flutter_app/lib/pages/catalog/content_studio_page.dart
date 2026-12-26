import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../theme/coach_layout.dart';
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
    final body = ColoredBox(
      color: const Color(0xFFF8FAFC),
      child: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: error!)
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: CoachLayout.isPhone(context)
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text('Content & Video Management', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                                const SizedBox(height: 10),
                                FilledButton.icon(onPressed: _createCourse, icon: const Icon(Icons.add), label: const Text('Create Course')),
                              ],
                            )
                          : Row(
                              children: [
                                Expanded(
                                  child: Text('Content & Video Management', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                                ),
                                FilledButton.icon(onPressed: _createCourse, icon: const Icon(Icons.add), label: const Text('Create Course')),
                              ],
                            ),
                    ),
                    Padding(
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
                    Material(
                      color: Colors.white,
                      child: TabBar(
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
                      ),
                    ),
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
    return Scaffold(appBar: fairylandAppBar(context, title: 'Content & Videos'), body: body);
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
          for (final subject in subjects)
            _SubjectCard(
              subject: subject,
              courses: courses.where((course) => course['catalogSubjectId']?.toString() == subject['id']?.toString()).toList(),
            ),
        ],
      ),
    );
  }
}

class _SubjectCard extends StatelessWidget {
  const _SubjectCard({required this.subject, required this.courses});
  final Map<String, dynamic> subject;
  final List<Map<String, dynamic>> courses;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              decoration: const BoxDecoration(color: Color(0xFF1E3A5F), borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
              child: Row(
                children: [
                  const Icon(Icons.menu_book_outlined, color: Colors.white),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(subject['title']?.toString().toUpperCase() ?? 'SUBJECT', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                        Text(subject['description']?.toString() ?? 'Main subject available in the coaching app', style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 12)),
                      ],
                    ),
                  ),
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(subject['published'] == true ? 'Subject' : 'Hidden', style: const TextStyle(color: Color(0xFF166534), fontSize: 11)),
                    backgroundColor: const Color(0xFFDCFCE7),
                    side: BorderSide.none,
                  ),
                ],
              ),
            ),
            if (courses.isEmpty)
              const Padding(padding: EdgeInsets.all(16), child: Text('No courses in this subject yet', style: TextStyle(color: Color(0xFF64748B))))
            else
              for (final course in courses)
                ListTile(
                  leading: const Icon(Icons.folder_outlined, color: Color(0xFFD97706)),
                  title: Text(course['title']?.toString() ?? 'Course', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${course['videoCount'] ?? 0} videos · ${course['chapterCount'] ?? 0} chapters'),
                  trailing: Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text('${course['videoCount'] ?? 0} videos'),
                    side: BorderSide.none,
                  ),
                  onTap: () => context.push('/content/course/${course['id']}/manage'),
                ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Each chapter contains multiple video lessons', style: TextStyle(color: Color(0xFF15803D), fontSize: 12)),
              ),
            ),
          ],
        ),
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
          for (final course in courses)
            Card(
              child: ListTile(
                title: Text(course['title']?.toString() ?? 'Course'),
                subtitle: Text('${course['catalogSubjectTitle'] ?? ''} · ${course['videoCount'] ?? 0} videos · ${course['approvalStatus'] ?? ''}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (admin && course['approvalStatus'] == 'PENDING')
                      TextButton(
                        onPressed: () async {
                          try {
                            await ref.read(apiProvider).approveCatalogCourse(course['id'].toString());
                            await onRefresh();
                          } catch (err) {
                            if (context.mounted) showMessage(context, errorText(err));
                          }
                        },
                        child: const Text('Approve'),
                      ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
                onTap: () => context.push('/content/course/${course['id']}/manage'),
              ),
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
          for (final course in courses) ...[
            Text(course['title']?.toString() ?? 'Course', style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            for (final chapter in catalogChapters(details[course['id']?.toString()] ?? {}))
              ListTile(
                leading: const Icon(Icons.folder_outlined),
                title: Text(chapter['title']?.toString() ?? 'Chapter'),
                subtitle: Text('${chapter['videoCount'] ?? 0} videos'),
                onTap: () => context.push('/content/course/${course['id']}/manage'),
              ),
            const SizedBox(height: 12),
          ],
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
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: lessons.length,
      itemBuilder: (context, index) {
        final lesson = lessons[index];
        return Card(
          child: ListTile(
            leading: const Icon(Icons.play_circle_outline),
            title: Text(lesson['title']?.toString() ?? 'Video'),
            subtitle: Text('${lesson['courseTitle']} · ${lesson['chapterTitle']} · ${lesson['status']}'),
            trailing: Text(catalogDuration(lesson['durationSeconds'])),
            onTap: () => context.push('/content/lesson/${lesson['id']}', extra: lesson['title']),
          ),
        );
      },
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
        for (final row in purchases)
          Card(
            child: ListTile(
              title: Text(row['courseTitle']?.toString() ?? 'Course'),
              subtitle: Text('Student ${row['studentId']} · ${row['status'] ?? 'ACTIVE'}'),
              trailing: Text(row['expiresAt'] == null ? '' : formatWhen(row['expiresAt'])),
            ),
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
        for (final course in courses)
          Card(
            child: ListTile(
              title: Text(course['title']?.toString() ?? 'Course'),
              subtitle: Text('${course['videoCount'] ?? 0} videos · ${catalogDuration(course['durationSeconds'])} · ${course['free'] == true ? 'Free' : money(course['priceInr'])}'),
              trailing: Text(course['published'] == true ? 'Live' : 'Hidden'),
            ),
          ),
      ],
    );
  }
}

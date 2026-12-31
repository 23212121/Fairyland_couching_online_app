import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../live_class_clock.dart';
import '../../session.dart';
import '../../theme/student_coach_theme.dart';
import '../../widgets.dart';
import 'catalog_format.dart';
import 'student_course_cards.dart';
import 'student_course_status_tiles.dart';

class MyLearningPage extends ConsumerStatefulWidget {
  const MyLearningPage({super.key, this.embedded = false});

  final bool embedded;

  @override
  ConsumerState<MyLearningPage> createState() => _MyLearningPageState();
}

class _MyLearningPageState extends ConsumerState<MyLearningPage> {
  List<Map<String, dynamic>> courses = [];
  List<Map<String, dynamic>> assignments = [];
  Map<String, dynamic>? highlight;
  int liveNowCount = 0;
  int liveClassesToday = 0;
  int assignmentsPending = 0;
  int testsUpcoming = 0;
  String testAverageLabel = '—';
  bool loading = true;
  String? error;
  bool routeWasCurrent = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  void _reloadWhenVisible() {
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    if (!isCurrent) {
      routeWasCurrent = false;
      return;
    }
    if (!routeWasCurrent) {
      routeWasCurrent = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) load();
      });
    }
  }

  Future<void> load() async {
    setState(() {
      loading = courses.isEmpty;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      final session = ref.read(sessionProvider);
      List<Map<String, dynamic>> assigned = [];
      if (isCoachingStudent(session.role, session.studentType)) {
        try {
          assigned = await api.lmsMyLearning();
        } catch (_) {}
      }
      final rows = await api.catalogMyLearning();
      Map<String, dynamic>? firstDetail;
      if (rows.isNotEmpty && assigned.isEmpty) {
        try {
          firstDetail = await ref.read(apiProvider).catalogCourse(rows.first['id'].toString());
        } catch (_) {}
      }
      var liveNow = 0;
      var liveToday = 0;
      try {
        final hub = await api.liveClassHub();
        final liveRows = [
          ...(hub['live'] as List? ?? []),
          ...(hub['upcoming'] as List? ?? []),
          ...(hub['completed'] as List? ?? []),
        ].whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
        liveNow = liveRows.where(liveClassIsLiveNow).length;
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        liveToday = liveRows.where((item) {
          final start = parseLiveInstant(item['startAt']);
          if (start == null) return false;
          return DateTime(start.year, start.month, start.day) == today;
        }).length;
      } catch (_) {}
      var pending = assigned.length;
      try {
        final assignmentHome = await api.coachingAssignmentHome();
        pending = (assignmentHome['summary'] is Map)
            ? ((assignmentHome['summary'] as Map)['pending'] as num?)?.toInt() ?? pending
            : pending;
      } catch (_) {}
      var upcomingTests = 0;
      var scored = 0;
      var scoreSum = 0.0;
      try {
        for (final test in await api.tests()) {
          final status = test['status']?.toString();
          if (status != 'PUBLISHED' && status != 'OPEN') continue;
          final myStatus = test['myStatus']?.toString();
          final end = DateTime.tryParse(test['endAt']?.toString() ?? '')?.toLocal();
          if (myStatus != 'SUBMITTED' && myStatus != 'EVALUATED' && (end == null || end.isAfter(DateTime.now()))) {
            upcomingTests++;
          }
          final total = (test['totalMarks'] as num?)?.toDouble() ?? (test['total'] as num?)?.toDouble() ?? 0;
          final score = (test['myScore'] as num?)?.toDouble() ?? (test['score'] as num?)?.toDouble();
          if ((myStatus == 'SUBMITTED' || myStatus == 'EVALUATED') && score != null && total > 0) {
            scored++;
            scoreSum += (score / total) * 100;
          }
        }
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        assignments = assigned;
        courses = rows;
        highlight = firstDetail;
        liveNowCount = liveNow;
        liveClassesToday = liveToday;
        assignmentsPending = pending;
        testsUpcoming = upcomingTests;
        testAverageLabel = scored == 0 ? '—' : '${(scoreSum / scored).round()}%';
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
    _reloadWhenVisible();
    final body = ColoredBox(
      color: StudentCoachColors.pageBg,
      child: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: error!)
              : RefreshIndicator(
                  onRefresh: load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: CoachLayout.pagePadding(context),
                    children: [
                      Text('My Courses', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      const Text('Courses you have purchased', style: TextStyle(color: Color(0xFF64748B))),
                      const SizedBox(height: 12),
                      StudentCourseStatusTiles(
                        liveNow: liveNowCount > 0,
                        liveClassValue: liveNowCount > 0 ? 'Live' : '$liveClassesToday',
                        liveClassLabel: liveNowCount > 0 ? 'Live class now' : 'Live Classes',
                        assignmentValue: '$assignmentsPending',
                        testValue: testsUpcoming > 0 ? '$testsUpcoming' : testAverageLabel,
                        coursePercent: averageCoursePercent(courses),
                        onLiveClasses: () => context.go('/home?tab=classes'),
                        onAssignments: () => context.push('/coaching/assignments'),
                        onTests: () => context.push('/tests'),
                        onCoursePercent: () {},
                      ),
                      const SizedBox(height: 16),
                      if (courses.isNotEmpty)
                        CourseGrid(
                          children: [
                            for (final course in courses) PurchasedCourseCard(course: course),
                          ],
                        ),
                      if (assignments.isNotEmpty) ...[
                        Text('Assigned learning', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        for (final assignment in assignments) ...[
                          Text(assignment['title']?.toString() ?? 'Assignment', style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text(assignment['planTitle']?.toString() ?? '', style: TextStyle(color: Colors.grey.shade700)),
                          const SizedBox(height: 8),
                          for (final row in (assignment['items'] as List? ?? []))
                            if (row is Map && row['content'] != null)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.play_circle_outline),
                                title: Text(row['item']?['title']?.toString() ?? row['content']?['title']?.toString() ?? 'Video'),
                                subtitle: Text('${row['completionPercent'] ?? 0}% complete'),
                                trailing: FilledButton.tonal(
                                  onPressed: () {
                                    final id = row['content']?['id']?.toString();
                                    if (id == null) return;
                                    context.push(
                                      '/lms/play/$id',
                                      extra: row['content']?['title']?.toString(),
                                    );
                                  },
                                  child: const Text('Play'),
                                ),
                              ),
                          const Divider(height: 24),
                        ],
                      ],
                      if (assignments.isEmpty && courses.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 48),
                          child: Text(
                            'No purchased courses yet. Open Explore Courses to buy a course.',
                            textAlign: TextAlign.center,
                          ),
                        )
                      else if (courses.isNotEmpty) ...[
                        if (highlight != null && highlight!['continueLessonId'] != null) ...[
                          const SizedBox(height: 8),
                          Text('Continue Watching', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 8),
                          Material(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            child: CoachLayout.isPhone(context)
                                ? ListTile(
                                    leading: const CircleAvatar(child: Icon(Icons.play_arrow)),
                                    title: Text(highlight!['continueLessonTitle']?.toString() ?? 'Resume'),
                                    subtitle: TextButton(
                                      onPressed: () async {
                                        await context.push('/content/lesson/${highlight!['continueLessonId']}', extra: highlight!['continueLessonTitle']);
                                        if (mounted) await load();
                                      },
                                      child: const Text('Resume'),
                                    ),
                                  )
                                : ListTile(
                                    leading: const CircleAvatar(child: Icon(Icons.play_arrow)),
                                    title: Text(highlight!['continueLessonTitle']?.toString() ?? 'Resume'),
                                    trailing: FilledButton.tonal(
                                      onPressed: () async {
                                        await context.push('/content/lesson/${highlight!['continueLessonId']}', extra: highlight!['continueLessonTitle']);
                                        if (mounted) await load();
                                      },
                                      child: const Text('Resume'),
                                    ),
                                  ),
                          ),
                        ],
                        if (highlight != null) ...[
                          const SizedBox(height: 16),
                          Text('Course Chapters', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 8),
                          for (final chapter in catalogChapters(highlight!))
                            Material(
                              color: Colors.white,
                              child: ListTile(
                                leading: const Icon(Icons.folder_outlined),
                                title: Text(chapter['title']?.toString() ?? 'Chapter'),
                                subtitle: Text('${chapter['videoCount'] ?? 0} videos'),
                                trailing: Text(_chapterProgress(chapter)),
                                onTap: () async {
                                  await context.push('/content/course/${catalogCard(highlight!)['id']}');
                                  if (mounted) await load();
                                },
                              ),
                            ),
                        ],
                      ],
                    ],
                  ),
                ),
    );
    if (widget.embedded) return body;
    return Scaffold(appBar: fairylandAppBar(context, title: 'My Courses'), body: body);
  }

  String _chapterProgress(Map<String, dynamic> chapter) {
    final lessons = catalogLessonsOf(chapter);
    if (lessons.isEmpty) return '0/0';
    final done = lessons.where((lesson) => lesson['completed'] == true).length;
    return '$done/${lessons.length}';
  }
}

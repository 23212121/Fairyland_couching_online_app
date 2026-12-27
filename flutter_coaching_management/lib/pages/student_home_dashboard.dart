import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../theme/student_coach_theme.dart';
import '../widgets.dart';
import 'catalog/student_course_cards.dart';

export '../theme/student_coach_theme.dart';

class StudentHomeDashboard extends ConsumerStatefulWidget {
  const StudentHomeDashboard({super.key, required this.onLiveClasses, this.onVideos, this.onTests});

  final VoidCallback onLiveClasses;
  final VoidCallback? onVideos;
  final VoidCallback? onTests;

  @override
  ConsumerState<StudentHomeDashboard> createState() => _StudentHomeDashboardState();
}

class _StudentHomeDashboardState extends ConsumerState<StudentHomeDashboard> {
  List<Map<String, dynamic>> courses = [];
  List<Map<String, dynamic>> catalogPurchased = [];
  List<Map<String, dynamic>> catalogExplore = [];
  List<Map<String, dynamic>> purchased = [];
  List<Map<String, dynamic>> freeSubjects = [];
  List<Map<String, dynamic>> explore = [];
  List<Map<String, dynamic>> expired = [];
  List<Map<String, dynamic>> subjects = [];
  List<Map<String, dynamic>> subjectVideos = [];
  Map<String, dynamic>? highlightClass;
  Map<String, dynamic>? continueVideo;
  List<Map<String, dynamic>> openQuizzes = [];
  String? classLabel;
  List<Map<String, dynamic>> myBatches = [];
  int liveClassesToday = 0;
  int assignmentsPending = 0;
  int testsUpcoming = 0;
  int lessonsCompleted = 0;
  String testAverageLabel = '—';
  bool loading = true;
  String? error;
  final exploreSearch = TextEditingController();

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    exploreSearch.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> get _exploreVisible {
    final needle = exploreSearch.text.trim().toLowerCase();
    if (needle.isEmpty) return catalogExplore;
    return catalogExplore.where((course) {
      bool hit(dynamic value) => (value?.toString() ?? '').toLowerCase().contains(needle);
      return hit(course['title']) ||
          hit(course['catalogSubjectTitle']) ||
          hit(course['teacherName']) ||
          hit(course['description']);
    }).toList();
  }

  Future<void> load() async {
    setState(() {
      loading = courses.isEmpty;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      final enrolled = await api.myCourses();
      var catalogMine = <Map<String, dynamic>>[];
      var catalogShop = <Map<String, dynamic>>[];
      try {
        catalogMine = await api.catalogMyLearning();
      } catch (_) {}
      try {
        catalogShop = (await api.catalogExplore())
            .where((course) => course['enrolled'] != true && course['access'] != 'ACTIVE')
            .toList();
      } catch (_) {}
      var purchasedRows = <Map<String, dynamic>>[];
      var freeRows = <Map<String, dynamic>>[];
      var exploreRows = <Map<String, dynamic>>[];
      var expiredRows = <Map<String, dynamic>>[];
      try {
        final library = await api.courseLibrary();
        List<Map<String, dynamic>> group(String key) =>
            (library[key] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
        purchasedRows = group('purchased');
        freeRows = group('free');
        exploreRows = group('explore');
        expiredRows = group('expired');
      } catch (_) {
        purchasedRows = enrolled;
      }
      Map<String, dynamic> coaching = {};
      try {
        coaching = await api.coachingHome();
      } catch (_) {}
      List<Map<String, dynamic>> batchRows = [];
      try {
        batchRows = await api.myClassCatalogBatches();
      } catch (_) {}
      final classes = [
        ...await _loadLiveClasses(api),
        ..._sessionsAsClasses(coaching['sessions'] as List? ?? []),
      ];
      final tests = await api.tests();
      List<Map<String, dynamic>> videos = [];
      try {
        videos = await api.portalVideos();
      } catch (_) {}
      List<Map<String, dynamic>> quizRows = [];
      try {
        quizRows = await api.allQuizzes();
      } catch (_) {}
      final assignedSubjects = (coaching['subjects'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
      final place = [
        if ((coaching['className']?.toString().trim().isNotEmpty ?? false) == true) coaching['className'],
        if ((coaching['sectionName']?.toString().trim().isNotEmpty ?? false) == true) coaching['sectionName'],
      ].join(' · ');

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      var todayCount = 0;
      final liveNow = <Map<String, dynamic>>[];
      final upcoming = <Map<String, dynamic>>[];

      for (final item in classes) {
        final start = _parseLocal(item['startAt']);
        final end = _parseLocal(item['endAt']);
        if (start == null || end == null) continue;
        final day = DateTime(start.year, start.month, start.day);
        if (day == today && !now.isAfter(end)) todayCount++;
        if (!now.isBefore(start) && !now.isAfter(end)) {
          liveNow.add(item);
        } else if (now.isBefore(start)) {
          upcoming.add(item);
        }
      }
      liveNow.sort((a, b) => a['startAt'].toString().compareTo(b['startAt'].toString()));
      upcoming.sort((a, b) => a['startAt'].toString().compareTo(b['startAt'].toString()));

      var pending = 0;
      var assignmentPendingLoaded = false;
      try {
        final assignmentHome = await api.coachingAssignmentHome();
        pending = (assignmentHome['summary'] is Map)
            ? ((assignmentHome['summary'] as Map)['pending'] as num?)?.toInt() ?? 0
            : 0;
        assignmentPendingLoaded = true;
      } catch (_) {}
      var upcomingTests = 0;
      var scored = 0;
      var scoreSum = 0.0;
      for (final test in tests) {
        final status = test['status']?.toString();
        if (status != 'PUBLISHED' && status != 'OPEN') continue;
        final end = _parseLocal(test['endAt']);
        final myStatus = test['myStatus']?.toString();
        if (end != null && end.isAfter(now)) upcomingTests++;
        if (!assignmentPendingLoaded && myStatus != 'SUBMITTED' && myStatus != 'EVALUATED') pending++;
        final total = (test['totalMarks'] as num?)?.toDouble() ?? (test['total'] as num?)?.toDouble() ?? 0;
        final score = (test['myScore'] as num?)?.toDouble() ?? (test['score'] as num?)?.toDouble();
        if ((myStatus == 'SUBMITTED' || myStatus == 'EVALUATED') && score != null && total > 0) {
          scored++;
          scoreSum += (score / total) * 100;
        }
      }
      for (final quiz in quizRows) {
        if (quiz['attemptStatus']?.toString() == 'SUBMITTED') {
          final total = (quiz['total'] as num?)?.toDouble() ?? 0;
          final score = (quiz['score'] as num?)?.toDouble();
          if (score != null && total > 0) {
            scored++;
            scoreSum += (score / total) * 100;
          }
        } else if (!assignmentPendingLoaded) {
          pending++;
        }
      }
      final openQuiz = quizRows.where((row) => row['attemptStatus']?.toString() != 'SUBMITTED').toList();

      Map<String, dynamic>? featured;
      if (liveNow.isNotEmpty) {
        featured = liveNow.first;
      } else if (upcoming.isNotEmpty) {
        featured = upcoming.first;
      }

      if (!mounted) return;
      setState(() {
        myBatches = batchRows;
        courses = enrolled;
        catalogPurchased = [
          for (final course in catalogMine)
            if (course['enrolled'] == true || course['access'] == 'ACTIVE' || course['access'] == 'NOT_STARTED' || course['free'] == true) course,
        ];
        catalogExplore = catalogShop;
        purchased = purchasedRows;
        freeSubjects = freeRows;
        explore = exploreRows;
        expired = expiredRows;
        subjects = assignedSubjects;
        classLabel = place.isEmpty ? null : place;
        subjectVideos = [
          for (final video in videos)
            if (video['preview'] != true || video['entitled'] == true) video,
        ];
        highlightClass = featured;
        continueVideo = subjectVideos.isEmpty ? null : subjectVideos.first;
        openQuizzes = openQuiz.take(3).toList();
        liveClassesToday = todayCount;
        assignmentsPending = pending;
        testsUpcoming = upcomingTests;
        lessonsCompleted = subjectVideos.length;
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

  void _openVideos() {
    if (widget.onVideos != null) {
      widget.onVideos!();
      return;
    }
    context.push('/menu/videos');
  }

  void _openTests() {
    if (widget.onTests != null) {
      widget.onTests!();
      return;
    }
    context.push('/tests');
  }

  void _openQuizzes() {
    context.push('/menu/quiz');
  }

  static List<Map<String, dynamic>> _sessionsAsClasses(List<dynamic> raw) {
    return [
      for (final item in raw)
        _sessionRow(Map<String, dynamic>.from(item as Map)),
    ];
  }

  static Map<String, dynamic> _sessionRow(Map<String, dynamic> row) {
    return {
      ...row,
      'subjectTitle': row['subjectName'] ?? row['title'],
      'courseTitle': row['className'],
      'joinable': row['joinable'] == true,
    };
  }

  static Future<List<Map<String, dynamic>>> _loadLiveClasses(Api api) async {
    final courses = await api.myCourses();
    if (courses.isEmpty) return [];
    final details = await Future.wait(courses.map((course) => api.course(course['id'].toString())));
    final found = <Map<String, dynamic>>[];
    for (final course in details) {
      final subjects = (course['subjects'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
      final lists = await Future.wait(subjects.map((subject) => api.classes(subject['id'].toString())));
      for (var i = 0; i < subjects.length; i++) {
        for (final item in lists[i]) {
          found.add({
            ...Map<String, dynamic>.from(item),
            'courseTitle': course['title'],
            'subjectTitle': subjects[i]['title'],
          });
        }
      }
    }
    return found;
  }

  static DateTime? _parseLocal(dynamic value) {
    final parsed = DateTime.tryParse(value?.toString() ?? '');
    return parsed?.toLocal();
  }

  static String _timeRange(Map<String, dynamic> item) {
    final start = _parseLocal(item['startAt']);
    final end = _parseLocal(item['endAt']);
    if (start == null || end == null) return '';
    return '${_clock(start)} – ${_clock(end)}';
  }

  static String _clock(DateTime dt) {
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final minute = dt.minute.toString().padLeft(2, '0');
    final suffix = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $suffix';
  }

  static String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good Morning';
    if (h < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  bool _isLiveNow(Map<String, dynamic> item) {
    final now = DateTime.now();
    final start = _parseLocal(item['startAt']);
    final end = _parseLocal(item['endAt']);
    if (start == null || end == null) return false;
    return !now.isBefore(start) && !now.isAfter(end);
  }

  void _joinClass(Map<String, dynamic> item) {
    final title = item['title']?.toString() ?? 'Live class';
    context.push('/live/${item['id']}', extra: title);
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final name = session.fullName?.trim().isNotEmpty == true ? session.fullName!.split(' ').first : 'Student';

    if (loading && courses.isEmpty && highlightClass == null) {
      return const Center(child: CircularProgressIndicator(color: StudentCoachColors.header));
    }

    return RefreshIndicator(
      color: StudentCoachColors.header,
      onRefresh: load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: CoachLayout.pagePadding(context),
        children: [
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(error!, style: const TextStyle(color: AppColors.error)),
            ),
          _WelcomeBanner(greeting: _greeting(), name: name, classLabel: classLabel),
          const SizedBox(height: 20),
          Text('My Courses', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          const Text('Courses you have purchased', style: TextStyle(color: Color(0xFF64748B))),
          const SizedBox(height: 12),
          if (catalogPurchased.isEmpty)
            _EmptyPanel(
              message: 'No purchased courses yet. Explore courses below to buy one.',
              action: 'Explore courses',
              onAction: () => context.push('/content/explore'),
            )
          else
            CourseGrid(
              children: [
                for (final course in catalogPurchased) PurchasedCourseCard(course: course),
              ],
            ),
          const SizedBox(height: 8),
          Text('Explore Other Courses', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          const Text('Search and purchase additional courses', style: TextStyle(color: Color(0xFF64748B))),
          const SizedBox(height: 12),
          TextField(
            controller: exploreSearch,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search by course, subject, class or teacher',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderSide: BorderSide.none, borderRadius: BorderRadius.all(Radius.circular(14))),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          if (_exploreVisible.isEmpty)
            const Text('No more courses to buy right now.', style: TextStyle(color: Color(0xFF64748B)))
          else
            CourseGrid(
              children: [
                for (final course in _exploreVisible) ExploreCourseCard(course: course),
              ],
            ),
          if (_exploreVisible.length > CoachLayout.courseColumns(context) * 2)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => context.push('/content/explore'),
                child: const Text('See all courses'),
              ),
            ),
          if (myBatches.isNotEmpty) ...[
            const SizedBox(height: 16),
            _MyBatchesStrip(batches: myBatches),
          ],
          const SizedBox(height: 16),
          GridView.count(
            crossAxisCount: CoachLayout.statColumns(context),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: CoachLayout.statAspect(context),
            children: [
              _StatTile(
                icon: Icons.menu_book_outlined,
                iconBg: StudentCoachColors.courseBlue,
                value: '${purchased.isNotEmpty ? purchased.length : courses.length}',
                label: 'My Courses',
                onTap: _openVideos,
              ),
              _StatTile(
                icon: Icons.play_circle_outline,
                iconBg: StudentCoachColors.statLive,
                value: '$lessonsCompleted',
                label: 'Lessons',
                onTap: _openVideos,
              ),
              _StatTile(
                icon: Icons.insights_outlined,
                iconBg: StudentCoachColors.statTests,
                value: testAverageLabel,
                label: 'Test Average',
                onTap: _openTests,
              ),
              _StatTile(
                icon: Icons.videocam_outlined,
                iconBg: StudentCoachColors.join,
                value: '$liveClassesToday',
                label: 'Upcoming Classes',
                onTap: widget.onLiveClasses,
              ),
            ],
          ),
          if (continueVideo != null) ...[
            const SizedBox(height: 24),
            _SectionHeader(title: 'Continue Learning', onViewAll: _openVideos),
            const SizedBox(height: 12),
            Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: CircleAvatar(
                  backgroundColor: StudentCoachColors.header.withValues(alpha: 0.12),
                  child: const Icon(Icons.play_arrow, color: StudentCoachColors.header),
                ),
                title: Text(continueVideo!['title']?.toString() ?? 'Lesson', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(continueVideo!['subjectName']?.toString() ?? continueVideo!['subtitle']?.toString() ?? 'Pick up where you left off'),
                trailing: const Icon(Icons.chevron_right),
                onTap: _openVideos,
              ),
            ),
          ],
          if (openQuizzes.isNotEmpty) ...[
            const SizedBox(height: 24),
            _SectionHeader(title: 'Quizzes to play', onViewAll: _openQuizzes),
            const SizedBox(height: 12),
            for (final quiz in openQuizzes)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: StudentCoachColors.statTests.withValues(alpha: 0.14),
                      child: const Icon(Icons.quiz_outlined, color: StudentCoachColors.statTests),
                    ),
                    title: Text(quiz['title']?.toString() ?? 'Quiz'),
                    subtitle: Text(quiz['subjectTitle']?.toString() ?? quiz['courseTitle']?.toString() ?? ''),
                    trailing: TextButton(
                      onPressed: () {
                        final id = quiz['id']?.toString();
                        if (id != null) context.push('/quiz/$id');
                      },
                      child: const Text('Start'),
                    ),
                    onTap: () {
                      final id = quiz['id']?.toString();
                      if (id != null) context.push('/quiz/$id');
                    },
                  ),
                ),
              ),
          ],
          const SizedBox(height: 24),
          _SubjectLibraryBlock(
            purchased: purchased,
            freeSubjects: freeSubjects,
            explore: explore,
            expired: expired,
          ),
          const SizedBox(height: 24),
          _SectionHeader(
            title: 'Upcoming Live Classes',
            onViewAll: widget.onLiveClasses,
          ),
          const SizedBox(height: 12),
          if (highlightClass != null)
            _LiveClassCard(
              item: highlightClass!,
              isLive: _isLiveNow(highlightClass!),
              timeLabel: _timeRange(highlightClass!),
              onJoin: () => _joinClass(highlightClass!),
            )
          else
            _EmptyPanel(
              message: 'No live or upcoming classes',
              action: 'Browse classes',
              onAction: widget.onLiveClasses,
            ),
          const SizedBox(height: 24),
          _SectionHeader(
            title: 'Videos for your subjects',
            onViewAll: _openVideos,
          ),
          const SizedBox(height: 12),
          if (subjectVideos.isEmpty)
            _EmptyPanel(
              message: 'No videos for your assigned subjects yet',
              action: 'Open videos',
              onAction: _openVideos,
            )
          else
            Column(
              children: [
                for (final row in subjectVideos.take(4))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: StudentCoachColors.header.withValues(alpha: 0.1),
                          child: const Icon(Icons.play_circle_outline, color: StudentCoachColors.header),
                        ),
                        title: Text(row['title']?.toString() ?? 'Video'),
                        subtitle: Text(row['subjectName']?.toString() ?? row['subtitle']?.toString() ?? ''),
                        onTap: _openVideos,
                      ),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 24),
          if (subjects.isNotEmpty) ...[
            _SectionHeader(title: classLabel == null ? 'My Subjects' : 'My Subjects · $classLabel', onViewAll: _openVideos),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final subject in subjects)
                  ActionChip(
                    avatar: const Icon(Icons.menu_book_outlined, size: 18),
                    label: Text(subject['name']?.toString() ?? 'Subject'),
                    onPressed: _openVideos,
                  ),
              ],
            ),
            const SizedBox(height: 24),
          ],
          _SectionHeader(
            title: 'My Courses',
            onViewAll: courses.isEmpty
                ? null
                : () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => _StudentCoursesListPage(courses: courses),
                      ),
                    );
                  },
          ),
          const SizedBox(height: 12),
          if (courses.isEmpty)
            _EmptyPanel(
              message: subjects.isEmpty
                  ? 'No class or course assigned yet'
                  : 'Your class subjects are listed above. Course packs show here if you enroll.',
              action: 'Open videos',
              onAction: _openVideos,
            )
          else
            SizedBox(
              height: 168,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: courses.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, index) => _CourseStripCard(
                  course: courses[index],
                  palette: _coursePalette(index),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static _CoursePalette _coursePalette(int index) {
    const palettes = [
      _CoursePalette(StudentCoachColors.courseBlue, Icons.calculate_outlined),
      _CoursePalette(StudentCoachColors.courseTeal, Icons.science_outlined),
      _CoursePalette(StudentCoachColors.courseOrange, Icons.menu_book_outlined),
    ];
    return palettes[index % palettes.length];
  }
}

class _CoursePalette {
  const _CoursePalette(this.color, this.icon);
  final Color color;
  final IconData icon;
}

class _WelcomeBanner extends StatelessWidget {
  const _WelcomeBanner({required this.greeting, required this.name, this.classLabel});

  final String greeting;
  final String name;
  final String? classLabel;

  @override
  Widget build(BuildContext context) {
    final phone = CoachLayout.isPhone(context);
    return Container(
      padding: EdgeInsets.fromLTRB(phone ? 14 : 18, phone ? 14 : 18, phone ? 14 : 12, phone ? 14 : 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          colors: [Color(0xFFEEF2FF), Color(0xFFF8FAFF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: const Color(0xFFE0E7FF)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$greeting, $name',
                  style: (phone ? Theme.of(context).textTheme.titleMedium : Theme.of(context).textTheme.titleLarge)?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF1E1B4B),
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  classLabel == null || classLabel!.isEmpty
                      ? "Let's continue your learning journey."
                      : 'Class $classLabel — videos, live classes, quizzes, and tests for your subjects.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: const Color(0xFF64748B), height: 1.35),
                ),
              ],
            ),
          ),
          if (!phone) ...[
            const SizedBox(width: 8),
            const SizedBox(
              width: 108,
              child: FairylandLogo(height: 56),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.iconBg,
    required this.value,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final String value;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [StudentCoachColors.cardShadow],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.white,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: iconBg.withValues(alpha: 0.15), shape: BoxShape.circle),
                  child: Icon(icon, color: iconBg, size: 22),
                ),
                const SizedBox(height: 8),
                FittedBox(
                  child: Text(value, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(color: const Color(0xFF64748B), height: 1.2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.onViewAll});

  final String title;
  final VoidCallback? onViewAll;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
        ),
        if (onViewAll != null)
          TextButton(
            onPressed: onViewAll,
            style: TextButton.styleFrom(foregroundColor: StudentCoachColors.link, padding: const EdgeInsets.symmetric(horizontal: 8)),
            child: const Text('View All'),
          ),
      ],
    );
  }
}

class _LiveClassCard extends StatelessWidget {
  const _LiveClassCard({
    required this.item,
    required this.isLive,
    required this.timeLabel,
    required this.onJoin,
  });

  final Map<String, dynamic> item;
  final bool isLive;
  final String timeLabel;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final subject = item['subjectTitle']?.toString() ?? 'Subject';
    final topic = item['title']?.toString() ?? 'Live session';
    final hostLabel = 'Your teacher';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [StudentCoachColors.cardShadow],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.white,
        child: InkWell(
          onTap: isLive ? onJoin : null,
          child: Padding(
            padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isLive)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: const Color(0xFFFEE2E2), borderRadius: BorderRadius.circular(20)),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, size: 8, color: Color(0xFFEF4444)),
                    SizedBox(width: 6),
                    Text('LIVE', style: TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.w700, fontSize: 12)),
                  ],
                ),
              ),
            if (isLive) const SizedBox(height: 10),
            Text(subject, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(topic, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: const Color(0xFF64748B))),
            const SizedBox(height: 6),
            Text(timeLabel, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: const Color(0xFF94A3B8))),
            const SizedBox(height: 14),
            Builder(
              builder: (context) {
                final stacked = CoachLayout.isPhone(context);
                final join = FilledButton(
                  onPressed: isLive ? onJoin : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: StudentCoachColors.join,
                    disabledBackgroundColor: const Color(0xFFE2E8F0),
                    foregroundColor: Colors.white,
                    disabledForegroundColor: const Color(0xFF94A3B8),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                  ),
                  child: Text(isLive ? 'Join Now' : 'Soon'),
                );
                final host = Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: StudentCoachColors.header.withValues(alpha: 0.12),
                      child: const Icon(Icons.person_outline, size: 20, color: StudentCoachColors.header),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        hostLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                );
                if (stacked) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      host,
                      const SizedBox(height: 12),
                      join,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: host),
                    join,
                  ],
                );
              },
            ),
          ],
        ),
      ),
    ),
      ),
    );
  }
}

class _CourseStripCard extends StatelessWidget {
  const _CourseStripCard({required this.course, required this.palette});

  final Map<String, dynamic> course;
  final _CoursePalette palette;

  @override
  Widget build(BuildContext context) {
    final title = course['title']?.toString() ?? 'Course';
    final subtitle = course['gradeLabel']?.toString() ?? course['access']?.toString() ?? 'Enrolled';

    return Material(
      color: palette.color,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/course/${course['id']}'),
        child: SizedBox(
          width: 132,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(12)),
                  child: Icon(palette.icon, color: Colors.white, size: 26),
                ),
                const Spacer(),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15, height: 1.2),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SubjectLibraryBlock extends StatelessWidget {
  const _SubjectLibraryBlock({
    required this.purchased,
    required this.freeSubjects,
    required this.explore,
    required this.expired,
  });

  final List<Map<String, dynamic>> purchased;
  final List<Map<String, dynamic>> freeSubjects;
  final List<Map<String, dynamic>> explore;
  final List<Map<String, dynamic>> expired;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _libraryGroup(
          context,
          title: 'My Purchased Subjects',
          badge: purchased.isEmpty ? null : '${purchased.length} Active',
          empty: 'No paid subjects yet',
          items: purchased,
          actionLabel: 'Continue Learning',
        ),
        const SizedBox(height: 20),
        _libraryGroup(context, title: 'Free Subjects', empty: 'No free subjects published', items: freeSubjects, actionLabel: 'Open'),
        const SizedBox(height: 20),
        _libraryGroup(context, title: 'Explore More Subjects', empty: 'No more subjects to buy', items: explore, actionLabel: 'Purchase'),
        if (expired.isNotEmpty) ...[
          const SizedBox(height: 20),
          _libraryGroup(context, title: 'Expired', empty: '', items: expired, actionLabel: 'Renew'),
        ],
      ],
    );
  }

  Widget _libraryGroup(
    BuildContext context, {
    required String title,
    String? badge,
    required String empty,
    required List<Map<String, dynamic>> items,
    required String actionLabel,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)))),
            if (badge != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(20)),
                child: Text(badge, style: const TextStyle(color: Color(0xFF15803D), fontWeight: FontWeight.w700, fontSize: 12)),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          Text(empty, style: const TextStyle(color: Color(0xFF64748B)))
        else
          Column(
            children: [
              for (final course in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => context.push('/course/${course['id']}'),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: const Color(0xFFEFF6FF),
                              child: Icon(course['free'] == true ? Icons.lock_open : Icons.menu_book_outlined, color: const Color(0xFF2563EB)),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(course['title']?.toString() ?? 'Subject', style: const TextStyle(fontWeight: FontWeight.w800)),
                                  const SizedBox(height: 4),
                                  Text(
                                    course['free'] == true
                                        ? 'Free · Unlimited access while published'
                                        : course['daysLeft'] != null
                                            ? 'Active · ${course['daysLeft']} days left'
                                            : accessLabel(course['access']?.toString()),
                                    style: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
                                  ),
                                  if (course['free'] != true && course['access'] == 'NOT_ENROLLED')
                                    Text('${money(course['priceInr'])} · ${course['validityDays'] ?? ''} days', style: const TextStyle(color: Color(0xFF334155), fontSize: 12)),
                                ],
                              ),
                            ),
                            Text(actionLabel, style: const TextStyle(color: Color(0xFF2563EB), fontWeight: FontWeight.w700, fontSize: 12)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({required this.message, required this.action, required this.onAction});

  final String message;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF64748B))),
          const SizedBox(height: 10),
          TextButton(onPressed: onAction, child: Text(action)),
        ],
      ),
    );
  }
}

class _MyBatchesStrip extends StatelessWidget {
  const _MyBatchesStrip({required this.batches});

  final List<Map<String, dynamic>> batches;

  String _label(Map<String, dynamic> b) {
    final d = b['displayName']?.toString();
    if (d != null && d.isNotEmpty) return d;
    return b['name']?.toString() ?? 'Batch';
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFFE2E8F0))),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.groups_outlined, color: StudentCoachColors.header),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('My batches (${batches.length})', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                ),
                TextButton(onPressed: () => context.push('/coaching/batches'), child: const Text('View all')),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 108,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: batches.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, i) {
                  final b = batches[i];
                  final schedule = [
                    b['scheduleSummary'],
                    b['scheduleDays'],
                  ].whereType<String>().where((s) => s.isNotEmpty).join(' · ');
                  return Container(
                    width: 220,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_label(b), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text(b['className']?.toString() ?? '', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                        if (schedule.isNotEmpty)
                          Text(schedule, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                        const Spacer(),
                        Text('${b['subjectCount'] ?? 0} subjects', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: StudentCoachColors.header)),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StudentCoursesListPage extends StatelessWidget {
  const _StudentCoursesListPage({required this.courses});

  final List<Map<String, dynamic>> courses;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Courses'),
        backgroundColor: StudentCoachColors.header,
        foregroundColor: Colors.white,
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: courses.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final course = courses[index];
          return Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              title: Text(course['title']?.toString() ?? 'Course'),
              subtitle: Text(accessLabel(course['access']?.toString())),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.pop(context);
                context.push('/course/${course['id']}');
              },
            ),
          );
        },
      ),
    );
  }
}

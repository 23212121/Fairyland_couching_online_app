import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../theme/student_coach_theme.dart';
import '../../widgets.dart';
import 'catalog_format.dart';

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
      final api = ref.read(apiProvider);
      final session = ref.read(sessionProvider);
      List<Map<String, dynamic>> assigned = [];
      if (isCoachingStudent(session.role, session.studentType)) {
        try {
          assigned = await api.lmsMyLearning();
        } catch (_) {}
      }
      final coachStudent = isCoachingStudent(session.role, session.studentType);
      final rows = coachStudent
          ? <Map<String, dynamic>>[]
          : await api.catalogMyLearning();
      Map<String, dynamic>? firstDetail;
      if (rows.isNotEmpty && assigned.isEmpty) {
        try {
          firstDetail = await ref.read(apiProvider).catalogCourse(rows.first['id'].toString());
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        assignments = assigned;
        courses = assigned.isEmpty ? rows : [];
        highlight = firstDetail;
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
    final body = ColoredBox(
      color: StudentCoachColors.pageBg,
      child: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: error!)
              : RefreshIndicator(
                  onRefresh: load,
                  child: ListView(
                    padding: CoachLayout.pagePadding(context),
                    children: [
                      Text('My Learning', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 12),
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
                            'No published assignments yet. After payment, your coach publishes a learning plan here — raw uploads do not appear automatically.',
                            textAlign: TextAlign.center,
                          ),
                        )
                      else if (courses.isNotEmpty) ...[
                        for (final course in courses) _LearningHeader(course: course, detail: course['id'] == highlight?['card']?['id'] ? highlight : null),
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
                                      onPressed: () => context.push('/content/lesson/${highlight!['continueLessonId']}', extra: highlight!['continueLessonTitle']),
                                      child: const Text('Resume'),
                                    ),
                                  )
                                : ListTile(
                                    leading: const CircleAvatar(child: Icon(Icons.play_arrow)),
                                    title: Text(highlight!['continueLessonTitle']?.toString() ?? 'Resume'),
                                    trailing: FilledButton.tonal(
                                      onPressed: () => context.push('/content/lesson/${highlight!['continueLessonId']}', extra: highlight!['continueLessonTitle']),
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
                                onTap: () => context.push('/content/course/${catalogCard(highlight!)['id']}'),
                              ),
                            ),
                        ],
                      ],
                    ],
                  ),
                ),
    );
    if (widget.embedded) return body;
    return Scaffold(appBar: fairylandAppBar(context, title: 'My Learning'), body: body);
  }

  String _chapterProgress(Map<String, dynamic> chapter) {
    final lessons = catalogLessonsOf(chapter);
    if (lessons.isEmpty) return '0/0';
    final done = lessons.where((lesson) => lesson['completed'] == true).length;
    return '$done/${lessons.length}';
  }
}

class _LearningHeader extends StatelessWidget {
  const _LearningHeader({required this.course, this.detail});
  final Map<String, dynamic> course;
  final Map<String, dynamic>? detail;

  @override
  Widget build(BuildContext context) {
    final banner = course['bannerUrl']?.toString();
    final total = (course['videoCount'] as num?)?.toInt() ?? 0;
    final done = (detail?['completedVideos'] as num?)?.toInt() ?? 0;
    final pct = total == 0 ? 0.0 : (done / total).clamp(0, 1);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.push('/content/course/${course['id']}'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: banner == null || banner.isEmpty
                          ? Container(width: 72, height: 56, color: const Color(0xFFE2E8F0), child: const Icon(Icons.menu_book_outlined))
                          : Image.network(banner, width: 72, height: 56, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(width: 72, height: 56, color: const Color(0xFFE2E8F0))),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(child: Text(course['title']?.toString() ?? 'Course', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                              const Chip(
                                visualDensity: VisualDensity.compact,
                                label: Text('Purchased', style: TextStyle(fontSize: 11, color: Color(0xFF15803D))),
                                backgroundColor: Color(0xFFDCFCE7),
                                side: BorderSide.none,
                              ),
                            ],
                          ),
                          Text('$total total lessons', style: const TextStyle(color: Color(0xFF64748B), fontSize: 13)),
                          if (course['validityDays'] != null)
                            Text('Validity: ${course['validityDays']} days from purchase', style: const TextStyle(color: Color(0xFF64748B), fontSize: 12)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                LinearProgressIndicator(value: pct.toDouble(), minHeight: 8, borderRadius: BorderRadius.circular(8), color: const Color(0xFF22C55E), backgroundColor: const Color(0xFFE2E8F0)),
                const SizedBox(height: 6),
                Text('$done of $total videos completed · ${(pct * 100).round()}%', style: const TextStyle(color: Color(0xFF64748B), fontSize: 12)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

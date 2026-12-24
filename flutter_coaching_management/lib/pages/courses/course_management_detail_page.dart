import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../theme/coach_layout.dart';
import '../../widgets.dart';
class CourseManagementDetailPage extends ConsumerStatefulWidget {
  const CourseManagementDetailPage({super.key, required this.courseId});

  final String courseId;

  @override
  ConsumerState<CourseManagementDetailPage> createState() => _CourseManagementDetailPageState();
}

class _CourseManagementDetailPageState extends ConsumerState<CourseManagementDetailPage> {
  Map<String, dynamic>? overview;
  Map<String, dynamic>? stats;
  List<Map<String, dynamic>> teachers = [];
  List<Map<String, dynamic>> chapters = [];
  bool loading = true;
  String? error;
  final Set<String> expanded = {};

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = overview == null;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      final results = await Future.wait([
        api.courseOverview(widget.courseId),
        api.courseStatistics(widget.courseId),
        api.courseAssignedTeachers(widget.courseId),
        api.courseChapters(widget.courseId),
      ]);
      if (!mounted) return;
      setState(() {
        overview = Map<String, dynamic>.from(results[0] as Map);
        stats = Map<String, dynamic>.from(results[1] as Map);
        teachers = [for (final row in results[2] as List) Map<String, dynamic>.from(row as Map)];
        chapters = [for (final row in results[3] as List) Map<String, dynamic>.from(row as Map)];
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

  Future<void> _playLesson(String lessonId, String title) async {
    if (!mounted) return;
    await context.push('/content/lesson/$lessonId', extra: title);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: fairylandAppBar(context, title: overview?['title']?.toString() ?? 'Course details'),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: error!)
              : RefreshIndicator(
                  onRefresh: load,
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      _hero(context),
                      const SizedBox(height: 20),
                      _statsGrid(),
                      const SizedBox(height: 24),
                      _sectionTitle('Assigned teachers'),
                      const SizedBox(height: 8),
                      _teachersCard(),
                      const SizedBox(height: 24),
                      _sectionTitle('Chapters & videos'),
                      const SizedBox(height: 8),
                      _chaptersAccordion(),
                    ],
                  ),
                ),
    );
  }

  Widget _sectionTitle(String text) {
    return Text(text, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18));
  }

  Widget _hero(BuildContext context) {
    final o = overview!;
    final banner = o['bannerUrl']?.toString();
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 160,
                height: CoachLayout.courseBannerHeight,
                child: banner != null && banner.isNotEmpty
                    ? Image.network(banner, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _bannerFallback())
                    : _bannerFallback(),
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(o['title']?.toString() ?? '', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: CoachLayout.courseContentMaxHeight),
                    child: SingleChildScrollView(
                      physics: const ClampingScrollPhysics(),
                      child: Text(o['description']?.toString() ?? '', style: const TextStyle(color: Color(0xFF64748B))),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      if (o['subjectName'] != null) _meta(Icons.category_outlined, o['subjectName'].toString()),
                      if (o['batchName'] != null) _meta(Icons.layers_outlined, 'Batch: ${o['batchName']}'),
                      _meta(Icons.calendar_today_outlined, formatWhen(o['createdAt']?.toString())),
                      _meta(Icons.flag_outlined, o['status']?.toString() ?? ''),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bannerFallback() {
    return Container(color: const Color(0xFFE0E7FF), child: const Icon(Icons.ondemand_video, size: 40, color: Color(0xFF4F46E5)));
  }

  Widget _meta(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: const Color(0xFF64748B)),
        const SizedBox(width: 4),
        Text(text, style: const TextStyle(fontSize: 13, color: Color(0xFF475569))),
      ],
    );
  }

  Widget _statsGrid() {
    final s = stats!;
    final items = [
      ('Students', s['totalStudents']?.toString() ?? '0', Icons.people_outline),
      ('Teachers', s['totalTeachers']?.toString() ?? '0', Icons.person_outline),
      ('Chapters', s['totalChapters']?.toString() ?? '0', Icons.menu_book_outlined),
      ('Videos', s['totalVideos']?.toString() ?? '0', Icons.play_circle_outline),
      ('Completed views', s['completedVideoViews']?.toString() ?? '0', Icons.task_alt_outlined),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        final n = c.maxWidth > 900 ? 5 : (c.maxWidth > 500 ? 3 : 2);
        return GridView.count(
          crossAxisCount: n,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.6,
          children: [
            for (final item in items)
              Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(item.$3, color: const Color(0xFF4F46E5)),
                      const Spacer(),
                      Text(item.$2, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                      Text(item.$1, style: const TextStyle(color: Color(0xFF64748B), fontSize: 12)),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _teachersCard() {
    if (teachers.isEmpty) {
      return const Card(child: ListTile(title: Text('No teachers assigned yet')));
    }
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: Column(
        children: [
          for (var i = 0; i < teachers.length; i++)
            ListTile(
              leading: CircleAvatar(
                backgroundColor: const Color(0xFFE0E7FF),
                child: Text(
                  (teachers[i]['teacherName']?.toString() ?? 'T').substring(0, 1).toUpperCase(),
                  style: const TextStyle(color: Color(0xFF4F46E5), fontWeight: FontWeight.w700),
                ),
              ),
              title: Text(teachers[i]['teacherName']?.toString() ?? 'Teacher'),
              subtitle: Text([
                teachers[i]['subjectName'],
                teachers[i]['batchName'],
                '${teachers[i]['studentCount'] ?? 0} students',
              ].whereType<String>().where((e) => e.isNotEmpty).join(' · ')),
            ),
        ],
      ),
    );
  }

  Widget _chaptersAccordion() {
    if (chapters.isEmpty) {
      return const Card(child: ListTile(title: Text('No chapters yet'), subtitle: Text('Add chapters from Content Studio / catalog tools.')));
    }
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final chapter in chapters) _chapterTile(chapter),
        ],
      ),
    );
  }

  Widget _chapterTile(Map<String, dynamic> chapter) {
    final id = chapter['id']?.toString() ?? '';
    final open = expanded.contains(id);
    final videos = [for (final v in chapter['videos'] as List? ?? []) Map<String, dynamic>.from(v as Map)];
    return Column(
      children: [
        ListTile(
          onTap: () => setState(() {
            if (open) {
              expanded.remove(id);
            } else {
              expanded.add(id);
            }
          }),
          title: Text(chapter['title']?.toString() ?? 'Chapter', style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(chapter['description']?.toString() ?? ''),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: open ? const Color(0xFFDCFCE7) : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text('${chapter['videoCount'] ?? videos.length} Videos', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              ),
              Icon(open ? Icons.expand_less : Icons.expand_more),
            ],
          ),
        ),
        if (open)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: CoachLayout.courseContentMaxHeight),
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: Column(
                  children: [
                    for (var i = 0; i < videos.length; i++) _videoRow(videos[i], i + 1),
                  ],
                ),
              ),
            ),
          ),
        const Divider(height: 1),
      ],
    );
  }

  Widget _videoRow(Map<String, dynamic> video, int seq) {
    final duration = video['durationSeconds'];
    final durLabel = duration is int ? formatDurationSeconds(duration) : '';
    final status = video['status']?.toString() ?? 'DRAFT';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 72,
          height: 48,
          child: video['thumbnailUrl'] != null
              ? Image.network(video['thumbnailUrl'].toString(), fit: BoxFit.cover, errorBuilder: (_, __, ___) => _videoThumb())
              : _videoThumb(),
        ),
      ),
      title: Text('Video $seq – ${video['title']}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
      subtitle: Text([durLabel, status].where((e) => e.isNotEmpty).join(' · ')),
      trailing: IconButton(
        icon: const Icon(Icons.play_circle_fill, color: Color(0xFF4F46E5)),
        onPressed: () => _playLesson(video['id'].toString(), video['title']?.toString() ?? 'Video'),
      ),
    );
  }

  Widget _videoThumb() {
    return Container(
      color: const Color(0xFFF1F5F9),
      child: const Icon(Icons.play_circle_outline, color: Color(0xFF94A3B8)),
    );
  }
}

String formatDurationSeconds(int seconds) {
  final m = seconds ~/ 60;
  final s = seconds % 60;
  if (m >= 60) {
    final h = m ~/ 60;
    final rm = m % 60;
    return '${h}h ${rm}m';
  }
  return '${m}m ${s}s';
}
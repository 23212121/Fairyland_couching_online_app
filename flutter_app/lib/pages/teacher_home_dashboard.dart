import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../theme/student_coach_theme.dart';
import '../widgets.dart';

class TeacherHomeDashboard extends ConsumerStatefulWidget {
  const TeacherHomeDashboard({
    super.key,
    required this.onLiveClasses,
    required this.onVideos,
    required this.onTests,
  });

  final VoidCallback onLiveClasses;
  final VoidCallback onVideos;
  final VoidCallback onTests;

  @override
  ConsumerState<TeacherHomeDashboard> createState() => _TeacherHomeDashboardState();
}

class _TeacherHomeDashboardState extends ConsumerState<TeacherHomeDashboard> {
  Map<String, dynamic> home = {};
  List<Map<String, dynamic>> videos = [];
  List<Map<String, dynamic>> tests = [];
  List<Map<String, dynamic>> todaySessions = [];
  List<Map<String, dynamic>> myBatches = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = home.isEmpty;
      error = null;
    });
    final api = ref.read(apiProvider);
    try {
      final loaded = await api.coachingHome();
      List<Map<String, dynamic>> videoRows = [];
      List<Map<String, dynamic>> testRows = [];
      try {
        videoRows = await api.portalVideos();
      } catch (_) {}
      try {
        testRows = await api.tests();
      } catch (_) {}
      List<Map<String, dynamic>> batchRows = [];
      try {
        batchRows = await api.myClassCatalogBatches();
      } catch (_) {}
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final sessions = (loaded['sessions'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
      final forToday = sessions.where((row) {
        final start = DateTime.tryParse(row['startAt']?.toString() ?? '')?.toLocal();
        if (start == null) return false;
        return start.year == today.year && start.month == today.month && start.day == today.day;
      }).toList()
        ..sort((a, b) => a['startAt'].toString().compareTo(b['startAt'].toString()));
      if (!mounted) return;
      setState(() {
        home = loaded;
        myBatches = batchRows;
        videos = videoRows;
        tests = testRows;
        todaySessions = forToday;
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
    final name = ref.watch(sessionProvider).fullName?.split(' ').first ?? 'Teacher';
    final subjects = (home['subjects'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    if (loading && home.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: CoachLayout.pagePadding(context),
        children: [
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(error!, style: const TextStyle(color: AppColors.error)),
            ),
          Text('Hello, $name', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(
            'Your coaching desk — classes, videos, and tests for assigned students.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: const Color(0xFF64748B)),
          ),
          if (myBatches.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('My batches', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            ...myBatches.take(4).map((b) {
              final title = (b['displayName']?.toString().isNotEmpty == true) ? b['displayName'] : b['name'];
              final when = [b['scheduleSummary'], b['scheduleDays']].whereType<String>().where((s) => s.isNotEmpty).join(' · ');
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(Icons.groups_outlined),
                  title: Text(title?.toString() ?? 'Batch'),
                  subtitle: Text([b['className'], when].whereType<String>().where((s) => s.isNotEmpty).join(' · ')),
                  trailing: Text('${b['studentCount'] ?? 0} students'),
                ),
              );
            }),
          ],
          const SizedBox(height: 16),
          GridView.count(
            crossAxisCount: CoachLayout.statColumns(context),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            childAspectRatio: CoachLayout.statAspect(context),
            children: [
              _Tile(
                label: 'Students',
                value: '${home['studentCount'] ?? 0}',
                icon: Icons.groups_outlined,
                color: StudentCoachColors.statAssign,
                onTap: () => context.go('/school/manage/classes/students'),
              ),
              _Tile(
                label: 'Classes today',
                value: '${home['classesToday'] ?? todaySessions.length}',
                icon: Icons.videocam_outlined,
                color: StudentCoachColors.statLive,
                onTap: widget.onLiveClasses,
              ),
              _Tile(
                label: 'Videos',
                value: '${videos.length}',
                icon: Icons.play_circle_outline,
                color: StudentCoachColors.header,
                onTap: widget.onVideos,
              ),
              _Tile(
                label: 'Tests',
                value: '${tests.length}',
                icon: Icons.assignment_outlined,
                color: StudentCoachColors.statTests,
                onTap: widget.onTests,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(onPressed: () => context.push('/menu/upload-video'), icon: const Icon(Icons.cloud_upload_outlined), label: const Text('Upload video')),
              OutlinedButton.icon(onPressed: () => context.go('/coaching/batches'), icon: const Icon(Icons.groups_3_outlined), label: const Text('Batches')),
              OutlinedButton.icon(onPressed: () => context.push('/tests/new'), icon: const Icon(Icons.add), label: const Text('Create test')),
              OutlinedButton.icon(onPressed: () => context.go('/school/manage/dashboard'), icon: const Icon(Icons.school_outlined), label: const Text('School desk')),
              OutlinedButton.icon(onPressed: () => context.go('/school/manage/classes/available'), icon: const Icon(Icons.event_available_outlined), label: const Text('Available classes')),
              OutlinedButton.icon(onPressed: () => context.go('/school/manage/classes/performance'), icon: const Icon(Icons.insights_outlined), label: const Text('Class performance')),
              OutlinedButton.icon(onPressed: () => context.go('/school/manage/classes/timetable'), icon: const Icon(Icons.calendar_view_week_outlined), label: const Text('My timetable')),
              OutlinedButton.icon(onPressed: () => context.go('/school/manage/homework'), icon: const Icon(Icons.menu_book_outlined), label: const Text('Homework')),
              OutlinedButton.icon(onPressed: () => context.go('/school/manage/events'), icon: const Icon(Icons.event_outlined), label: const Text('Events')),
            ],
          ),
          const SizedBox(height: 24),
          Text("Today's classes", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (todaySessions.isEmpty)
            const Card(
              color: Colors.white,
              child: ListTile(
                title: Text('No class on your timetable today'),
                subtitle: Text('Extra classes and live sessions will show here.'),
              ),
            )
          else
            for (final row in todaySessions)
              Card(
                color: Colors.white,
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.schedule)),
                  title: Text(row['subjectName']?.toString() ?? row['title']?.toString() ?? 'Class'),
                  subtitle: Text(
                    '${row['className'] ?? ''} · ${row['source'] == 'EXTRA' ? 'Extra class' : 'Period'}\n${formatWhen(row['startAt'])}',
                  ),
                  isThreeLine: true,
                  onTap: widget.onLiveClasses,
                ),
              ),
          const SizedBox(height: 20),
          Text('Assigned subjects', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (subjects.isEmpty)
            const Card(
              color: Colors.white,
              child: ListTile(
                title: Text('No subject assigned yet'),
                subtitle: Text('When a class or subject is assigned to you, videos and students appear here.'),
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final subject in subjects)
                  ActionChip(
                    avatar: const Icon(Icons.menu_book_outlined, size: 18),
                    label: Text('${subject['name']}${subject['className'] != null ? ' · ${subject['className']}' : ''}'),
                    onPressed: widget.onVideos,
                  ),
              ],
            ),
          if (home['extraClassAssigned'] == true) ...[
            const SizedBox(height: 16),
            const Card(
              color: Colors.white,
              child: ListTile(
                leading: Icon(Icons.event_available_outlined, color: StudentCoachColors.statLive),
                title: Text('Extra class assigned'),
                subtitle: Text('Check Classes for the extra batch timing.'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: CoachLayout.isPhone(context) ? 22 : 24),
              const SizedBox(height: 8),
              FittedBox(
                child: Text(value, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: const Color(0xFF64748B)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

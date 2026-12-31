import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'dart:async';

import '../api.dart';
import '../format.dart';
import '../live_class_clock.dart';
import '../session.dart';
import '../theme/student_coach_theme.dart';
import '../widgets.dart';
import '../widgets/live_now_dot.dart';
import 'teacher_student_chat_page.dart';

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
  List<Map<String, dynamic>> liveNowSessions = [];
  List<Map<String, dynamic>> chatPeople = [];
  int chatUnread = 0;
  bool loading = true;
  String? error;
  Timer? _clock;
  Timer? _chatClock;

  @override
  void initState() {
    super.initState();
    load();
    loadChat();
    _clock = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) load();
    });
    _chatClock = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted) loadChat();
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    _chatClock?.cancel();
    super.dispose();
  }

  Future<void> loadChat() async {
    try {
      final unread = await ref.read(apiProvider).teacherChatUnread();
      if (!mounted) return;
      final people = (unread['people'] as List? ?? []).whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
      setState(() {
        chatPeople = people;
        chatUnread = (unread['total'] as num?)?.toInt() ?? 0;
      });
    } catch (_) {}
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
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final sessions = (loaded['sessions'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
      var liveRows = <Map<String, dynamic>>[];
      try {
        final hub = await api.liveClassHub();
        liveRows = [
          ...(hub['live'] as List? ?? []),
          ...(hub['upcoming'] as List? ?? []),
          ...(hub['completed'] as List? ?? []),
        ].whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
      } catch (_) {}
      final forToday = [
        ...sessions.where((row) {
          final start = parseLiveInstant(row['startAt']);
          if (start == null) return false;
          return start.year == today.year && start.month == today.month && start.day == today.day;
        }),
        ...liveRows.where((row) {
          final start = parseLiveInstant(row['startAt']);
          if (start == null) return false;
          return start.year == today.year && start.month == today.month && start.day == today.day;
        }),
      ]..sort((a, b) => a['startAt'].toString().compareTo(b['startAt'].toString()));
      final happeningNow = [
        ...sessions.where(liveClassIsLiveNow),
        ...liveRows.where(liveClassIsLiveNow),
      ];
      if (!mounted) return;
      setState(() {
        home = loaded;
        videos = videoRows;
        tests = testRows;
        todaySessions = forToday;
        liveNowSessions = happeningNow;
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
                onTap: () => context.go('/coaching/students'),
              ),
              _Tile(
                label: liveNowSessions.isNotEmpty ? 'Live class now' : 'Classes today',
                value: liveNowSessions.isNotEmpty ? 'Live' : '${home['classesToday'] ?? todaySessions.length}',
                icon: Icons.videocam_outlined,
                color: StudentCoachColors.statLive,
                onTap: widget.onLiveClasses,
                liveNow: liveNowSessions.isNotEmpty,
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
              OutlinedButton.icon(onPressed: () => context.go('/home?tab=classes'), icon: const Icon(Icons.videocam_outlined), label: const Text('Live classes')),
              OutlinedButton.icon(onPressed: () => context.go('/admin/schedule-class'), icon: const Icon(Icons.event_outlined), label: const Text('Schedule class')),
              OutlinedButton.icon(onPressed: () => context.go('/tests'), icon: const Icon(Icons.insights_outlined), label: const Text('Tests')),
              OutlinedButton.icon(onPressed: () => context.go('/homework'), icon: const Icon(Icons.menu_book_outlined), label: const Text('Homework')),
              OutlinedButton.icon(onPressed: () => context.go('/events'), icon: const Icon(Icons.event_outlined), label: const Text('Events')),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Text('Student chat', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              ),
              if (chatUnread > 0)
                Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: const Color(0xFFDC2626), borderRadius: BorderRadius.circular(999)),
                  child: Text('$chatUnread new', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              TextButton(onPressed: () => context.go('/teacher-chat'), child: const Text('Open chat')),
            ],
          ),
          const SizedBox(height: 8),
          if (chatPeople.isEmpty)
            const Card(
              color: Colors.white,
              child: ListTile(
                title: Text('No students in your assigned classes yet'),
                subtitle: Text('Enrolled students appear here so you can chat with them.'),
              ),
            )
          else
            TeacherChatPeopleGrid(
              people: chatPeople,
              onOpen: (row) async {
                await context.push('/teacher-chat/thread', extra: {
                  'userId': row['userId']?.toString(),
                  'name': row['fullName']?.toString() ?? 'Student',
                });
                await loadChat();
              },
            ),
          const SizedBox(height: 24),
          if (liveNowSessions.isNotEmpty) ...[
            Text('Live now', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final row in liveNowSessions)
              Card(
                color: Colors.white,
                child: ListTile(
                  leading: const LiveNowBadge(label: 'Live'),
                  title: Text(row['subjectName']?.toString() ?? row['title']?.toString() ?? 'Live class'),
                  subtitle: Text('${formatWhen(row['startAt'])} – ${formatWhen(row['endAt'])}'),
                  onTap: widget.onLiveClasses,
                ),
              ),
            const SizedBox(height: 20),
          ],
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
    this.liveNow = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final bool liveNow;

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
              Row(
                children: [
                  Icon(icon, color: liveNow ? const Color(0xFFDC2626) : color, size: CoachLayout.isPhone(context) ? 22 : 24),
                  if (liveNow) ...[
                    const SizedBox(width: 6),
                    const LiveNowDot(size: 10),
                  ],
                ],
              ),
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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'dart:async';

import '../../api.dart';
import '../../format.dart';
import '../../live_class_clock.dart';
import '../../session.dart';
import '../../theme/student_coach_theme.dart';
import '../../widgets.dart';
import 'live_class_schedule_form.dart';

class LiveHubPage extends ConsumerStatefulWidget {
  const LiveHubPage({super.key});

  @override
  ConsumerState<LiveHubPage> createState() => _LiveHubPageState();
}

class _LiveHubPageState extends ConsumerState<LiveHubPage> with SingleTickerProviderStateMixin {
  late final TabController tabs;
  List<Map<String, dynamic>> live = [];
  List<Map<String, dynamic>> upcoming = [];
  List<Map<String, dynamic>> completed = [];
  List<Map<String, dynamic>> cancelled = [];
  List<Map<String, dynamic>> courses = [];
  bool loading = true;
  String? error;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    tabs = TabController(length: 4, vsync: this);
    load();
    _clock = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) load();
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    tabs.dispose();
    super.dispose();
  }

  void _bucket(List<Map<String, dynamic>> rows) {
    final nextLive = <Map<String, dynamic>>[];
    final nextUpcoming = <Map<String, dynamic>>[];
    final nextCompleted = <Map<String, dynamic>>[];
    final nextCancelled = <Map<String, dynamic>>[];
    for (final row in rows) {
      if (liveClassCancelled(row)) {
        nextCancelled.add(row);
      } else if (liveClassIsLiveNow(row)) {
        nextLive.add({...row, 'status': liveClassStatus(row) == 'PAUSED' ? 'PAUSED' : 'LIVE', 'joinable': row['joinable'] != false});
      } else if (liveClassIsCompleted(row)) {
        nextCompleted.add({...row, 'status': 'ENDED'});
      } else {
        nextUpcoming.add({...row, 'status': 'SCHEDULED'});
      }
    }
    live = nextLive;
    upcoming = nextUpcoming;
    completed = nextCompleted;
    cancelled = nextCancelled;
  }

  Future<void> load() async {
    setState(() {
      loading = live.isEmpty && upcoming.isEmpty && completed.isEmpty;
      error = null;
    });
    final api = ref.read(apiProvider);
    try {
      try {
        final hub = await api.liveClassHub();
        if (!mounted) return;
        setState(() {
          _bucket([
            ..._maps(hub['live']),
            ..._maps(hub['upcoming']),
            ..._maps(hub['completed']),
            ..._maps(hub['cancelled']),
          ]);
          loading = false;
        });
      } catch (_) {
        await _fallback(api);
      }
      try {
        courses = await api.myCourses();
      } catch (_) {}
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        loading = false;
      });
    }
  }

  Future<void> _fallback(Api api) async {
    final found = <Map<String, dynamic>>[];
    try {
      final mine = await api.myCourses();
      final details = await Future.wait(mine.map((course) => api.course(course['id'].toString())));
      for (final course in details) {
        final subjects = [for (final item in course['subjects'] as List? ?? []) Map<String, dynamic>.from(item as Map)];
        final lists = await Future.wait(subjects.map((subject) => api.classes(subject['id'].toString())));
        for (var i = 0; i < subjects.length; i++) {
          for (final item in lists[i]) {
            found.add({
              ...Map<String, dynamic>.from(item),
              'courseTitle': course['title'],
              'subjectName': subjects[i]['title'],
              'subjectTitle': subjects[i]['title'],
            });
          }
        }
      }
    } catch (_) {}
    _bucket(found);
    if (!mounted) return;
    setState(() => loading = false);
  }

  List<Map<String, dynamic>> _maps(dynamic raw) => [
        for (final item in raw as List? ?? [])
          if (item is Map) Map<String, dynamic>.from(item),
      ];

  bool get _staff {
    final role = ref.read(sessionProvider).role;
    return isAdmin(role) || isTeacher(role);
  }

  int get _total => live.length + upcoming.length + completed.length + cancelled.length;

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final staff = isAdmin(session.role) || isTeacher(session.role);
    return ColoredBox(
      color: StudentCoachColors.pageBg,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: [
                const Expanded(
                  child: Text('Live Classes', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 22)),
                ),
                if (staff)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      isAdmin(session.role) ? 'Admin' : 'Teacher',
                      style: const TextStyle(color: Color(0xFF2563EB), fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                _StatTile(value: '$_total', label: 'Total'),
                _StatTile(value: '${upcoming.length}', label: 'Upcoming', color: const Color(0xFF16A34A)),
                _StatTile(value: '${completed.length}', label: 'Completed'),
              ],
            ),
          ),
          TabBar(
            controller: tabs,
            isScrollable: true,
            tabs: [
              Tab(text: 'Live Now (${live.length})'),
              Tab(text: 'Upcoming (${upcoming.length})'),
              Tab(text: 'Completed (${completed.length})'),
              Tab(text: staff ? 'Cancelled (${cancelled.length})' : 'My courses'),
            ],
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(error!, style: const TextStyle(color: AppColors.error)),
            ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator(color: StudentCoachColors.header))
                : TabBarView(
                    controller: tabs,
                    children: [
                      _list(live, empty: 'No live class is running for you right now.'),
                      _list(upcoming, empty: staff ? 'No upcoming live classes.' : 'No upcoming live classes for your purchased courses.'),
                      _list(completed, empty: 'No completed live classes yet.'),
                      staff
                          ? _list(cancelled, empty: 'No cancelled classes.')
                          : _coursesTab(),
                    ],
                  ),
          ),
          if (staff)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => _create(),
                    icon: const Icon(Icons.add),
                    label: const Text('Schedule live class'),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _coursesTab() {
    if (courses.isEmpty) {
      return const EmptyView(title: 'No enrolled courses', detail: 'Buy a course to attend its live classes.');
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        CoachRecordTable(
          minWidth: 720,
          rows: courses,
          valueFor: (row, field) {
            switch (field) {
              case 'title':
                return row['title']?.toString() ?? '';
              case 'payment':
                return '${row['accessState'] ?? row['paymentStatus'] ?? '—'}';
              case 'type':
                return row['free'] == true ? 'Free' : 'Paid';
              default:
                return '';
            }
          },
          columns: const [
            CoachTableColumn(label: 'Course', field: 'title', flex: 4),
            CoachTableColumn(label: 'Payment', field: 'payment', flex: 2),
            CoachTableColumn(label: 'Type', field: 'type', flex: 2),
          ],
        ),
      ],
    );
  }

  String _classValue(Map<String, dynamic> row, String field) {
    switch (field) {
      case 'title':
        return row['title']?.toString() ?? '';
      case 'course':
        return row['courseTitle']?.toString() ?? '';
      case 'subject':
        return row['subjectName']?.toString() ?? row['subjectTitle']?.toString() ?? '';
      case 'teacher':
        return row['teacherName']?.toString() ?? '';
      case 'start':
        return formatWhen(row['startAt']);
      case 'end':
        return formatWhen(row['endAt']);
      case 'status':
        final status = (row['status']?.toString() ?? 'SCHEDULED').toUpperCase();
        if (liveClassIsLiveNow(row) || status == 'PAUSED' || status == 'LIVE') return status == 'PAUSED' ? 'Paused' : 'Live';
        if (status == 'ENDED') return 'Completed';
        if (status == 'CANCELLED') return 'Cancelled';
        return 'Upcoming';
      case 'students':
        return '${row['eligibleCount'] ?? 0}';
      default:
        return '';
    }
  }

  Widget _list(List<Map<String, dynamic>> rows, {required String empty}) {
    if (rows.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 80),
          EmptyView(title: empty),
        ],
      );
    }
    final staff = _staff;
    final userId = ref.read(sessionProvider).userId;
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Text('${rows.length} classes', style: const TextStyle(color: Color(0xFF64748B), fontSize: 13)),
          const SizedBox(height: 8),
          CoachRecordTable(
            minWidth: staff ? 1180 : 980,
            initialSort: 'start',
            rows: rows,
            empty: empty,
            valueFor: _classValue,
            sortValueFor: (row, field) {
              if (field == 'start') return row['startAt']?.toString() ?? '';
              if (field == 'end') return row['endAt']?.toString() ?? '';
              return _classValue(row, field);
            },
            columns: [
              const CoachTableColumn(label: 'Class', field: 'title', flex: 3),
              const CoachTableColumn(label: 'Course', field: 'course', flex: 3),
              const CoachTableColumn(label: 'Subject', field: 'subject', flex: 2),
              const CoachTableColumn(label: 'Teacher', field: 'teacher', flex: 2),
              const CoachTableColumn(label: 'Starts', field: 'start', flex: 3),
              const CoachTableColumn(label: 'Ends', field: 'end', flex: 3),
              const CoachTableColumn(label: 'Status', field: 'status', flex: 2),
              if (staff) const CoachTableColumn(label: 'Students', field: 'students', flex: 1),
            ],
            actionsFlex: 3,
            actions: (row) {
              final status = (row['status']?.toString() ?? 'SCHEDULED').toUpperCase();
              final live = liveClassIsLiveNow(row) || status == 'PAUSED' || status == 'LIVE';
              final completedClass = liveClassIsCompleted(row) || status == 'ENDED';
              final assignedTeacher = userId != null && userId == row['teacherId']?.toString();
              return Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  if (live && row['joinable'] != false)
                    TextButton(onPressed: () => _join(row), child: Text(staff ? 'Enter' : 'Join')),
                  if (completedClass)
                    TextButton(onPressed: () => _openChat(row), child: const Text('View chat')),
                  if (assignedTeacher && status == 'SCHEDULED')
                    TextButton(
                      onPressed: () => _action(() => ref.read(apiProvider).startLiveClass(row['id'].toString())),
                      child: const Text('Start'),
                    ),
                  if (staff && status == 'SCHEDULED') TextButton(onPressed: () => _edit(row), child: const Text('Edit')),
                  if (staff && status == 'SCHEDULED')
                    TextButton(
                      onPressed: () => _action(() => ref.read(apiProvider).cancelLiveClass(row['id'].toString())),
                      child: const Text('Cancel'),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _action(Future<void> Function() run) async {
    try {
      await run();
      await load();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  void _join(Map<String, dynamic> item) {
    context.push('/live/${item['id']}', extra: item['title']?.toString() ?? 'Live class');
  }

  void _openChat(Map<String, dynamic> item) {
    context.push('/live/${item['id']}/chat', extra: item['title']?.toString() ?? 'Live class');
  }

  Future<void> _create() async {
    final created = await showLiveClassScheduleSheet(context);
    if (created == true) await load();
  }

  Future<void> _edit(Map<String, dynamic> item) async {
    final saved = await showLiveClassScheduleSheet(context, existing: item);
    if (saved == true) await load();
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.value, required this.label, this.color});

  final String value;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 28, color: color ?? const Color(0xFF0F172A))),
          Text(label, style: const TextStyle(color: Color(0xFF64748B))),
        ],
      ),
    );
  }
}

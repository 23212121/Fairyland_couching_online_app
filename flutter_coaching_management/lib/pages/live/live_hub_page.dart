import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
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

  @override
  void initState() {
    super.initState();
    tabs = TabController(length: 4, vsync: this);
    load();
  }

  @override
  void dispose() {
    tabs.dispose();
    super.dispose();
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
          live = _maps(hub['live']);
          upcoming = _maps(hub['upcoming']);
          completed = _maps(hub['completed']);
          cancelled = _maps(hub['cancelled']);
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
    final now = DateTime.now();
    live = [];
    upcoming = [];
    completed = [];
    cancelled = [];
    for (final row in found) {
      final start = DateTime.tryParse(row['startAt']?.toString() ?? '')?.toLocal();
      final end = DateTime.tryParse(row['endAt']?.toString() ?? '')?.toLocal();
      final status = (row['status']?.toString() ?? '').toUpperCase();
      if (status == 'CANCELLED') {
        cancelled.add(row);
      } else if (status == 'LIVE' || (start != null && end != null && !now.isBefore(start) && !now.isAfter(end))) {
        live.add({...row, 'status': 'LIVE', 'joinable': true});
      } else if (end != null && now.isAfter(end)) {
        completed.add({...row, 'status': 'ENDED'});
      } else {
        upcoming.add({...row, 'status': 'SCHEDULED'});
      }
    }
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
        for (final course in courses)
          Card(
            child: ListTile(
              title: Text(course['title']?.toString() ?? 'Course'),
              subtitle: Text(
                'Payment ${course['accessState'] ?? course['paymentStatus'] ?? '—'} · ${course['free'] == true ? 'Free' : 'Paid'}',
              ),
            ),
          ),
      ],
    );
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
    return RefreshIndicator(
      onRefresh: load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        itemCount: rows.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, i) => _LiveCard(
          item: rows[i],
          staff: _staff,
          currentUserId: ref.read(sessionProvider).userId,
          onJoin: () => _join(rows[i]),
          onStart: () => _action(() => ref.read(apiProvider).startLiveClass(rows[i]['id'].toString())),
          onCancel: () => _action(() => ref.read(apiProvider).cancelLiveClass(rows[i]['id'].toString())),
          onEdit: () => _edit(rows[i]),
        ),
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

class _LiveCard extends StatelessWidget {
  const _LiveCard({
    required this.item,
    required this.staff,
    required this.currentUserId,
    required this.onJoin,
    required this.onStart,
    required this.onCancel,
    required this.onEdit,
  });

  final Map<String, dynamic> item;
  final bool staff;
  final String? currentUserId;
  final VoidCallback onJoin;
  final VoidCallback onStart;
  final VoidCallback onCancel;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final status = (item['status']?.toString() ?? 'SCHEDULED').toUpperCase();
    final live = status == 'LIVE' || status == 'PAUSED';
    final title = item['title']?.toString() ?? 'Live class';
    final demo = (item['accessType']?.toString() ?? '').toUpperCase() == 'FREE';
    final course = item['courseTitle']?.toString() ?? '';
    final subject = item['subjectName']?.toString() ?? item['subjectTitle']?.toString() ?? '';
    final teacher = item['teacherName']?.toString() ?? '';
    final batch = '';
    final assignedTeacher = currentUserId != null && currentUserId == item['teacherId']?.toString();
    final courseLine = [course, subject].where((v) => v.isNotEmpty).join(' / ');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                if (demo) ...[
                  Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE0F2FE),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text('Demo', style: TextStyle(color: Color(0xFF0369A1), fontWeight: FontWeight.w700, fontSize: 12)),
                  ),
                ],
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: live ? const Color(0xFFFEE2E2) : const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    live ? 'Live' : status == 'ENDED' ? 'Completed' : status == 'CANCELLED' ? 'Cancelled' : 'Upcoming',
                    style: TextStyle(
                      color: live ? const Color(0xFFB91C1C) : const Color(0xFF15803D),
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            if (courseLine.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(courseLine, style: const TextStyle(color: Color(0xFF64748B))),
            ],
            if (teacher.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(children: [
                const Icon(Icons.person_outline, size: 16, color: Color(0xFF64748B)),
                const SizedBox(width: 6),
                Text(teacher),
              ]),
            ],
            if (batch.isNotEmpty) ...[
              const SizedBox(height: 4),
              Row(children: [
                const Icon(Icons.groups_outlined, size: 16, color: Color(0xFF64748B)),
                const SizedBox(width: 6),
                Text(batch),
              ]),
            ],
            const SizedBox(height: 4),
            Row(children: [
              const Icon(Icons.calendar_today_outlined, size: 16, color: Color(0xFF64748B)),
              const SizedBox(width: 6),
              Text(formatWhen(item['startAt']), style: const TextStyle(fontWeight: FontWeight.w600)),
            ]),
            if (staff) ...[
              const SizedBox(height: 4),
              Text('${item['eligibleCount'] ?? 0} eligible students', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (live && item['joinable'] != false)
                  FilledButton(onPressed: onJoin, child: Text(staff ? 'Enter classroom' : 'Join live class')),
                if (assignedTeacher && status == 'SCHEDULED') FilledButton(onPressed: onStart, child: const Text('Start live class')),
                if (staff && status == 'SCHEDULED') OutlinedButton(onPressed: onEdit, child: const Text('Edit')),
                if (staff && status == 'SCHEDULED')
                  OutlinedButton(
                    onPressed: onCancel,
                    style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFDC2626)),
                    child: const Text('Cancel'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

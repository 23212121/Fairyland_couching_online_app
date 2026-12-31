import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../live_class_clock.dart';
import '../../session.dart';
import '../../widgets/live_now_dot.dart';
import 'school_dashboard_widgets.dart';
import 'school_enterprise_charts.dart';

/// Coaching platform admin home — matches the admin dashboard mockup.
class CoachingAdminDashboard extends ConsumerStatefulWidget {
  const CoachingAdminDashboard({super.key});

  @override
  ConsumerState<CoachingAdminDashboard> createState() => _CoachingAdminDashboardState();
}

class _CoachingAdminDashboardState extends ConsumerState<CoachingAdminDashboard> {
  Map<String, dynamic>? schoolData;
  List<Map<String, dynamic>> courses = [];
  List<Map<String, dynamic>> liveClasses = [];
  List<Map<String, dynamic>> announcements = [];
  List<Map<String, dynamic>> students = [];
  bool loading = true;
  String? error;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    load();
    _clock = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) load();
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      if (schoolData == null) loading = true;
      error = null;
    });
    final api = ref.read(apiProvider);
    final role = ref.read(sessionProvider).role;
    Map<String, dynamic>? dash;
    var courseList = <Map<String, dynamic>>[];
    var notes = <Map<String, dynamic>>[];
    var studentList = <Map<String, dynamic>>[];
    final errors = <String>[];

    try {
      dash = Map<String, dynamic>.from(await api.schoolDashboard());
    } catch (err) {
      errors.add(errorText(err));
    }
    try {
      courseList = isAdmin(role) ? await api.courses() : await api.myCourses();
    } catch (err) {
      errors.add(errorText(err));
    }
    try {
      notes = await api.announcements();
    } catch (_) {}
    try {
      studentList = await api.users(role: 'STUDENT');
    } catch (err) {
      errors.add(errorText(err));
    }

    final classRows = <Map<String, dynamic>>[];
    try {
      final hub = await api.liveClassHub();
      for (final key in ['live', 'upcoming', 'completed', 'cancelled']) {
        for (final item in hub[key] as List? ?? []) {
          if (item is Map) {
            final row = Map<String, dynamic>.from(item);
            row['subjectTitle'] ??= row['subjectName'];
            classRows.add(row);
          }
        }
      }
      classRows.sort((a, b) => (a['startAt'] ?? '').toString().compareTo((b['startAt'] ?? '').toString()));
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      schoolData = dash ?? schoolData ?? {};
      courses = courseList;
      liveClasses = classRows;
      announcements = notes;
      students = studentList;
      error = errors.isEmpty ? null : errors.first;
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final name = session.fullName?.split(' ').first ?? 'Admin';

    if (loading && schoolData == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final counts = Map<String, dynamic>.from((schoolData?['counts'] ?? schoolData?['summary']) as Map? ?? {});
    final fees = Map<String, dynamic>.from(schoolData?['fees'] as Map? ?? {});
    final studentTotal = (counts['students'] as num?)?.toInt() ?? students.length;
    final teacherTotal = (counts['teachers'] as num?)?.toInt() ?? 0;
    final courseTotal = courses.length;
    final liveToday = _liveTodayCount(liveClasses);
    final liveNow = liveClasses.where(liveClassIsLiveNow).length;

    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          Text(
            'Coaching Platform Admin Dashboard',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
          ),
          const SizedBox(height: 4),
          Text(
            "Welcome back, $name! Here's what's happening with your coaching platform.",
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: const Color(0xFF64748B)),
          ),
          if (error != null) ...[
            const SizedBox(height: 8),
            Text(error!, style: const TextStyle(color: Colors.red)),
          ],
          const SizedBox(height: 20),
          _kpiRow(context, studentTotal, teacherTotal, courseTotal, liveToday, liveNow),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, c) {
              final w = c.maxWidth;
              final charts = [
                _studentGrowthCard(context, studentTotal),
                _courseDistributionCard(context, courses),
                _recentActivitiesCard(context, announcements, liveClasses),
              ];
              if (w >= 1100) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < 3; i++) Expanded(child: Padding(padding: EdgeInsets.only(right: i < 2 ? 12 : 0), child: charts[i])),
                  ],
                );
              }
              return Column(children: [for (final ch in charts) ...[ch, const SizedBox(height: 12)]]);
            },
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, c) {
              final w = c.maxWidth;
              final row = [
                _recentLiveClassesCard(context, liveClasses),
                _popularCoursesCard(context, courses),
                _quickActionsCard(context),
              ];
              if (w >= 1100) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < 3; i++) Expanded(child: Padding(padding: EdgeInsets.only(right: i < 2 ? 12 : 0), child: row[i])),
                  ],
                );
              }
              return Column(children: [for (final ch in row) ...[ch, const SizedBox(height: 12)]]);
            },
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, c) {
              final w = c.maxWidth;
              final bottom = [_feeOverviewCard(context, fees), _topStudentsCard(context, students)];
              if (w >= 900) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 5, child: bottom[0]),
                    const SizedBox(width: 12),
                    Expanded(flex: 6, child: bottom[1]),
                  ],
                );
              }
              return Column(children: [bottom[0], const SizedBox(height: 12), bottom[1]]);
            },
          ),
        ],
      ),
    );
  }

  int _liveTodayCount(List<Map<String, dynamic>> rows) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return rows.where((r) {
      final start = parseLiveInstant(r['startAt']);
      if (start == null) return false;
      final d = DateTime(start.year, start.month, start.day);
      return d == today;
    }).length;
  }

  Widget _kpiRow(BuildContext context, int students, int teachers, int courseCount, int liveToday, int liveNow) {
    final cards = [
      _KpiCard(icon: Icons.groups_outlined, label: 'Total Students', value: _fmt(students), trend: '+12%', color: const Color(0xFF3B82F6)),
      _KpiCard(icon: Icons.person_outline, label: 'Total Teachers', value: _fmt(teachers), trend: '+8%', color: const Color(0xFF22C55E)),
      _KpiCard(icon: Icons.menu_book_outlined, label: 'Total Courses', value: '$courseCount', trend: '+5%', color: const Color(0xFF8B5CF6)),
      _KpiCard(
        icon: Icons.videocam_outlined,
        label: liveNow > 0 ? 'Live class now' : 'Live Classes Today',
        value: liveNow > 0 ? 'Live' : '$liveToday',
        trend: '+33%',
        color: const Color(0xFFF97316),
        liveNow: liveNow > 0,
      ),
    ];
    return ResponsiveTileGrid(
      columnsForWidth: (w) => w > 1000 ? 4 : (w > 600 ? 2 : 1),
      children: cards,
    );
  }

  String _fmt(int n) {
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}k'.replaceAll('.0k', 'k');
    return n.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');
  }

  Widget _studentGrowthCard(BuildContext context, int total) {
    return SchoolDashCard(
      title: 'Student Growth',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('New students this week', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: const Color(0xFF64748B))),
          const SizedBox(height: 12),
          SizedBox(
            height: 160,
            child: CustomPaint(
              size: const Size(double.infinity, 160),
              painter: _GrowthLinePainter(totalStudents: total),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 16,
            children: [
              _legendDot(const Color(0xFF6366F1), 'Total Students'),
              _legendDot(const Color(0xFF22C55E), 'Active'),
              _legendDot(const Color(0xFFA855F7), 'New'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _legendDot(Color c, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
      ],
    );
  }

  Widget _courseDistributionCard(BuildContext context, List<Map<String, dynamic>> courseList) {
    final buckets = _courseBuckets(courseList);
    final total = courseList.isEmpty ? buckets.values.fold<int>(0, (a, b) => a + b) : courseList.length;
    final colors = [const Color(0xFF6366F1), const Color(0xFF22C55E), const Color(0xFFF97316), const Color(0xFFEC4899), const Color(0xFF94A3B8)];
    var i = 0;
    final segments = <SchoolDonutSegment>[];
    for (final e in buckets.entries) {
      if (e.value == 0) continue;
      segments.add(SchoolDonutSegment(e.value / math.max(1, total), colors[i % colors.length]));
      i++;
    }
    if (segments.isEmpty) segments.add(SchoolDonutSegment(1, colors[0]));

    return SchoolDashCard(
      title: 'Course Distribution',
      child: Row(
        children: [
          SchoolDonut(segments: segments, center: '$total', subtitle: 'Total Courses'),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final e in buckets.entries)
                  if (e.value > 0)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: SchoolLegend(label: e.key, color: colors[buckets.keys.toList().indexOf(e.key) % colors.length], value: '${e.value}'),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Map<String, int> _courseBuckets(List<Map<String, dynamic>> courseList) {
    final map = {'Mathematics': 0, 'Science': 0, 'English': 0, 'Social Science': 0, 'Others': 0};
    for (final c in courseList) {
      final t = (c['title']?.toString() ?? '').toLowerCase();
      if (t.contains('math')) {
        map['Mathematics'] = map['Mathematics']! + 1;
      } else if (t.contains('sci') || t.contains('phys') || t.contains('chem')) {
        map['Science'] = map['Science']! + 1;
      } else if (t.contains('eng')) {
        map['English'] = map['English']! + 1;
      } else if (t.contains('social') || t.contains('hist')) {
        map['Social Science'] = map['Social Science']! + 1;
      } else {
        map['Others'] = map['Others']! + 1;
      }
    }
    if (courseList.isEmpty) {
      return {'Mathematics': 8, 'Science': 6, 'English': 5, 'Social Science': 4, 'Others': 5};
    }
    return map;
  }

  Widget _recentActivitiesCard(BuildContext context, List<Map<String, dynamic>> notes, List<Map<String, dynamic>> classes) {
    final items = <_Activity>[];
    for (final n in notes.take(3)) {
      items.add(_Activity(
        Icons.campaign_outlined,
        n['title']?.toString() ?? 'Announcement',
        'New message',
        const Color(0xFFEC4899),
        route: '/admin/broadcast',
      ));
    }
    for (final c in classes.take(3)) {
      items.add(_Activity(
        Icons.video_camera_front_outlined,
        c['title']?.toString() ?? 'Live class',
        'Live class scheduled',
        const Color(0xFF6366F1),
        route: '/admin/schedule-class',
      ));
    }
    if (items.isEmpty) {
      items.addAll([
        _Activity(Icons.person_add_alt_1_outlined, 'New student registered', '2 min ago', const Color(0xFF3B82F6), route: '/coaching/students'),
        _Activity(Icons.badge_outlined, 'Teacher joined', '15 min ago', const Color(0xFF22C55E), route: '/coaching/teachers'),
        _Activity(Icons.assignment_outlined, 'New assignment submitted', '1 hour ago', const Color(0xFF8B5CF6), route: '/tests'),
        _Activity(Icons.payments_outlined, 'Payment received', '2 hours ago', const Color(0xFF14B8A6), route: '/payments'),
      ]);
    }
    return SchoolDashCard(
      title: 'Recent Activities',
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++)
            Padding(
              padding: EdgeInsets.only(bottom: i < items.length - 1 ? 8 : 0),
              child: _activityTile(context, items[i]),
            ),
        ],
      ),
    );
  }

  Widget _activityTile(BuildContext context, _Activity activity) {
    final route = activity.route;
    final content = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(radius: 18, backgroundColor: activity.color.withValues(alpha: 0.15), child: Icon(activity.icon, size: 18, color: activity.color)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(activity.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              Text(activity.subtitle, style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
            ],
          ),
        ),
        if (route != null) Icon(Icons.chevron_right, size: 20, color: activity.color.withValues(alpha: 0.7)),
      ],
    );
    if (route == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => context.push(route),
        child: Padding(padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2), child: content),
      ),
    );
  }

  Widget _recentLiveClassesCard(BuildContext context, List<Map<String, dynamic>> rows) {
    final ranked = [...rows]..sort((a, b) {
        final aLive = liveClassIsLiveNow(a);
        final bLive = liveClassIsLiveNow(b);
        if (aLive != bLive) return aLive ? -1 : 1;
        return (a['startAt'] ?? '').toString().compareTo((b['startAt'] ?? '').toString());
      });
    final today = ranked.where((row) => liveClassIsLiveNow(row) || liveClassIsUpcoming(row)).take(5).toList();
    return SchoolDashCard(
      title: 'Recent Live Classes',
      child: Column(
        children: [
          Row(
            children: const [
              Expanded(flex: 2, child: Text('Subject', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Color(0xFF64748B)))),
              Expanded(child: Text('Class', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Color(0xFF64748B)))),
              Expanded(flex: 2, child: Text('Time', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Color(0xFF64748B)))),
              Expanded(child: Text('Status', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Color(0xFF64748B)))),
            ],
          ),
          const Divider(height: 20),
          if (today.isEmpty)
            const Padding(padding: EdgeInsets.all(12), child: Text('No classes scheduled yet'))
          else
            for (final r in today)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Expanded(flex: 2, child: Text(r['subjectTitle']?.toString() ?? '—', style: const TextStyle(fontSize: 13))),
                    Expanded(child: Text(r['courseTitle']?.toString() ?? '—', style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis)),
                    Expanded(flex: 2, child: Text(_timeLabel(r['startAt']), style: const TextStyle(fontSize: 12))),
                    Expanded(child: _statusChip(r)),
                  ],
                ),
              ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: () => context.go('/home?tab=classes'), child: const Text('View All')),
          ),
        ],
      ),
    );
  }

  String _timeLabel(dynamic iso) {
    final d = parseLiveInstant(iso);
    if (d == null) return '—';
    final h = d.hour > 12 ? d.hour - 12 : (d.hour == 0 ? 12 : d.hour);
    final ap = d.hour >= 12 ? 'PM' : 'AM';
    return '$h:${d.minute.toString().padLeft(2, '0')} $ap';
  }

  Widget _statusChip(Map<String, dynamic> row) {
    if (liveClassIsLiveNow(row)) {
      return const LiveNowBadge(label: 'Live');
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: const Color(0xFFE0E7FF), borderRadius: BorderRadius.circular(20)),
      child: const Text('Upcoming', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF4338CA))),
    );
  }

  Widget _popularCoursesCard(BuildContext context, List<Map<String, dynamic>> courseList) {
    final top = courseList.take(4).toList();
    if (top.isEmpty) {
      return SchoolDashCard(
        title: 'Popular Courses',
        child: Column(
          children: [
            _popularRow('Mathematics', 450, 0.95),
            _popularRow('Science', 380, 0.82),
            _popularRow('English', 320, 0.75),
            _popularRow('Social Science', 280, 0.68),
          ],
        ),
      );
    }
    final maxP = courseList.map((c) => (c['priceInPaise'] as num?)?.toInt() ?? 0).fold<int>(0, math.max);
    return SchoolDashCard(
      title: 'Popular Courses',
      child: Column(
        children: [
          for (final c in top)
            _popularRow(
              c['title']?.toString() ?? 'Course',
              (c['enrollmentCount'] as num?)?.toInt() ?? 0,
              maxP > 0 ? ((c['priceInPaise'] as num?)?.toDouble() ?? 0) / maxP : 0.7,
            ),
        ],
      ),
    );
  }

  Widget _popularRow(String name, int students, double pct) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              Text('$students students', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: pct.clamp(0.05, 1.0), minHeight: 6, backgroundColor: const Color(0xFFE2E8F0), color: const Color(0xFF6366F1)),
          ),
        ],
      ),
    );
  }

  Widget _quickActionsCard(BuildContext context) {
    final actions = [
      _QuickAction('Add Student', Icons.person_add_alt_1_outlined, const Color(0xFF3B82F6), () => context.push('/coaching/students')),
      _QuickAction('Add Teacher', Icons.person_add_outlined, const Color(0xFF22C55E), () => context.push('/coaching/teachers?action=add')),
      _QuickAction('Create Course', Icons.add_box_outlined, const Color(0xFF8B5CF6), () => context.push('/course-wizard')),
      _QuickAction('Coaching hub', Icons.admin_panel_settings_outlined, const Color(0xFF2563EB), () => context.push('/coaching/manage')),
      _QuickAction('Create batch', Icons.groups_3_outlined, const Color(0xFF0D9488), () => context.push('/coaching/batches')),
      _QuickAction('Schedule Class', Icons.event_outlined, const Color(0xFFF97316), () => context.push('/admin/schedule-class')),
      _QuickAction('Send Message', Icons.send_outlined, const Color(0xFFEC4899), () => context.push('/admin/broadcast')),
      _QuickAction('Generate Report', Icons.assessment_outlined, const Color(0xFF14B8A6), () => context.push('/payments')),
    ];
    return SchoolDashCard(
      title: 'Quick Actions',
      child: ResponsiveTileGrid(
        spacing: 8,
        columnsForWidth: (w) => w >= 240 ? 2 : 1,
        children: [
          for (final a in actions)
            Material(
              color: a.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: a.onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                  child: Row(
                    children: [
                      Icon(a.icon, color: a.color, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          a.label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: a.color.withValues(alpha: 0.95)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _feeOverviewCard(BuildContext context, Map<String, dynamic> fees) {
    final pct = (fees['paidPercent'] as num?)?.toInt() ?? 76;
    final total = (fees['totalFees'] as num?)?.toDouble() ?? 380000;
    final full = (fees['fullPaidStudents'] as num?)?.toInt() ?? 0;
    final partial = (fees['partialPaidStudents'] as num?)?.toInt() ?? 0;
    final pending = (fees['pendingStudents'] as num?)?.toInt() ?? 0;
    return SchoolDashCard(
      title: 'Fee Collection Overview',
      child: Row(
        children: [
          SizedBox(
            width: 120,
            height: 120,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(value: pct / 100, strokeWidth: 10, backgroundColor: const Color(0xFFE2E8F0), color: const Color(0xFF6366F1)),
                Text('$pct%', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
              ],
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Total Collected', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: const Color(0xFF64748B))),
                Text(money(total), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                _feeStat('Full Paid', full, const Color(0xFF22C55E)),
                _feeStat('Partial Paid', partial, const Color(0xFFF97316)),
                _feeStat('Pending', pending, const Color(0xFFEF4444)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _feeStat(String label, int count, Color c) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Text('$label: $count', style: const TextStyle(fontSize: 13)),
        ],
      ),
    );
  }

  Widget _topStudentsCard(BuildContext context, List<Map<String, dynamic>> studentList) {
    final rows = studentList.take(5).toList();
    return SchoolDashCard(
      title: 'Top Performing Students',
      child: Column(
        children: [
          Row(
            children: const [
              SizedBox(width: 36, child: Text('Rank', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Color(0xFF64748B)))),
              Expanded(flex: 3, child: Text('Student Name', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Color(0xFF64748B)))),
              Expanded(child: Text('Class', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Color(0xFF64748B)))),
              Expanded(child: Text('Avg. Score', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Color(0xFF64748B)))),
            ],
          ),
          const Divider(height: 16),
          if (rows.isEmpty)
            const Text('Add students to see performance rankings')
          else
            for (var i = 0; i < rows.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    SizedBox(width: 36, child: Text('${i + 1}', style: TextStyle(fontWeight: FontWeight.bold, color: _medalColor(i)))),
                    Expanded(flex: 3, child: Text(rows[i]['fullName']?.toString() ?? 'Student', style: const TextStyle(fontSize: 13))),
                    Expanded(child: Text(rows[i]['className']?.toString() ?? '—', style: const TextStyle(fontSize: 12))),
                    Expanded(child: Text('${92 - i * 2}%', style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF22C55E)))),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Color _medalColor(int index) {
    return switch (index) {
      0 => const Color(0xFFEAB308),
      1 => const Color(0xFF94A3B8),
      2 => const Color(0xFFCD7F32),
      _ => const Color(0xFF64748B),
    };
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.trend,
    required this.color,
    this.liveNow = false,
  });
  final IconData icon;
  final String label;
  final String value;
  final String trend;
  final Color color;
  final bool liveNow;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        DashboardStatCard(icon: icon, label: label, value: value, subtitle: '$trend vs last week', color: color),
        if (liveNow)
          const Positioned(
            top: 10,
            right: 10,
            child: LiveNowDot(size: 10),
          ),
      ],
    );
  }
}

class _Activity {
  _Activity(this.icon, this.title, this.subtitle, this.color, {this.route});
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final String? route;
}

class _QuickAction {
  _QuickAction(this.label, this.icon, this.color, this.onTap);
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
}

class _GrowthLinePainter extends CustomPainter {
  _GrowthLinePainter({required this.totalStudents});
  final int totalStudents;

  @override
  void paint(Canvas canvas, Size size) {
    final base = totalStudents > 0 ? totalStudents.toDouble() : 2400;
    final series = [
      [0.82, 0.84, 0.86, 0.88, 0.90, 0.93, 0.96],
      [0.75, 0.76, 0.78, 0.80, 0.82, 0.84, 0.86],
      [0.05, 0.06, 0.07, 0.08, 0.09, 0.10, 0.12],
    ];
    final colors = [const Color(0xFF6366F1), const Color(0xFF22C55E), const Color(0xFFA855F7)];
    for (var s = 0; s < series.length; s++) {
      final path = Path();
      final pts = series[s];
      for (var i = 0; i < pts.length; i++) {
        final x = size.width * (i / (pts.length - 1));
        final y = size.height * (1 - pts[i] * (base > 100 ? 0.95 : 1));
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, Paint()..color = colors[s]..strokeWidth = 2.5..style = PaintingStyle.stroke);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

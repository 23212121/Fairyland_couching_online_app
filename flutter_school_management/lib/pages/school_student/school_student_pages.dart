import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../widgets.dart';
import '../school/school_events_page.dart';
import '../school/school_homework_page.dart';
import '../school/school_theme.dart';

Map<String, dynamic> schoolMap(dynamic raw) => raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};

List<Map<String, dynamic>> schoolMaps(dynamic raw) => [
      for (final item in raw as List? ?? [])
        if (item is Map) Map<String, dynamic>.from(item),
    ];

bool schoolOnDay(String? days, String today) {
  if (days == null || days.trim().isEmpty) return today != 'SAT' && today != 'SUN';
  return days.toUpperCase().contains(today);
}

Color schoolSubjectColor(String name) {
  const palette = [Color(0xFF2563EB), Color(0xFF0F766E), Color(0xFF7C3AED), Color(0xFFD97706), Color(0xFFDB2777), Color(0xFF0891B2)];
  return palette[name.hashCode.abs() % palette.length];
}

Color schoolStatusColor(String status) {
  switch (status.toUpperCase()) {
    case 'PRESENT':
    case 'COMPLETED':
    case 'APPROVED':
    case 'PAID':
    case 'REVIEWED':
      return SchoolTheme.presentGreen;
    case 'IN_PROGRESS':
    case 'SUBMITTED':
      return SchoolTheme.primaryBlue;
    case 'PENDING':
    case 'UPCOMING':
      return SchoolTheme.amber;
    case 'OVERDUE':
    case 'ABSENT':
    case 'REJECTED':
      return SchoolTheme.absentRed;
    default:
      return SchoolTheme.slate;
  }
}

class SchoolSectionTitle extends StatelessWidget {
  const SchoolSectionTitle(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: SchoolTheme.navy));
  }
}

class SchoolKpiCard extends StatelessWidget {
  const SchoolKpiCard({
    super.key,
    required this.value,
    required this.label,
    required this.hint,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String value;
  final String label;
  final String hint;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 210,
      child: Material(
        color: Colors.white,
        elevation: 0,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: color),
                const SizedBox(height: 10),
                Text(value, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: color)),
                Text(label, style: const TextStyle(fontWeight: FontWeight.w800, color: SchoolTheme.navy)),
                Text(hint, style: const TextStyle(color: Color(0xFF64748B), fontSize: 12)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SchoolActionChip extends StatelessWidget {
  const SchoolActionChip(this.icon, this.label, this.onTap, {super.key});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: Icon(icon, size: 18, color: SchoolTheme.header),
      label: Text(label),
      onPressed: onTap,
      backgroundColor: Colors.white,
      side: BorderSide.none,
      elevation: 0,
    );
  }
}

class SchoolEmptyCard extends StatelessWidget {
  const SchoolEmptyCard(this.message, this.action, this.path, {super.key});
  final String message;
  final String action;
  final String path;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          Text(message, style: const TextStyle(color: Color(0xFF64748B))),
          TextButton(onPressed: () => context.go(path), child: Text(action)),
        ],
      ),
    );
  }
}

class SchoolInfoCard extends StatelessWidget {
  const SchoolInfoCard({super.key, required this.title, required this.detail, required this.icon, required this.color, this.onTap});
  final String title;
  final String detail;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: ListTile(
          onTap: onTap,
          leading: CircleAvatar(backgroundColor: color.withValues(alpha: 0.12), foregroundColor: color, child: Icon(icon)),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(detail),
          trailing: onTap == null ? null : const Icon(Icons.chevron_right),
        ),
      ),
    );
  }
}

class SchoolStatusBadge extends StatelessWidget {
  const SchoolStatusBadge(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final color = schoolStatusColor(status);
    final label = status.replaceAll('_', ' ').toLowerCase();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(99)),
      child: Text(label[0].toUpperCase() + label.substring(1), style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
    );
  }
}

class SchoolPeriodCard extends StatelessWidget {
  const SchoolPeriodCard({super.key, required this.period, this.current = false, this.next = false});
  final Map<String, dynamic> period;
  final bool current;
  final bool next;

  @override
  Widget build(BuildContext context) {
    final color = schoolSubjectColor(period['subjectName']?.toString() ?? '');
    final label = current ? 'Ongoing' : next ? 'Next class' : 'Upcoming';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: current ? Border.all(color: color, width: 1.6) : null,
        ),
        child: ListTile(
          leading: CircleAvatar(backgroundColor: color.withValues(alpha: 0.15), foregroundColor: color, child: const Icon(Icons.menu_book_outlined)),
          title: Text(period['subjectName']?.toString() ?? 'Class', style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text(
            '${formatClockTime(period['startTime'])} – ${formatClockTime(period['endTime'])}'
            '${period['room'] == null || period['room'].toString().isEmpty ? '' : ' · ${period['room']}'}\n'
            '${period['teacherName'] ?? 'Teacher'}',
          ),
          isThreeLine: true,
          trailing: SchoolStatusBadge(label.toUpperCase().replaceAll(' ', '_')),
        ),
      ),
    );
  }
}

class SchoolNoticeCard extends StatelessWidget {
  const SchoolNoticeCard({super.key, required this.notice, this.compact = false, this.onTap, this.onArchive});
  final Map<String, dynamic> notice;
  final bool compact;
  final VoidCallback? onTap;
  final VoidCallback? onArchive;

  @override
  Widget build(BuildContext context) {
    final unread = notice['read'] != true;
    final category = notice['category']?.toString() ?? 'ANNOUNCEMENTS';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: unread ? const Color(0xFFF0FDFA) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: ListTile(
          onTap: onTap,
          leading: CircleAvatar(
            backgroundColor: schoolSubjectColor(category).withValues(alpha: 0.15),
            foregroundColor: schoolSubjectColor(category),
            child: Icon(_noticeIcon(category)),
          ),
          title: Text(notice['title']?.toString() ?? 'Notification', style: TextStyle(fontWeight: unread ? FontWeight.w800 : FontWeight.w600)),
          subtitle: Text('${notice['body'] ?? ''}\n${relativeTime(notice['createdAt'])} · $category'),
          isThreeLine: !compact,
          trailing: unread
              ? Container(width: 10, height: 10, decoration: const BoxDecoration(color: SchoolTheme.header, shape: BoxShape.circle))
              : IconButton(icon: const Icon(Icons.delete_outline, size: 18), onPressed: onArchive),
        ),
      ),
    );
  }

  IconData _noticeIcon(String category) {
    switch (category) {
      case 'HOMEWORK':
        return Icons.assignment_outlined;
      case 'EXAMINATION':
        return Icons.fact_check_outlined;
      case 'ATTENDANCE':
        return Icons.event_available_outlined;
      case 'TIMETABLE':
        return Icons.schedule_outlined;
      case 'FEES':
        return Icons.payments_outlined;
      case 'EVENTS':
        return Icons.celebration_outlined;
      case 'MESSAGES':
        return Icons.chat_bubble_outline;
      default:
        return Icons.campaign_outlined;
    }
  }
}

class SchoolStudentSkeleton extends StatelessWidget {
  const SchoolStudentSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: SchoolTheme.pageBg,
      child: Center(child: CircularProgressIndicator()),
    );
  }
}

class _PortalPage extends ConsumerStatefulWidget {
  const _PortalPage({required this.builder});
  final Widget Function(BuildContext, Map<String, dynamic>, Future<void> Function()) builder;

  @override
  ConsumerState<_PortalPage> createState() => _PortalPageState();
}

class _PortalPageState extends ConsumerState<_PortalPage> {
  Map<String, dynamic> data = {};
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final loaded = await ref.read(apiProvider).schoolStudentPortal();
      if (!mounted) return;
      setState(() {
        data = loaded;
        loading = false;
        error = null;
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
    if (loading && data.isEmpty) return const SchoolStudentSkeleton();
    return ColoredBox(
      color: SchoolTheme.pageBg,
      child: RefreshIndicator(
        onRefresh: load,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (error != null) Text(error!, style: const TextStyle(color: AppColors.error)),
              widget.builder(context, data, load),
            ],
          ),
        ),
      ),
    );
  }
}

class SchoolStudentTimetablePage extends ConsumerStatefulWidget {
  const SchoolStudentTimetablePage({super.key});

  @override
  ConsumerState<SchoolStudentTimetablePage> createState() => _SchoolStudentTimetablePageState();
}

class _SchoolStudentTimetablePageState extends ConsumerState<SchoolStudentTimetablePage> {
  String view = 'Today';
  DateTime day = DateTime.now();

  @override
  Widget build(BuildContext context) {
    return _PortalPage(
      builder: (context, data, _) {
        final periods = schoolMaps(data['timetable']);
        final current = schoolMap(data['currentClass']);
        final next = schoolMap(data['nextClass']);
        final code = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'][day.weekday - 1];
        final shown = periods.where((row) => schoolOnDay(row['days']?.toString(), code)).toList();
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SchoolSectionTitle('Class timetable'),
            const SizedBox(height: 4),
            Text(formatLongDate(day), style: const TextStyle(color: Color(0xFF64748B))),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                for (final item in ['Today', 'Weekly', 'Upcoming'])
                  ChoiceChip(label: Text(item), selected: view == item, onSelected: (_) => setState(() => view = item)),
              ],
            ),
            const SizedBox(height: 12),
            if (view == 'Weekly')
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var i = 1; i <= 5; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'][i - 1]),
                          selected: day.weekday == i,
                          onSelected: (_) {
                            final now = DateTime.now();
                            setState(() => day = now.subtract(Duration(days: now.weekday - i)));
                          },
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            if (shown.isEmpty)
              const SchoolEmptyCard('No class is scheduled for this day.', 'Open calendar', '/school/student/calendar')
            else
              for (final period in shown)
                SchoolPeriodCard(
                  period: period,
                  current: current['startTime'] == period['startTime'] && current['subjectName'] == period['subjectName'],
                  next: next['startTime'] == period['startTime'] && next['subjectName'] == period['subjectName'],
                ),
          ],
        );
      },
    );
  }
}

class SchoolStudentActivitiesPage extends ConsumerStatefulWidget {
  const SchoolStudentActivitiesPage({super.key});

  @override
  ConsumerState<SchoolStudentActivitiesPage> createState() => _SchoolStudentActivitiesPageState();
}

class _SchoolStudentActivitiesPageState extends ConsumerState<SchoolStudentActivitiesPage> {
  String category = 'ALL';
  String status = 'ALL';

  @override
  Widget build(BuildContext context) {
    return _PortalPage(
      builder: (context, data, _) {
        final rows = schoolMaps(data['activities']).where((row) {
          final okCat = category == 'ALL' || row['category'] == category;
          final okStatus = status == 'ALL' || row['status'] == status;
          return okCat && okStatus;
        }).toList();
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SchoolSectionTitle('My activities'),
            const SizedBox(height: 4),
            const Text('Track homework, exams, attendance, fees and school events in one timeline.', style: TextStyle(color: Color(0xFF64748B))),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in ['ALL', 'HOMEWORK', 'EXAMINATION', 'ATTENDANCE', 'TIMETABLE', 'FEES', 'EVENTS'])
                  ChoiceChip(label: Text(item == 'ALL' ? 'All' : item[0] + item.substring(1).toLowerCase()), selected: category == item, onSelected: (_) => setState(() => category = item)),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final item in ['ALL', 'UPCOMING', 'PENDING', 'IN_PROGRESS', 'SUBMITTED', 'COMPLETED', 'OVERDUE', 'REVIEWED'])
                  FilterChip(label: Text(item == 'ALL' ? 'Any status' : item.replaceAll('_', ' ').toLowerCase()), selected: status == item, onSelected: (_) => setState(() => status = item)),
              ],
            ),
            const SizedBox(height: 16),
            if (rows.isEmpty)
              const SchoolEmptyCard('No activities in this filter.', 'Back to dashboard', '/school/student')
            else
              for (final row in rows)
                SchoolInfoCard(
                  title: row['title']?.toString() ?? 'Activity',
                  detail: '${row['detail'] ?? ''} · ${row['day'] ?? ''}',
                  icon: Icons.timeline_outlined,
                  color: schoolStatusColor(row['status']?.toString() ?? ''),
                  onTap: () => context.go(row['link']?.toString() ?? '/school/student'),
                ),
          ],
        );
      },
    );
  }
}

class SchoolStudentNotificationsPage extends ConsumerStatefulWidget {
  const SchoolStudentNotificationsPage({super.key});

  @override
  ConsumerState<SchoolStudentNotificationsPage> createState() => _SchoolStudentNotificationsPageState();
}

class _SchoolStudentNotificationsPageState extends ConsumerState<SchoolStudentNotificationsPage> {
  List<Map<String, dynamic>> items = [];
  bool loading = true;
  String? error;
  String category = 'ALL';
  String query = '';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final rows = await ref.read(apiProvider).schoolStudentNotifications();
      if (!mounted) return;
      setState(() {
        items = rows;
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

  List<Map<String, dynamic>> get filtered {
    return items.where((row) {
      final cat = category == 'ALL' || row['category'] == category;
      final text = '${row['title']} ${row['body']}'.toLowerCase();
      return cat && (query.isEmpty || text.contains(query.toLowerCase()));
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const SchoolStudentSkeleton();
    final groups = <String, List<Map<String, dynamic>>>{'Today': [], 'Yesterday': [], 'Earlier': []};
    for (final row in filtered) {
      final label = _group(row['createdAt']);
      groups[label]!.add(row);
    }
    return ColoredBox(
      color: SchoolTheme.pageBg,
      child: RefreshIndicator(
        onRefresh: load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Row(
              children: [
                const Expanded(child: SchoolSectionTitle('Notification centre')),
                TextButton(onPressed: () async {
                  await ref.read(apiProvider).readAllSchoolStudentNotifications();
                  await load();
                }, child: const Text('Mark all read')),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              decoration: const InputDecoration(hintText: 'Search notifications', prefixIcon: Icon(Icons.search), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderSide: BorderSide.none, borderRadius: BorderRadius.all(Radius.circular(14)))),
              onChanged: (value) => setState(() => query = value),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in ['ALL', 'ACADEMIC', 'HOMEWORK', 'EXAMINATION', 'ATTENDANCE', 'TIMETABLE', 'FEES', 'EVENTS', 'ANNOUNCEMENTS', 'MESSAGES'])
                  ChoiceChip(label: Text(item == 'ALL' ? 'All' : item[0] + item.substring(1).toLowerCase()), selected: category == item, onSelected: (_) => setState(() => category = item)),
              ],
            ),
            if (error != null) ...[const SizedBox(height: 8), Text(error!, style: const TextStyle(color: AppColors.error))],
            const SizedBox(height: 16),
            if (filtered.isEmpty)
              const SchoolEmptyCard('No notifications in this category.', 'Back to dashboard', '/school/student')
            else
              for (final group in groups.entries)
                if (group.value.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8, top: 8),
                    child: Text(group.key, style: const TextStyle(fontWeight: FontWeight.w800, color: SchoolTheme.navy)),
                  ),
                  for (final notice in group.value)
                    SchoolNoticeCard(
                      notice: notice,
                      onTap: () async {
                        if (notice['id'] != null) {
                          await ref.read(apiProvider).readSchoolStudentNotification(notice['id'].toString());
                        }
                        if (!context.mounted) return;
                        context.go(notice['link']?.toString() ?? '/school/student');
                      },
                      onArchive: notice['id'] == null
                          ? null
                          : () async {
                              await ref.read(apiProvider).archiveSchoolStudentNotification(notice['id'].toString());
                              await load();
                            },
                    ),
                ],
          ],
        ),
      ),
    );
  }

  String _group(dynamic value) {
    final parsed = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (parsed == null) return 'Earlier';
    final now = DateTime.now();
    if (now.year == parsed.year && now.month == parsed.month && now.day == parsed.day) return 'Today';
    final y = now.subtract(const Duration(days: 1));
    if (y.year == parsed.year && y.month == parsed.month && y.day == parsed.day) return 'Yesterday';
    return 'Earlier';
  }
}

class SchoolStudentAttendancePage extends StatelessWidget {
  const SchoolStudentAttendancePage({super.key});

  @override
  Widget build(BuildContext context) {
    return _PortalPage(
      builder: (context, data, reload) {
        final rows = schoolMaps(data['attendance']);
        final leave = schoolMaps(data['leave']);
        final percent = data['attendancePercent'] ?? 0;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SchoolSectionTitle('Attendance'),
            const SizedBox(height: 10),
            SchoolKpiCard(value: '$percent%', label: 'Attendance', hint: data['todayAttendance'] == 'PRESENT' ? 'Present today' : 'Keep above 75%', icon: Icons.favorite_outline, color: percent < 75 ? SchoolTheme.absentRed : SchoolTheme.presentGreen, onTap: () {}),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => _applyLeave(context, reload),
              icon: const Icon(Icons.event_busy_outlined),
              label: const Text('Apply for leave'),
            ),
            const SizedBox(height: 16),
            const Text('Leave applications', style: TextStyle(fontWeight: FontWeight.w800)),
            if (leave.isEmpty)
              const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('No leave requests yet.', style: TextStyle(color: Color(0xFF64748B))))
            else
              for (final row in leave)
                SchoolInfoCard(
                  title: '${row['leaveType']} · ${row['status']}',
                  detail: '${row['fromDate']} to ${row['toDate']}',
                  icon: Icons.event_busy_outlined,
                  color: schoolStatusColor(row['status']?.toString() ?? ''),
                ),
            const SizedBox(height: 16),
            const Text('Daily history', style: TextStyle(fontWeight: FontWeight.w800)),
            for (final row in rows)
              ListTile(
                leading: Icon(row['present'] == true ? Icons.check_circle : Icons.cancel, color: row['present'] == true ? SchoolTheme.presentGreen : SchoolTheme.absentRed),
                title: Text(row['day']?.toString() ?? ''),
                trailing: SchoolStatusBadge(row['status']?.toString() ?? (row['present'] == true ? 'PRESENT' : 'ABSENT')),
              ),
          ],
        );
      },
    );
  }

  Future<void> _applyLeave(BuildContext context, Future<void> Function() reload) async {
    final reason = TextEditingController();
    var type = 'CASUAL';
    var from = DateTime.now();
    var to = DateTime.now();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Apply for leave'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: type,
                  items: const [
                    DropdownMenuItem(value: 'CASUAL', child: Text('Casual')),
                    DropdownMenuItem(value: 'SICK', child: Text('Sick')),
                    DropdownMenuItem(value: 'EMERGENCY', child: Text('Emergency')),
                  ],
                  onChanged: (value) => setLocal(() => type = value ?? type),
                  decoration: const InputDecoration(labelText: 'Leave type'),
                ),
                const SizedBox(height: 8),
                TextField(controller: reason, decoration: const InputDecoration(labelText: 'Reason'), maxLines: 3),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Submit')),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await ProviderScope.containerOf(context).read(apiProvider).applySchoolStudentLeave({
        'leaveType': type,
        'fromDate': from.toIso8601String().split('T').first,
        'toDate': to.toIso8601String().split('T').first,
        'reason': reason.text.trim(),
      });
      await reload();
    } catch (err) {
      if (context.mounted) showMessage(context, errorText(err));
    }
  }
}

class SchoolStudentCalendarPage extends StatelessWidget {
  const SchoolStudentCalendarPage({super.key});

  @override
  Widget build(BuildContext context) {
    return _PortalPage(
      builder: (context, data, _) {
        final rows = schoolMaps(data['calendar']);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SchoolSectionTitle('My calendar'),
            const SizedBox(height: 4),
            const Text('Classes, homework, exams, fees, holidays and events.', style: TextStyle(color: Color(0xFF64748B))),
            const SizedBox(height: 16),
            if (rows.isEmpty)
              const SchoolEmptyCard('Nothing on the calendar yet.', 'Open timetable', '/school/student/timetable')
            else
              for (final row in rows)
                SchoolInfoCard(
                  title: row['title']?.toString() ?? 'Item',
                  detail: '${row['day'] ?? ''} · ${row['category'] ?? ''}',
                  icon: Icons.calendar_month_outlined,
                  color: schoolSubjectColor(row['category']?.toString() ?? ''),
                  onTap: () => context.go(row['link']?.toString() ?? '/school/student'),
                ),
          ],
        );
      },
    );
  }
}

class SchoolStudentFeesPage extends StatelessWidget {
  const SchoolStudentFeesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return _PortalPage(
      builder: (context, data, _) {
        final fees = schoolMaps(data['fees']);
        final summary = schoolMap(data['feeSummary']);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SchoolSectionTitle('Fees & payments'),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SchoolKpiCard(value: '₹${summary['total'] ?? 0}', label: 'Total fees', hint: 'This year', icon: Icons.account_balance_wallet_outlined, color: SchoolTheme.navy, onTap: () {}),
                SchoolKpiCard(value: '₹${summary['paid'] ?? 0}', label: 'Paid', hint: 'Received', icon: Icons.verified_outlined, color: SchoolTheme.paidGreen, onTap: () {}),
                SchoolKpiCard(value: '₹${summary['pending'] ?? 0}', label: 'Pending', hint: summary['nextDueMonth'] == null ? 'No dues' : 'Due ${summary['nextDueMonth']}', icon: Icons.pending_outlined, color: SchoolTheme.orange, onTap: () {}),
              ],
            ),
            const SizedBox(height: 16),
            for (final row in fees)
              SchoolInfoCard(
                title: '₹${row['amount']} · ${row['month']}',
                detail: row['paid'] == true ? 'Paid' : 'Due',
                icon: Icons.payments_outlined,
                color: row['paid'] == true ? SchoolTheme.paidGreen : SchoolTheme.amber,
              ),
          ],
        );
      },
    );
  }
}

class SchoolStudentExamsPage extends StatelessWidget {
  const SchoolStudentExamsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return _PortalPage(
      builder: (context, data, _) {
        final exams = schoolMaps(data['exams']);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SchoolSectionTitle('Examinations & results'),
            const SizedBox(height: 8),
            const Text('Upcoming papers, marks and report cards appear here when your school publishes them.', style: TextStyle(color: Color(0xFF64748B))),
            const SizedBox(height: 16),
            if (exams.isEmpty)
              const SchoolEmptyCard('No examinations published yet.', 'Open calendar', '/school/student/calendar')
            else
              for (final exam in exams)
                SchoolInfoCard(
                  title: exam['title']?.toString() ?? 'Examination',
                  detail: '${exam['eventDate'] ?? ''} · ${exam['description'] ?? ''}',
                  icon: Icons.fact_check_outlined,
                  color: SchoolTheme.primaryBlue,
                ),
          ],
        );
      },
    );
  }
}

class SchoolStudentSubjectsPage extends StatelessWidget {
  const SchoolStudentSubjectsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return _PortalPage(
      builder: (context, data, _) {
        final subjects = schoolMaps(data['subjects']);
        final classInfo = schoolMap(data['classInfo']);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SchoolSectionTitle('Subjects & learning'),
            const SizedBox(height: 4),
            Text('${classInfo['className'] ?? ''} · Section ${classInfo['sectionName'] ?? ''}', style: const TextStyle(color: Color(0xFF64748B))),
            const SizedBox(height: 16),
            if (subjects.isEmpty)
              const SchoolEmptyCard('No subjects assigned yet.', 'Open class timetable', '/school/student/timetable')
            else
              for (final subject in subjects)
                SchoolInfoCard(
                  title: subject['subjectName']?.toString() ?? 'Subject',
                  detail: '${subject['subjectCode'] ?? ''} · ${subject['weeklyPeriods'] ?? 0} periods / week',
                  icon: Icons.menu_book_outlined,
                  color: schoolSubjectColor(subject['subjectName']?.toString() ?? ''),
                ),
          ],
        );
      },
    );
  }
}

class SchoolStudentAchievementsPage extends StatelessWidget {
  const SchoolStudentAchievementsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return _PortalPage(
      builder: (context, data, _) {
        final rows = schoolMaps(data['notices']).where((row) => row['category'] == 'ACADEMIC').toList();
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SchoolSectionTitle('Achievements'),
            const SizedBox(height: 8),
            if (rows.isEmpty)
              const SchoolEmptyCard('Certificates and awards will appear here.', 'Back to dashboard', '/school/student')
            else
              for (final row in rows)
                SchoolInfoCard(
                  title: row['title']?.toString() ?? 'Achievement',
                  detail: row['body']?.toString() ?? '',
                  icon: Icons.emoji_events_outlined,
                  color: SchoolTheme.amber,
                ),
          ],
        );
      },
    );
  }
}

class SchoolStudentMessagesPage extends StatelessWidget {
  const SchoolStudentMessagesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return _PortalPage(
      builder: (context, data, _) {
        final teachers = <String, Map<String, dynamic>>{};
        for (final row in schoolMaps(data['timetable'])) {
          final id = row['teacherId']?.toString();
          if (id == null || id.isEmpty) continue;
          teachers[id] = row;
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SchoolSectionTitle('Messages'),
            const SizedBox(height: 8),
            const Text('Ask your class teachers about homework, attendance or lessons.', style: TextStyle(color: Color(0xFF64748B))),
            const SizedBox(height: 16),
            if (teachers.isEmpty)
              const SchoolEmptyCard('Teacher contacts appear after your timetable is published.', 'Open helpdesk', '/menu/helpdesk')
            else
              for (final teacher in teachers.values)
                SchoolInfoCard(
                  title: teacher['teacherName']?.toString() ?? 'Teacher',
                  detail: teacher['subjectName']?.toString() ?? '',
                  icon: Icons.chat_bubble_outline,
                  color: SchoolTheme.teal,
                  onTap: () => context.go('/menu/helpdesk'),
                ),
          ],
        );
      },
    );
  }
}

class SchoolStudentProfilePage extends ConsumerWidget {
  const SchoolStudentProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    return _PortalPage(
      builder: (context, data, _) {
        final classInfo = schoolMap(data['classInfo']);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 42,
              backgroundColor: SchoolTheme.tealLight.withValues(alpha: 0.35),
              foregroundColor: SchoolTheme.header,
              child: Text((session.fullName ?? 'S').substring(0, 1).toUpperCase(), style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(height: 12),
            Text(session.fullName ?? 'Student', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: SchoolTheme.navy)),
            Text(session.email ?? '', style: const TextStyle(color: Color(0xFF64748B))),
            const SizedBox(height: 16),
            SchoolInfoCard(title: 'Class', detail: classInfo['className']?.toString() ?? '—', icon: Icons.class_outlined, color: SchoolTheme.primaryBlue),
            SchoolInfoCard(title: 'Section', detail: classInfo['sectionName']?.toString() ?? '—', icon: Icons.layers_outlined, color: SchoolTheme.teal),
            SchoolInfoCard(title: 'Academic year', detail: classInfo['academicYear']?.toString() ?? '—', icon: Icons.calendar_today_outlined, color: SchoolTheme.orange),
            SchoolInfoCard(title: 'Student ID', detail: session.publicId ?? session.userId ?? '—', icon: Icons.badge_outlined, color: SchoolTheme.navy),
          ],
        );
      },
    );
  }
}

class SchoolStudentHomeworkPage extends StatelessWidget {
  const SchoolStudentHomeworkPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const SchoolHomeworkPage();
  }
}

class SchoolStudentEventsPage extends StatelessWidget {
  const SchoolStudentEventsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const SchoolEventsPage();
  }
}

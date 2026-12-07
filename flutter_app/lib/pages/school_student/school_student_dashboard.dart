import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../widgets.dart';
import '../school/school_theme.dart';
import 'school_student_pages.dart';

class SchoolStudentDashboard extends ConsumerStatefulWidget {
  const SchoolStudentDashboard({super.key});

  @override
  ConsumerState<SchoolStudentDashboard> createState() => _SchoolStudentDashboardState();
}

class _SchoolStudentDashboardState extends ConsumerState<SchoolStudentDashboard> {
  Map<String, dynamic> data = {};
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = data.isEmpty;
      error = null;
    });
    try {
      final loaded = await ref.read(apiProvider).schoolStudentPortal();
      if (!mounted) return;
      setState(() {
        data = loaded;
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
    final session = ref.watch(sessionProvider);
    final classInfo = schoolMap(data['classInfo']);
    final notices = schoolMaps(data['notices']);
    final timetable = schoolMaps(data['timetable']);
    final events = schoolMaps(data['events']);
    final current = schoolMap(data['currentClass']);
    final next = schoolMap(data['nextClass']);
    final fees = schoolMap(data['feeSummary']);
    final todayCode = _dayCode(DateTime.now());
    final todayPeriods = timetable.where((row) => schoolOnDay(row['days']?.toString(), todayCode)).toList();
    if (loading && data.isEmpty) {
      return const SchoolStudentSkeleton();
    }
    return ColoredBox(
      color: SchoolTheme.pageBg,
      child: RefreshIndicator(
        onRefresh: load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Text('Good ${_greeting()}, ${session.fullName?.split(' ').first ?? 'Student'}',
                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: SchoolTheme.navy)),
            const SizedBox(height: 4),
            Text(
              [
                if (classInfo['className'] != null) classInfo['className'],
                if (classInfo['sectionName'] != null) 'Section ${classInfo['sectionName']}',
                if (classInfo['academicYear'] != null) classInfo['academicYear'],
              ].join(' · ').ifEmpty('Your class details will appear once assigned.'),
              style: const TextStyle(color: Color(0xFF64748B), fontWeight: FontWeight.w600),
            ),
            Text(formatLongDate(DateTime.now()), style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13)),
            if (error != null) ...[
              const SizedBox(height: 12),
              Text(error!, style: const TextStyle(color: AppColors.error)),
            ],
            const SizedBox(height: 18),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SchoolKpiCard(
                  value: '${data['attendancePercent'] ?? 0}%',
                  label: 'Attendance',
                  hint: data['todayAttendance'] == 'PRESENT' ? 'Present today' : 'Monthly attendance',
                  icon: Icons.favorite_outline,
                  color: SchoolTheme.presentGreen,
                  onTap: () => context.go('/school/student/attendance'),
                ),
                SchoolKpiCard(
                  value: '${data['homeworkOpen'] ?? 0}'.padLeft(2, '0'),
                  label: 'Assignments',
                  hint: 'Pending submissions',
                  icon: Icons.assignment_outlined,
                  color: SchoolTheme.orange,
                  onTap: () => context.go('/school/student/homework'),
                ),
                SchoolKpiCard(
                  value: '${schoolMaps(data['exams']).length}'.padLeft(2, '0'),
                  label: 'Examinations',
                  hint: 'Upcoming exams',
                  icon: Icons.fact_check_outlined,
                  color: SchoolTheme.primaryBlue,
                  onTap: () => context.go('/school/student/exams'),
                ),
                SchoolKpiCard(
                  value: '${data['unreadNotices'] ?? 0}'.padLeft(2, '0'),
                  label: 'Notifications',
                  hint: 'Unread updates',
                  icon: Icons.notifications_none_outlined,
                  color: const Color(0xFF7C3AED),
                  onTap: () => context.go('/school/student/notifications'),
                ),
              ],
            ),
            const SizedBox(height: 22),
            const SchoolSectionTitle('Quick actions'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                SchoolActionChip(Icons.schedule_outlined, 'View Timetable', () => context.go('/school/student/timetable')),
                SchoolActionChip(Icons.upload_outlined, 'Submit Homework', () => context.go('/school/student/homework')),
                SchoolActionChip(Icons.event_available_outlined, 'Check Attendance', () => context.go('/school/student/attendance')),
                SchoolActionChip(Icons.emoji_events_outlined, 'View Results', () => context.go('/school/student/exams')),
                SchoolActionChip(Icons.payments_outlined, 'Pay Fees', () => context.go('/school/student/fees')),
                SchoolActionChip(Icons.folder_outlined, 'Study Materials', () => context.go('/school/student/subjects')),
                SchoolActionChip(Icons.chat_outlined, 'Contact Teacher', () => context.go('/school/student/messages')),
                SchoolActionChip(Icons.event_busy_outlined, 'Apply for Leave', () => context.go('/school/student/attendance')),
              ],
            ),
            const SizedBox(height: 22),
            const SchoolSectionTitle("Today's timetable"),
            const SizedBox(height: 10),
            if (todayPeriods.isEmpty)
              const SchoolEmptyCard('No class is scheduled for today.', 'Open weekly timetable', '/school/student/timetable')
            else
              for (final period in todayPeriods)
                SchoolPeriodCard(
                  period: period,
                  current: current['subjectName'] == period['subjectName'] && current['startTime'] == period['startTime'],
                  next: next['subjectName'] == period['subjectName'] && next['startTime'] == period['startTime'],
                ),
            const SizedBox(height: 22),
            Row(
              children: [
                const Expanded(child: SchoolSectionTitle('Recent notifications')),
                TextButton(onPressed: () => context.go('/school/student/notifications'), child: const Text('View all')),
              ],
            ),
            if (notices.isEmpty)
              const SchoolEmptyCard('No notifications yet.', 'Open notification centre', '/school/student/notifications')
            else
              for (final notice in notices.take(4))
                SchoolNoticeCard(notice: notice, compact: true),
            const SizedBox(height: 22),
            const SchoolSectionTitle('Fees & events'),
            const SizedBox(height: 10),
            SchoolInfoCard(
              title: fees['pending'] == 0 || fees['pending'] == '0' || fees['pending'] == 0.0
                  ? 'Fees are clear'
                  : '₹${fees['pending'] ?? 0} pending',
              detail: fees['nextDueMonth'] == null ? 'No upcoming dues' : 'Next due ${fees['nextDueMonth']}',
              icon: Icons.payments_outlined,
              color: SchoolTheme.paidGreen,
              onTap: () => context.go('/school/student/fees'),
            ),
            const SizedBox(height: 8),
            if (events.isEmpty)
              const SchoolEmptyCard('No upcoming school events.', 'Open calendar', '/school/student/calendar')
            else
              for (final event in events.take(3))
                SchoolInfoCard(
                  title: event['title']?.toString() ?? 'Event',
                  detail: '${event['eventDate'] ?? ''} · ${event['eventType'] ?? ''}',
                  icon: Icons.celebration_outlined,
                  color: SchoolTheme.orange,
                  onTap: () => context.go('/school/student/events'),
                ),
          ],
        ),
      ),
    );
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'morning';
    if (hour < 17) return 'afternoon';
    return 'evening';
  }
}

extension on String {
  String ifEmpty(String fallback) => trim().isEmpty ? fallback : this;
}

String _dayCode(DateTime day) {
  const codes = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
  return codes[day.weekday - 1];
}

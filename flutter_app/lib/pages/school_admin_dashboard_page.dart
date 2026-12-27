import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../widgets.dart';
import 'school/school_dashboard_header.dart';
import 'school/school_dashboard_widgets.dart';
import 'school/school_enterprise_charts.dart';
import 'school/school_theme.dart';

class SchoolAdminDashboardPage extends ConsumerStatefulWidget {
  const SchoolAdminDashboardPage({super.key});

  @override
  ConsumerState<SchoolAdminDashboardPage> createState() => _SchoolAdminDashboardPageState();
}

class _SchoolAdminDashboardPageState extends ConsumerState<SchoolAdminDashboardPage> {
  final _scroll = ScrollController();
  Map<String, dynamic>? data;
  List<Map<String, dynamic>> extraToday = [];
  List<Map<String, dynamic>> incompleteAssignments = [];
  int coachingSessionsToday = 0;
  bool loading = true;
  String? error;
  DateTime selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = data == null;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      final loaded = await api.schoolDashboard(date: selectedDate);
      var extras = <Map<String, dynamic>>[];
      var incomplete = <Map<String, dynamic>>[];
      var sessionsToday = 0;
      final day = '${selectedDate.year.toString().padLeft(4, '0')}-${selectedDate.month.toString().padLeft(2, '0')}-${selectedDate.day.toString().padLeft(2, '0')}';
      try {
        extras = (await api.extraClasses())
            .where((row) => row['sessionDate']?.toString() == day && row['status']?.toString() != 'CANCELLED')
            .toList();
      } catch (_) {}
      try {
        final catalog = await api.classCatalogDashboard();
        incomplete = [
          for (final row in catalog['incompleteAssignments'] as List? ?? [])
            if (row is Map) Map<String, dynamic>.from(row),
        ];
      } catch (_) {}
      try {
        final coaching = await api.coachingHome();
        final today = DateTime(selectedDate.year, selectedDate.month, selectedDate.day);
        for (final item in coaching['sessions'] as List? ?? []) {
          final start = DateTime.tryParse((item as Map)['startAt']?.toString() ?? '')?.toLocal();
          if (start != null && start.year == today.year && start.month == today.month && start.day == today.day) {
            sessionsToday++;
          }
        }
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        data = loaded;
        extraToday = extras;
        incompleteAssignments = incomplete;
        coachingSessionsToday = sessionsToday;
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

  Future<void> pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked == null) return;
    setState(() => selectedDate = picked);
    await load();
  }

  void openTeacherSegment(String status) => context.go('${SchoolTheme.managePrefix}/attendance');
  void openStudentSegment(String status) => context.go('${SchoolTheme.managePrefix}/attendance');
  void openFeeSegment(String status) => context.go('${SchoolTheme.managePrefix}/finance?status=$status');

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    if (!canSchoolDashboard(session.role)) {
      return const EmptyView(title: 'School access only', detail: 'Sign in as a teacher or administrator.');
    }
    final summary = Map<String, dynamic>.from(data?['summary'] as Map? ?? {});
    final schoolName = data?['schoolName']?.toString() ?? 'Fairyland School';
    final academicYear = data?['academicYear']?.toString() ?? '2026-27';
    final teacher = Map<String, dynamic>.from(data?['teacher'] as Map? ?? {});
    final teacherView = session.role == 'TEACHER';

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: Scrollbar(
        controller: _scroll,
        thumbVisibility: appUseDesktopScrollbar(context),
        trackVisibility: appUseDesktopScrollbar(context),
        interactive: true,
        child: ListView(
          controller: _scroll,
          primary: false,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
          SchoolDashboardHeader(
            session: session,
            schoolName: schoolName,
            academicYear: academicYear,
            selectedDate: selectedDate,
            onPickDate: pickDate,
            onYearChanged: (_) => load(),
          ),
          if (loading && data == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 80),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (error != null) ...[
                    Text(error!, style: const TextStyle(color: AppColors.error)),
                    const SizedBox(height: 12),
                  ],
                  _operationsStrip(context, teacherView),
                  const SizedBox(height: 16),
                  _todayPanel(context, teacherView),
                  const SizedBox(height: 16),
                  if (teacherView) ..._teacherDashboard(context, teacher) else ..._adminDashboard(context, summary),
                ],
              ),
            ),
        ],
        ),
      ),
    );
  }

  List<Widget> _adminDashboard(BuildContext context, Map<String, dynamic> summary) {
    return [
      _statsGrid(summary),
      const SizedBox(height: 16),
      LayoutBuilder(
        builder: (context, constraints) {
          final w = _paneWidth(context, constraints);
          final charts = [
            teacherAttendanceChart(context, data, onDateTap: pickDate, onSegment: openTeacherSegment),
            studentAttendanceChart(
              context,
              data,
              onDateTap: pickDate,
              onClassFilter: () => context.go('${SchoolTheme.managePrefix}/classes/dashboard'),
              onSegment: openStudentSegment,
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                feesDonutChart(context, data, onSegment: openFeeSegment),
                const SizedBox(height: 8),
                feesSummaryStrip(context, data),
              ],
            ),
          ];
          if (w >= 1100) {
            return SizedBox(
              width: w,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < charts.length; i++)
                      Expanded(child: Padding(padding: EdgeInsets.only(right: i < 2 ? 12 : 0), child: charts[i])),
                  ],
                ),
              ),
            );
          }
          if (w >= 720) {
            return SizedBox(
              width: w,
              child: Column(
                children: [
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: charts[0]),
                        const SizedBox(width: 12),
                        Expanded(child: charts[1]),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  charts[2],
                ],
              ),
            );
          }
          return SizedBox(
            width: w,
            child: Column(
              children: [
                charts[0],
                const SizedBox(height: 12),
                charts[1],
                const SizedBox(height: 12),
                charts[2],
              ],
            ),
          );
        },
      ),
      const SizedBox(height: 16),
      classTimetableCard(context, data),
    ];
  }

  List<Widget> _teacherDashboard(BuildContext context, Map<String, dynamic> teacher) {
    final total = (teacher['totalStudents'] as num?)?.toInt() ?? 0;
    final presentPct = (teacher['presentPercent'] as num?)?.toInt() ?? 0;
    final present = (teacher['presentCount'] as num?)?.toInt() ?? 0;
    final absent = (teacher['absentCount'] as num?)?.toInt() ?? 0;
    final pending = (teacher['pendingCount'] as num?)?.toInt() ?? 0;
    final working = teacher['workingHours']?.toString() ?? '0h 00m';
    final clockedIn = teacher['clockedIn'] == true;
    final clockIn = teacher['clockInTime']?.toString() ?? '—';
    final clockOut = teacher['clockOutTime']?.toString() ?? '—';
    final classesToday = (teacher['assignedClassesToday'] as num?)?.toInt() ?? 0;
    final classHours = teacher['assignedClassHours']?.toString() ?? '0h 00m';
    final extraAssigned = teacher['extraClassAssigned'] == true;
    final extraLabel = teacher['extraClassLabel']?.toString() ?? 'Not assigned';
    final extraCount = (teacher['extraClassCount'] as num?)?.toInt() ?? 0;
    final sections = [
      for (final item in teacher['sectionStudents'] as List? ?? [])
        if (item is Map) Map<String, dynamic>.from(item),
    ];
    return [
      Text(
        'Your assigned classes and sections only. Other teachers’ students are not shown.',
        style: TextStyle(color: Colors.grey.shade700),
      ),
      const SizedBox(height: 16),
      _teacherStatGrid(
        total: total,
        classesToday: classesToday,
        working: working,
        clockSubtitle: clockedIn ? '$clockIn – $clockOut' : 'Not clocked in',
        classHours: classHours,
        extraAssigned: extraAssigned,
        extraLabel: extraLabel,
        extraCount: extraCount,
      ),
      const SizedBox(height: 16),
      LayoutBuilder(
        builder: (context, c) {
          final width = _paneWidth(context, c);
          final stack = width < 800;
          final presentCard = EnterpriseDonutCard(
            title: 'Student present today',
            centerValue: '$presentPct%',
            centerLabel: 'Present',
            segments: [
              DonutSegmentData(label: 'Present', count: present, percent: presentPct, color: SchoolTheme.presentGreen),
              DonutSegmentData(
                label: 'Absent',
                count: absent,
                percent: total == 0 ? 0 : ((absent / total) * 100).round(),
                color: SchoolTheme.absentRed,
              ),
              DonutSegmentData(
                label: 'Not marked',
                count: pending,
                percent: total == 0 ? 0 : ((pending / total) * 100).round(),
                color: SchoolTheme.pendingGray,
              ),
            ],
          );
          final sectionCard = _sectionStudentCard(sections, total);
          if (stack) {
            return SizedBox(
              width: width,
              child: Column(children: [presentCard, const SizedBox(height: 12), sectionCard]),
            );
          }
          return SizedBox(
            width: width,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: presentCard),
                const SizedBox(width: 12),
                Expanded(child: sectionCard),
              ],
            ),
          );
        },
      ),
    ];
  }

  Widget _operationsStrip(BuildContext context, bool teacher) {
    final prefix = SchoolTheme.managePrefix;
    final actions = teacher
        ? [
            SchoolActionCard(icon: Icons.groups_outlined, label: 'Students', detail: 'Assigned only', color: SchoolTheme.primaryBlue, onTap: () => context.go('$prefix/classes/students')),
            SchoolActionCard(icon: Icons.fact_check_outlined, label: 'Attendance', detail: 'Mark today', color: SchoolTheme.emerald, onTap: () => context.go('$prefix/attendance')),
            SchoolActionCard(icon: Icons.groups_outlined, label: 'Batches', detail: 'Create batches, enroll students', color: SchoolTheme.teal, onTap: () => context.go('$prefix/batches')),
            SchoolActionCard(icon: Icons.class_outlined, label: 'Classes', detail: 'Programs & subjects', color: SchoolTheme.teal, onTap: () => context.go('$prefix/classes/dashboard')),
            SchoolActionCard(icon: Icons.event_available_outlined, label: 'Available', detail: 'Open classes', color: SchoolTheme.orange, onTap: () => context.go('$prefix/classes/available')),
            SchoolActionCard(icon: Icons.insights_outlined, label: 'Performance', detail: 'Assigned students', color: const Color(0xFF8B5CF6), onTap: () => context.go('$prefix/classes/performance')),
            SchoolActionCard(icon: Icons.play_circle_outline, label: 'Videos', detail: 'Subject library', color: const Color(0xFF2563EB), onTap: () => context.go('/menu/videos')),
            SchoolActionCard(icon: Icons.cloud_upload_outlined, label: 'Upload', detail: 'New lecture', color: SchoolTheme.orange, onTap: () => context.go('/menu/upload-video')),
            SchoolActionCard(icon: Icons.quiz_outlined, label: 'Tests', detail: 'Create or publish', color: const Color(0xFF8B5CF6), onTap: () => context.go('/tests')),
            SchoolActionCard(icon: Icons.menu_book_outlined, label: 'Homework', detail: 'Assign & grade', color: SchoolTheme.teal, onTap: () => context.go('$prefix/homework')),
            SchoolActionCard(icon: Icons.login, label: 'Clock in', detail: 'Working hours', color: SchoolTheme.navy, onTap: () => context.go('$prefix/clock-in')),
          ]
        : [
            SchoolActionCard(icon: Icons.groups_outlined, label: 'Students', detail: 'Admission & records', color: SchoolTheme.primaryBlue, onTap: () => context.go('$prefix/students')),
            SchoolActionCard(icon: Icons.fact_check_outlined, label: 'Attendance', detail: 'Staff & students', color: SchoolTheme.emerald, onTap: () => context.go('$prefix/attendance')),
            SchoolActionCard(icon: Icons.groups_outlined, label: 'Batches', detail: 'Create & enroll batches', color: SchoolTheme.teal, onTap: () => context.go('$prefix/batches')),
            SchoolActionCard(icon: Icons.class_outlined, label: 'Classes', detail: 'Programs & subjects', color: SchoolTheme.teal, onTap: () => context.go('$prefix/classes/dashboard')),
            SchoolActionCard(icon: Icons.event_available_outlined, label: 'Extra class', detail: 'Schedule a batch', color: SchoolTheme.orange, onTap: () => context.go('$prefix/classes/subjects')),
            SchoolActionCard(icon: Icons.assignment_ind_outlined, label: 'Assignments', detail: 'Teachers & conflicts', color: SchoolTheme.navy, onTap: () => context.go('$prefix/classes/assignments')),
            SchoolActionCard(icon: Icons.payments_outlined, label: 'Fees', detail: 'Collect & pending', color: SchoolTheme.paidGreen, onTap: () => context.go('$prefix/finance')),
            SchoolActionCard(icon: Icons.how_to_reg_outlined, label: 'Admissions', detail: 'New student', color: const Color(0xFF0EA5E9), onTap: () => context.go('$prefix/admissions')),
            SchoolActionCard(icon: Icons.play_circle_outline, label: 'Videos', detail: 'Coaching library', color: const Color(0xFF2563EB), onTap: () => context.go('/menu/videos')),
            SchoolActionCard(icon: Icons.quiz_outlined, label: 'Tests', detail: 'Exams & quizzes', color: const Color(0xFF8B5CF6), onTap: () => context.go('/tests')),
            SchoolActionCard(icon: Icons.menu_book_outlined, label: 'Homework', detail: 'Assign & review', color: SchoolTheme.teal, onTap: () => context.go('$prefix/homework')),
            SchoolActionCard(icon: Icons.event_outlined, label: 'Events', detail: 'Calendar & holidays', color: SchoolTheme.orange, onTap: () => context.go('$prefix/events')),
          ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('School operations', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: SchoolTheme.navy)),
        const SizedBox(height: 4),
        Text(
          teacher ? 'Work only on classes assigned to you.' : 'Run the school desk and online coaching from one place.',
          style: const TextStyle(color: Color(0xFF64748B)),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 10, runSpacing: 10, children: actions),
      ],
    );
  }

  Widget _todayPanel(BuildContext context, bool teacher) {
    return SchoolDashCard(
      title: 'Today in school',
      child: Column(
        children: [
          _todayRow(
            icon: Icons.cast_for_education_outlined,
            color: const Color(0xFF2563EB),
            title: '$coachingSessionsToday coaching session${coachingSessionsToday == 1 ? '' : 's'}',
            detail: 'Timetable and extra batches for assigned classes',
            action: 'Open',
            onTap: () => context.go('/home'),
          ),
          _todayRow(
            icon: Icons.event_available_outlined,
            color: extraToday.isEmpty ? SchoolTheme.leaveOrange : SchoolTheme.presentGreen,
            title: extraToday.isEmpty ? 'No extra class today' : '${extraToday.length} extra class${extraToday.length == 1 ? '' : 'es'}',
            detail: extraToday.isEmpty
                ? 'Schedule a revision or extra batch from Classes → Subjects'
                : extraToday.take(2).map((row) => '${row['subjectName'] ?? row['purpose']} · ${row['className'] ?? ''}').join(' · '),
            action: extraToday.isEmpty ? 'Add' : 'View',
            onTap: () => context.go('${SchoolTheme.managePrefix}/classes/subjects'),
            last: teacher,
          ),
          if (!teacher)
            _todayRow(
              icon: incompleteAssignments.isEmpty ? Icons.verified_outlined : Icons.warning_amber_outlined,
              color: incompleteAssignments.isEmpty ? SchoolTheme.presentGreen : SchoolTheme.absentRed,
              title: incompleteAssignments.isEmpty ? 'All sections have a class teacher' : '${incompleteAssignments.length} incomplete teacher assignments',
              detail: incompleteAssignments.isEmpty
                  ? 'Class teachers are in place'
                  : '${incompleteAssignments.first['className']} · ${incompleteAssignments.first['sectionName']}',
              action: 'Assign',
              onTap: () => context.go('${SchoolTheme.managePrefix}/classes/teachers'),
              last: true,
            ),
        ],
      ),
    );
  }

  Widget _todayRow({
    required IconData icon,
    required Color color,
    required String title,
    required String detail,
    required String action,
    required VoidCallback onTap,
    bool last = false,
  }) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              CircleAvatar(backgroundColor: color.withValues(alpha: 0.12), child: Icon(icon, color: color)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w700, color: SchoolTheme.navy)),
                    const SizedBox(height: 2),
                    Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: Color(0xFF64748B))),
                  ],
                ),
              ),
              TextButton(onPressed: onTap, child: Text(action)),
            ],
          ),
        ),
        if (!last) const Divider(height: 1, color: Color(0xFFE2E8F0)),
      ],
    );
  }

  Widget _teacherStatGrid({
    required int total,
    required int classesToday,
    required String working,
    required String clockSubtitle,
    required String classHours,
    required bool extraAssigned,
    required String extraLabel,
    required int extraCount,
  }) {
    final cards = [
      DashboardStatCard(
        icon: Icons.groups_outlined,
        label: 'Total students',
        value: '$total',
        subtitle: 'Assigned classes & sections',
        color: SchoolTheme.primaryBlue,
        onTap: () => context.go('${SchoolTheme.managePrefix}/classes/students'),
      ),
      DashboardStatCard(
        icon: Icons.class_outlined,
        label: 'Assigned classes today',
        value: '$classesToday',
        subtitle: '$classHours teaching time',
        color: SchoolTheme.teal,
        onTap: () => context.go('${SchoolTheme.managePrefix}/classes/dashboard'),
      ),
      DashboardStatCard(
        icon: Icons.schedule_outlined,
        label: 'Your working hours',
        value: working,
        subtitle: clockSubtitle,
        color: SchoolTheme.emerald,
        onTap: () => context.go('${SchoolTheme.managePrefix}/clock-in'),
      ),
      DashboardStatCard(
        icon: extraAssigned ? Icons.check_circle_outline : Icons.event_busy_outlined,
        label: 'Extra class batch',
        value: extraAssigned ? 'Assigned' : 'Not assigned',
        subtitle: extraAssigned ? (extraCount > 1 ? '$extraCount batches · $extraLabel' : extraLabel) : 'No extra class on your name',
        color: extraAssigned ? SchoolTheme.presentGreen : SchoolTheme.leaveOrange,
        onTap: () => context.go('${SchoolTheme.managePrefix}/classes/subjects'),
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = _paneWidth(context, constraints);
        final cols = width >= 720 ? 4 : width >= 520 ? 2 : 1;
        return SizedBox(width: width, child: _fillCardRows(cards, cols));
      },
    );
  }

  double _paneWidth(BuildContext context, BoxConstraints constraints) {
    if (constraints.maxWidth.isFinite && constraints.maxWidth > 0) {
      return constraints.maxWidth;
    }
    final media = MediaQuery.sizeOf(context).width;
    return media > 280 ? media - 280 : media;
  }

  Widget _fillCardRows(List<Widget> cards, int cols) {
    final rows = <Widget>[];
    for (var i = 0; i < cards.length; i += cols) {
      final end = i + cols > cards.length ? cards.length : i + cols;
      final slice = cards.sublist(i, end);
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var j = 0; j < slice.length; j++) ...[
                if (j > 0) const SizedBox(width: 12),
                Expanded(child: slice[j]),
              ],
            ],
          ),
        ),
      );
      if (end < cards.length) rows.add(const SizedBox(height: 12));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }

  Widget _sectionStudentCard(List<Map<String, dynamic>> sections, int total) {
    final segments = <DonutSegmentData>[];
    const colors = [
      SchoolTheme.primaryBlue,
      SchoolTheme.teal,
      SchoolTheme.emerald,
      SchoolTheme.orange,
      SchoolTheme.amber,
      Color(0xFF8B5CF6),
    ];
    for (var i = 0; i < sections.length; i++) {
      final count = (sections[i]['students'] as num?)?.toInt() ?? 0;
      final label = '${sections[i]['className'] ?? 'Class'} · ${sections[i]['sectionName'] ?? ''}';
      final percent = total == 0 ? 0 : ((count / total) * 100).round();
      segments.add(
        DonutSegmentData(
          label: label.trim(),
          count: count,
          percent: percent == 0 && count > 0 ? 1 : percent,
          color: colors[i % colors.length],
        ),
      );
    }
    if (segments.isEmpty) {
      segments.add(DonutSegmentData(label: 'No assigned sections', count: 0, percent: 0, color: Colors.grey.shade300));
    }
    return EnterpriseDonutCard(
      title: 'Students by section',
      centerValue: '$total',
      centerLabel: 'Students',
      segments: segments,
    );
  }

  Widget _statsGrid(Map<String, dynamic> summary) {
    final students = (summary['totalStudents'] as num?)?.toInt() ?? (data?['counts']?['students'] as num?)?.toInt() ?? 0;
    final teachers = (summary['totalTeachers'] as num?)?.toInt() ?? (data?['counts']?['teachers'] as num?)?.toInt() ?? 0;
    final studentAtt = (summary['todayStudentAttendancePercent'] as num?)?.toInt() ?? 0;
    final teacherAtt = (summary['todayTeacherAttendancePercent'] as num?)?.toInt() ?? 0;
    final collected = (summary['totalFeesCollected'] as num?)?.toDouble() ?? 0;
    final pending = (summary['pendingFeesAmount'] as num?)?.toDouble() ?? 0;
    final cards = [
      DashboardStatCard(icon: Icons.groups_outlined, label: 'Total Students', value: '$students', color: SchoolTheme.primaryBlue, onTap: () => context.go('${SchoolTheme.managePrefix}/students')),
      DashboardStatCard(icon: Icons.badge_outlined, label: 'Total Teachers', value: '$teachers', color: SchoolTheme.teal, onTap: () => context.go('${SchoolTheme.managePrefix}/teachers')),
      DashboardStatCard(icon: Icons.school_outlined, label: "Today's Student Attendance", value: '$studentAtt%', subtitle: 'Present rate', color: SchoolTheme.emerald, onTap: () => context.go('${SchoolTheme.managePrefix}/attendance')),
      DashboardStatCard(icon: Icons.co_present_outlined, label: "Today's Teacher Attendance", value: '$teacherAtt%', subtitle: 'Present rate', color: SchoolTheme.presentGreen, onTap: () => context.go('${SchoolTheme.managePrefix}/attendance')),
      DashboardStatCard(icon: Icons.payments_outlined, label: 'Fees Collected', value: money(collected), color: SchoolTheme.paidGreen, onTap: () => context.go('${SchoolTheme.managePrefix}/finance')),
      DashboardStatCard(icon: Icons.pending_actions_outlined, label: 'Pending Fees', value: money(pending), color: SchoolTheme.leaveOrange, onTap: () => context.go('${SchoolTheme.managePrefix}/finance?status=pending')),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = _paneWidth(context, constraints);
        final cols = width > 1000 ? 3 : (width > 640 ? 2 : 1);
        return SizedBox(width: width, child: _fillCardRows(cards, cols));
      },
    );
  }
}

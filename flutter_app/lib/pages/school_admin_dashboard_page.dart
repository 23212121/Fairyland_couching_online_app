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
  Map<String, dynamic>? data;
  bool loading = true;
  String? error;
  DateTime selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = data == null;
      error = null;
    });
    try {
      final loaded = await ref.read(apiProvider).schoolDashboard(date: selectedDate);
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

  void openTeacherSegment(String status) => context.go('${SchoolTheme.managePrefix}/attendance?group=teacher&status=$status');
  void openStudentSegment(String status) => context.go('${SchoolTheme.managePrefix}/attendance?group=student&status=$status');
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

    return Column(
      children: [
        SchoolDashboardHeader(
            session: session,
            schoolName: schoolName,
            academicYear: academicYear,
            selectedDate: selectedDate,
            onPickDate: pickDate,
            onYearChanged: (_) => load(),
            onProfile: () => context.push('/menu/settings'),
          ),
          Expanded(
            child: loading && data == null
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: load,
                    child: ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        if (error != null) ...[
                          Text(error!, style: const TextStyle(color: AppColors.error)),
                          const SizedBox(height: 12),
                        ],
                        _statsGrid(summary),
                        const SizedBox(height: 16),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final w = constraints.maxWidth;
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
                              return IntrinsicHeight(
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    for (var i = 0; i < charts.length; i++)
                                      Expanded(child: Padding(padding: EdgeInsets.only(right: i < 2 ? 12 : 0), child: charts[i])),
                                  ],
                                ),
                              );
                            }
                            if (w >= 720) {
                              return Column(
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
                              );
                            }
                            return Column(
                              children: [
                                charts[0],
                                const SizedBox(height: 12),
                                charts[1],
                                const SizedBox(height: 12),
                                charts[2],
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 16),
                        classTimetableCard(context, data),
                      ],
                    ),
                  ),
        ),
      ],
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
      DashboardStatCard(icon: Icons.groups_outlined, label: 'Total Students', value: '$students', color: SchoolTheme.primaryBlue),
      DashboardStatCard(icon: Icons.badge_outlined, label: 'Total Teachers', value: '$teachers', color: SchoolTheme.teal),
      DashboardStatCard(icon: Icons.school_outlined, label: "Today's Student Attendance", value: '$studentAtt%', subtitle: 'Present rate', color: SchoolTheme.emerald),
      DashboardStatCard(icon: Icons.co_present_outlined, label: "Today's Teacher Attendance", value: '$teacherAtt%', subtitle: 'Present rate', color: SchoolTheme.presentGreen),
      DashboardStatCard(icon: Icons.payments_outlined, label: 'Fees Collected', value: money(collected), color: SchoolTheme.paidGreen),
      DashboardStatCard(icon: Icons.pending_actions_outlined, label: 'Pending Fees', value: money(pending), color: SchoolTheme.leaveOrange),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth > 1000 ? 3 : (constraints.maxWidth > 640 ? 2 : 1);
        return GridView.count(
          crossAxisCount: cols,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: cols == 1 ? 2.8 : 1.85,
          children: cards,
        );
      },
    );
  }
}

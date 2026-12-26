import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../hrm_leave_pane.dart';
import '../hrm_page.dart';
import '../hrm_performance_pane.dart';
import 'school_theme.dart';

/// Keka-style HRM (attendance, leave, performance) inside School manage.
/// Teachers and staff see their own records; admins also get team approvals on Attendance.
class SchoolHrmAttendancePage extends StatelessWidget {
  const SchoolHrmAttendancePage({super.key, this.section = 'attendance'});

  final String section;

  @override
  Widget build(BuildContext context) => SchoolHrmHubPage(section: section);
}

class SchoolHrmHubPage extends ConsumerStatefulWidget {
  const SchoolHrmHubPage({super.key, this.section = 'attendance'});

  final String section;

  @override
  ConsumerState<SchoolHrmHubPage> createState() => _SchoolHrmHubPageState();
}

class _SchoolHrmHubPageState extends ConsumerState<SchoolHrmHubPage> {
  bool loading = true;
  String? error;
  Map<String, dynamic> board = {};
  Map<String, dynamic> leave = {};
  Map<String, dynamic> teamApprovals = {};
  List<Map<String, dynamic>> reviews = [];
  Map<String, dynamic> objectivesBoard = {};

  String get _section {
    final slug = widget.section.toLowerCase();
    if (HrmPage.sectionSlugs.containsKey(slug)) return slug;
    return 'attendance';
  }

  String get _label => HrmPage.sectionSlugs[_section] ?? 'Attendance';

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(covariant SchoolHrmHubPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.section != widget.section) load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    final api = ref.read(apiProvider);
    final admin = isAdmin(ref.read(sessionProvider).role);
    try {
      switch (_section) {
        case 'leave':
          leave = await api.hrmLeave();
          break;
        case 'performance':
          reviews = await api.hrmReviews();
          objectivesBoard = await api.hrmObjectives();
          break;
        case 'expenses':
        case 'apps':
          break;
        default:
          board = await api.hrmAttendance();
          leave = await api.hrmLeave();
          if (admin) {
            try {
              teamApprovals = await api.hrmApprovals();
            } catch (_) {
              teamApprovals = {};
            }
          } else {
            teamApprovals = {};
          }
      }
      if (!mounted) return;
      setState(() => loading = false);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        loading = false;
      });
    }
  }

  Future<String?> pickDate(String current) async {
    final initial = DateTime.tryParse(current) ?? DateTime.now();
    final picked = await showDatePicker(context: context, initialDate: initial, firstDate: DateTime(2020), lastDate: DateTime(2035));
    if (picked == null) return null;
    final month = picked.month.toString().padLeft(2, '0');
    final day = picked.day.toString().padLeft(2, '0');
    return '${picked.year}-$month-$day';
  }

  void openModule(String label) {
    final slug = HrmPage.slugForTab(label);
    context.go('${SchoolTheme.managePrefix}/$slug');
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    if (!canSchoolDashboard(session.role)) {
      return const Center(child: Text('You do not have access to this page.'));
    }
    if (loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: load, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }

    final admin = isAdmin(session.role);
    return SizedBox.expand(
      child: ColoredBox(
        color: const Color(0xFFF4F6F8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: HrmModuleNav(current: _label, onSelect: openModule),
            ),
            Expanded(child: _body(admin)),
          ],
        ),
      ),
    );
  }

  Widget _body(bool admin) {
    return switch (_section) {
      'leave' => HrmLeavePane(leave: leave, onRefresh: load, onDate: pickDate),
      'performance' => HrmPerformancePane(board: objectivesBoard, reviews: reviews, onRefresh: load, onDate: pickDate),
      'expenses' => const _SchoolHrmPlaceholder(
          title: 'Expenses & Travel',
          detail: 'Submit and track travel claims from this screen in a later update.',
        ),
      'apps' => _SchoolHrmApps(onOpen: openModule, admin: admin),
      _ => HrmAttendancePane(
          board: board,
          leave: leave,
          onRefresh: load,
          onDate: pickDate,
          clockInRoute: '${SchoolTheme.managePrefix}/clock-in',
          moduleBasePath: SchoolTheme.managePrefix,
          teamApprovals: admin ? teamApprovals : null,
          onTeamApprovalsRefresh: admin ? load : null,
        ),
    };
  }
}

class _SchoolHrmPlaceholder extends StatelessWidget {
  const _SchoolHrmPlaceholder({required this.title, required this.detail});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(detail, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF5C6670))),
          ],
        ),
      ),
    );
  }
}

class _SchoolHrmApps extends StatelessWidget {
  const _SchoolHrmApps({required this.onOpen, this.admin = false});

  final ValueChanged<String> onOpen;
  final bool admin;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (admin)
          ListTile(
            leading: const Icon(Icons.location_on_outlined),
            title: const Text('Clock location'),
            subtitle: const Text('Set the campus pin. Employees Clock-IN / Clock-OUT only there.'),
            onTap: () => context.go('${SchoolTheme.managePrefix}/clock-location'),
          ),
        ListTile(
          leading: const Icon(Icons.fact_check_outlined),
          title: const Text('Attendance'),
          subtitle: const Text('Clock in, logs, work from home, and regularise.'),
          onTap: () => onOpen('Attendance'),
        ),
        ListTile(
          leading: const Icon(Icons.event_busy_outlined),
          title: const Text('Leave'),
          subtitle: const Text('Balances, apply leave, and request history.'),
          onTap: () => onOpen('Leave'),
        ),
        ListTile(
          leading: const Icon(Icons.insights_outlined),
          title: const Text('Performance'),
          subtitle: const Text('Objectives, key results, and reviews.'),
          onTap: () => onOpen('Performance'),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../widgets.dart';
import 'school_dashboard_widgets.dart';
import 'school_theme.dart';

mixin SchoolModuleLoader<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  Map<String, dynamic>? dashData;
  bool dashLoading = true;
  String? dashError;

  Future<void> loadDashboard() async {
    setState(() {
      dashLoading = dashData == null;
      dashError = null;
    });
    try {
      final loaded = await ref.read(apiProvider).schoolDashboard(date: DateTime.now());
      if (!mounted) return;
      setState(() {
        dashData = loaded;
        dashLoading = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        dashError = errorText(err);
        dashLoading = false;
      });
    }
  }

  Widget dashBody(Widget Function(BuildContext context, Map<String, dynamic>? data) builder) {
    if (dashLoading && dashData == null) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: loadDashboard,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (dashError != null) ...[
            Text(dashError!, style: const TextStyle(color: AppColors.error)),
            const SizedBox(height: 12),
          ],
          if (dashboardFilterBanner(context) != null) ...[
            dashboardFilterBanner(context)!,
            const SizedBox(height: 12),
          ],
          builder(context, dashData),
        ],
      ),
    );
  }
}

Widget? dashboardFilterBanner(BuildContext context) {
  final params = GoRouterState.of(context).uri.queryParameters;
  final status = params['status'];
  if (status == null || status.isEmpty) return null;
  final group = params['group'];
  final groupLabel = group == 'teacher' ? 'Teachers' : group == 'student' ? 'Students' : 'Fee accounts';
  final statusLabel = status.replaceAll('_', ' ');
  return Material(
    color: SchoolTheme.primaryBlue.withValues(alpha: 0.08),
    borderRadius: BorderRadius.circular(10),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          const Icon(Icons.filter_list, size: 20, color: SchoolTheme.primaryBlue),
          const SizedBox(width: 8),
          Expanded(child: Text('Showing $groupLabel · ${statusLabel[0].toUpperCase()}${statusLabel.substring(1)}', style: const TextStyle(fontWeight: FontWeight.w600))),
          TextButton(onPressed: () => context.go(GoRouterState.of(context).uri.path), child: const Text('Clear')),
        ],
      ),
    ),
  );
}

class SchoolAdmissionsModulePage extends ConsumerStatefulWidget {
  const SchoolAdmissionsModulePage({super.key});

  @override
  ConsumerState<SchoolAdmissionsModulePage> createState() => _SchoolAdmissionsModulePageState();
}

class _SchoolAdmissionsModulePageState extends ConsumerState<SchoolAdmissionsModulePage> with SchoolModuleLoader {
  @override
  void initState() {
    super.initState();
    loadDashboard();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    if (!canSchoolDashboard(session.role)) return _denied();
    return dashBody((_, data) {
        final counts = schoolBlock(data, 'counts');
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Student admission & registration', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text('${counts['admissions'] ?? 0} admission records · ${counts['students'] ?? 0} active students'),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _actionCard(context, Icons.how_to_reg_outlined, 'New admission', 'Full registration form', () => context.push('/school/admission')),
                _actionCard(context, Icons.table_chart_outlined, 'Student board', 'Search and manage students', () => context.push('${SchoolTheme.managePrefix}/students')),
                _actionCard(context, Icons.folder_shared_outlined, 'Student records', 'Class, attendance, fees', () => context.push('${SchoolTheme.managePrefix}/records/student')),
              ],
            ),
          ],
        );
      });
  }
}

class SchoolAttendanceModulePage extends ConsumerStatefulWidget {
  const SchoolAttendanceModulePage({super.key});

  @override
  ConsumerState<SchoolAttendanceModulePage> createState() => _SchoolAttendanceModulePageState();
}

class _SchoolAttendanceModulePageState extends ConsumerState<SchoolAttendanceModulePage> with SchoolModuleLoader {
  @override
  void initState() {
    super.initState();
    loadDashboard();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    if (!canSchoolDashboard(session.role)) return _denied();
    return dashBody((ctx, data) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth > 900;
            final cards = [
              studentAttendanceCard(
                ctx,
                data,
                onViewReport: () => context.push('${SchoolTheme.managePrefix}/records/student?section=attendance'),
                showLateAsUnmarked: false,
              ),
              teacherAttendanceCard(
                ctx,
                data,
                onManage: () => context.push('${SchoolTheme.managePrefix}/records/teacher?section=attendance'),
              ),
            ];
            if (wide) {
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [Expanded(child: cards[0]), const SizedBox(width: 12), Expanded(child: cards[1])],
                ),
              );
            }
            return Column(children: [cards[0], const SizedBox(height: 12), cards[1]]);
          },
        );
      });
  }
}

class SchoolExamsModulePage extends ConsumerStatefulWidget {
  const SchoolExamsModulePage({super.key});

  @override
  ConsumerState<SchoolExamsModulePage> createState() => _SchoolExamsModulePageState();
}

class _SchoolExamsModulePageState extends ConsumerState<SchoolExamsModulePage> with SchoolModuleLoader {
  @override
  void initState() {
    super.initState();
    loadDashboard();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    if (!canSchoolDashboard(session.role)) return _denied();
    final canCreate = isAdmin(session.role) || session.role == 'TEACHER';
    return dashBody((ctx, data) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            examResultsCard(ctx, data, onManage: () => context.push('/tests')),
            const SizedBox(height: 16),
            if (canCreate)
              Wrap(
                spacing: 12,
                children: [
                  FilledButton.icon(onPressed: () => context.push('/tests/new'), icon: const Icon(Icons.add), label: const Text('Create test')),
                  OutlinedButton.icon(onPressed: () => context.push('/tests/give'), icon: const Icon(Icons.fact_check_outlined), label: const Text('Give test')),
                ],
              ),
          ],
        );
      });
  }
}

class SchoolFinanceModulePage extends ConsumerStatefulWidget {
  const SchoolFinanceModulePage({super.key});

  @override
  ConsumerState<SchoolFinanceModulePage> createState() => _SchoolFinanceModulePageState();
}

class _SchoolFinanceModulePageState extends ConsumerState<SchoolFinanceModulePage> with SchoolModuleLoader {
  @override
  void initState() {
    super.initState();
    loadDashboard();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    if (!canSchoolDashboard(session.role)) return _denied();
    return dashBody((ctx, data) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            feesCollectionCard(ctx, data, onManage: () => context.push('${SchoolTheme.managePrefix}/records/student?section=fees')),
            const SizedBox(height: 16),
            if (isAdmin(session.role))
              OutlinedButton.icon(
                onPressed: () => context.push('/home'),
                icon: const Icon(Icons.payments_outlined),
                label: const Text('Course payments (Razorpay)'),
              ),
          ],
        );
      });
  }
}

class SchoolSettingsModulePage extends ConsumerStatefulWidget {
  const SchoolSettingsModulePage({super.key});

  @override
  ConsumerState<SchoolSettingsModulePage> createState() => _SchoolSettingsModulePageState();
}

class _SchoolSettingsModulePageState extends ConsumerState<SchoolSettingsModulePage> {
  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    if (!canSchoolDashboard(session.role)) return _denied();
    final admin = isAdmin(session.role);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('School settings', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.settings_outlined),
                  title: const Text('App settings'),
                  subtitle: const Text('Profile, server URL, notifications'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/menu/settings'),
                ),
                if (admin)
                  ListTile(
                    leading: const Icon(Icons.rule_outlined),
                    title: const Text('Menu rights'),
                    subtitle: const Text('Role-based menu access'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('${SchoolTheme.managePrefix}/rights'),
                  ),
                ListTile(
                  leading: const Icon(Icons.schedule_outlined),
                  title: const Text('Class periods'),
                  subtitle: const Text('Timetable slots from class schedules'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.go('${SchoolTheme.managePrefix}/class-time'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        const Text('Academic year, branches, and holidays will be configurable in a later phase.', style: TextStyle(color: Color(0xFF5C6670))),
      ],
    );
  }
}

class SchoolModulesCatalogPage extends ConsumerWidget {
  const SchoolModulesCatalogPage({super.key});

  static final _modules = [
    _Mod('Admin dashboard', 'Overview, charts, timetable', '${SchoolTheme.managePrefix}/dashboard', true),
    _Mod('School & academic year', 'Sessions, holidays, promotion', null, false),
    _Mod('Student admission', 'Registration, profiles, documents', '${SchoolTheme.managePrefix}/admissions', true),
    _Mod('Parent & guardian', 'Linked accounts, portal', null, false),
    _Mod('Teachers & staff', 'Profiles, subjects, HRM', '${SchoolTheme.managePrefix}/teachers', true),
    _Mod('Classes & subjects', 'Sections, allocation', '${SchoolTheme.managePrefix}/classes/dashboard', true),
    _Mod('Timetable', 'Weekly schedules', '${SchoolTheme.managePrefix}/class-time', true),
    _Mod('Student attendance', 'Present, absent, late', '${SchoolTheme.managePrefix}/attendance', true),
    _Mod('Staff attendance & leave', 'Check-in, leave workflow', '/hrm/home', true),
    _Mod('Homework & assignments', 'Create and submit work', '/menus', true),
    _Mod('Study materials', 'Videos, PDFs, menus', '/menus', true),
    _Mod('Examinations', 'Tests, marks, results', '${SchoolTheme.managePrefix}/exams', true),
    _Mod('Report cards', 'Grades, PDF templates', null, false),
    _Mod('Fee management', 'Structures, invoices', '${SchoolTheme.managePrefix}/finance', true),
    _Mod('Online payments', 'Razorpay checkout', '/home', true),
    _Mod('Accounts & finance reports', 'Income, expense', null, false),
    _Mod('Library', 'Issue, return, fines', null, false),
    _Mod('Transport', 'Routes, buses, GPS', null, false),
    _Mod('Inventory & assets', 'Stock, assets', null, false),
    _Mod('Notifications', 'Announcements, FCM', '/menu/helpdesk', true),
    _Mod('Parent–teacher chat', 'Secure messaging', null, false),
    _Mod('Events & calendar', 'Holidays, PTM', null, false),
    _Mod('Certificates & documents', 'TC, bonafide', null, false),
    _Mod('Discipline & welfare', 'Incidents, awards', null, false),
    _Mod('Role-based access', 'Menu permissions', '/school/rights', true),
    _Mod('Multi-school SaaS', 'Tenants, subscriptions', null, false),
    _Mod('Reports & analytics', 'Export PDF/Excel', '${SchoolTheme.managePrefix}/modules', true),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    if (!canSchoolDashboard(session.role)) return _denied();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('School Management System modules', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          const Text('Green = available now in Fairyland. Grey = planned (Phase 2–4).'),
          const SizedBox(height: 16),
          for (final mod in _modules)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: Icon(mod.live ? Icons.check_circle_outline : Icons.hourglass_empty, color: mod.live ? SchoolTheme.teal : Colors.grey),
                title: Text(mod.title),
                subtitle: Text(mod.subtitle),
                trailing: mod.route != null && mod.live ? const Icon(Icons.open_in_new) : null,
                onTap: () {
                  if (mod.route != null && mod.live) {
                    context.go(mod.route!);
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${mod.title} — coming in a later phase')));
                  }
                },
              ),
            ),
      ],
    );
  }
}

class _Mod {
  const _Mod(this.title, this.subtitle, this.route, this.live);
  final String title;
  final String subtitle;
  final String? route;
  final bool live;
}

Widget _denied() {
  return const Scaffold(body: EmptyView(title: 'School access only', detail: 'Sign in as a teacher or administrator.'));
}

Widget _actionCard(BuildContext context, IconData icon, String title, String subtitle, VoidCallback onTap) {
  return SizedBox(
    width: 260,
    child: Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: SchoolTheme.teal, size: 32),
              const SizedBox(height: 8),
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    ),
  );
}

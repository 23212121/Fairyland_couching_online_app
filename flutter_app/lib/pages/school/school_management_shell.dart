import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../format.dart';
import '../../portal.dart';
import '../../session.dart';
import '../../widgets.dart';
import 'school_shell.dart';

/// Wraps all `/school/manage/*` routes: sidebar tabs stay inside school management; main app remains at `/home`.
class SchoolManagementShell extends ConsumerWidget {
  const SchoolManagementShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final portal = session.activePortal ?? AppPortal.inferForUser(session.role, session.studentType);
    if (portal != AppPortal.school) {
      return Scaffold(
        appBar: fairylandAppBar(context, title: 'School management'),
        body: const EmptyView(
          title: 'School portal only',
          detail: 'Sign out and choose School management on the welcome screen.',
        ),
      );
    }
    if (!canSchoolDashboard(session.role)) {
      return Scaffold(
        appBar: fairylandAppBar(context, title: 'School management'),
        body: const EmptyView(title: 'School access only', detail: 'Sign in as a teacher or administrator.'),
      );
    }
    final uri = GoRouterState.of(context).uri;
    return SchoolShell(
      key: const ValueKey('school-management-shell'),
      embeddedInApp: true,
      session: session,
      currentPath: uri.path,
      query: uri.queryParameters,
      topTab: _topTabForPath(uri.path, uri.queryParameters),
      child: child,
    );
  }

  static SchoolTopTab _topTabForPath(String path, Map<String, String> query) {
    if (path.contains('/classes') || path.contains('/exams') || path.contains('/homework')) {
      return SchoolTopTab.classes;
    }
    if (path.contains('/students') || path.contains('/admission') || path.contains('/records/student')) {
      return SchoolTopTab.students;
    }
    if (path.contains('/teachers') || path.contains('/onboard') || path.contains('/records/teacher')) {
      return SchoolTopTab.teachers;
    }
    if (path.contains('/modules') || path.contains('/finance') || path.contains('/reports')) {
      return SchoolTopTab.reports;
    }
    return SchoolTopTab.dashboard;
  }
}

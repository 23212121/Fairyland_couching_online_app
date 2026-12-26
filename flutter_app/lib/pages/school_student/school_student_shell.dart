import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../theme/coach_layout.dart';
import '../../widgets.dart';
import '../../widgets/profile_menu_button.dart';
import '../../widgets/sidebar_toggle_button.dart';
import '../school/school_theme.dart';
import 'school_student_nav.dart';

class SchoolStudentShell extends ConsumerStatefulWidget {
  const SchoolStudentShell({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<SchoolStudentShell> createState() => _SchoolStudentShellState();
}

class _SchoolStudentShellState extends ConsumerState<SchoolStudentShell> {
  bool sideMenuOpen = true;
  int unread = 0;

  static const _tabs = [
    ('/school/student', 'Home', Icons.home_outlined),
    ('/school/student/timetable', 'Timetable', Icons.schedule_outlined),
    ('/school/student/activities', 'Activities', Icons.timeline_outlined),
    ('/school/student/notifications', 'Alerts', Icons.notifications_none_outlined),
    ('/school/student/attendance', 'More', Icons.grid_view_outlined),
  ];

  @override
  void initState() {
    super.initState();
    _loadUnread();
  }

  Future<void> _loadUnread() async {
    try {
      final rows = await ref.read(apiProvider).schoolStudentNotifications();
      if (!mounted) return;
      setState(() => unread = rows.where((row) => row['read'] != true).length);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    if (!isSchoolStudent(session.role, session.studentType)) {
      return const Scaffold(body: EmptyView(title: 'School student access only', detail: 'Sign in with a school student account.'));
    }
    final path = GoRouterState.of(context).uri.path;
    final pinSideMenu = CoachLayout.pinSidebar(context);
    final compact = CoachLayout.compact(context);
    final title = SchoolStudentNav.titleFor(path);
    final tabIndex = () {
      if (path == '/school/student') return 0;
      if (path.startsWith('/school/student/timetable')) return 1;
      if (path.startsWith('/school/student/activities')) return 2;
      if (path.startsWith('/school/student/notifications')) return 3;
      return 4;
    }();
    return Scaffold(
      backgroundColor: SchoolTheme.pageBg,
      drawer: pinSideMenu
          ? null
          : Drawer(
              width: CoachLayout.drawerWidth(context),
              child: const SchoolStudentNav(),
            ),
      appBar: AppBar(
        backgroundColor: SchoolTheme.header,
        foregroundColor: Colors.white,
        elevation: 0,
        title: FairylandBrandTitle(title, onDark: true, showLogo: !pinSideMenu),
        leading: pinSideMenu
            ? null
            : Builder(
                builder: (context) => IconButton(
                  icon: const Icon(Icons.menu),
                  onPressed: () => Scaffold.of(context).openDrawer(),
                ),
              ),
        actions: [
          if (pinSideMenu)
            SidebarToggleButton(
              expanded: sideMenuOpen,
              light: true,
              onPressed: () => setState(() => sideMenuOpen = !sideMenuOpen),
            ),
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => context.go('/school/student/notifications'),
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text('$unread'),
              child: const Icon(Icons.notifications_none_outlined),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(right: 8),
            child: ProfileMenuButton(light: true),
          ),
        ],
      ),
      body: Row(
        children: [
          if (pinSideMenu)
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: sideMenuOpen ? SidebarLayout.expandedWidth : SidebarLayout.collapsedWidth,
              child: SchoolStudentNav(pinnedRail: true, collapsed: !sideMenuOpen),
            ),
          Expanded(child: widget.child),
        ],
      ),
      bottomNavigationBar: pinSideMenu
          ? null
          : NavigationBar(
              selectedIndex: tabIndex,
              height: CoachLayout.navHeight(context),
              backgroundColor: Colors.white,
              indicatorColor: SchoolTheme.tealLight.withValues(alpha: 0.35),
              labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
              onDestinationSelected: (value) => context.go(_tabs[value].$1),
              destinations: [
                for (final tab in _tabs)
                  NavigationDestination(
                    icon: Icon(tab.$3, size: compact ? 22 : 24),
                    selectedIcon: Icon(tab.$3, color: SchoolTheme.header, size: compact ? 22 : 24),
                    label: tab.$2,
                  ),
              ],
            ),
    );
  }
}

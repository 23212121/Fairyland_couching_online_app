import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../widgets.dart';
import 'classes_page.dart';
import 'inbox_page.dart';
import 'payments_page.dart';
import 'people_page.dart';
import 'course_pages.dart';
import 'side_menu.dart';
import 'portal_videos_page.dart';
import 'school/coaching_admin_dashboard.dart';
import 'student_home_dashboard.dart';
import 'teacher_home_dashboard.dart';
import 'tests_page.dart';
import '../widgets/profile_menu_button.dart';
import '../widgets/sidebar_toggle_button.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int index = 0;
  int unreadNotifications = 0;
  bool sideMenuOpen = true;

  @override
  void initState() {
    super.initState();
    _loadNotificationBadge();
  }

  String? _lastTabQuery;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!isAdmin(ref.read(sessionProvider).role)) return;
    if (GoRouter.maybeOf(context) == null) return;
    final tab = GoRouterState.of(context).uri.queryParameters['tab'];
    if (tab == _lastTabQuery) return;
    _lastTabQuery = tab;
    if (tab == 'classes') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => index = 2);
      });
    }
  }

  Future<void> _loadNotificationBadge() async {
    try {
      final notes = await ref.read(apiProvider).notifications();
      final unread = notes.where((n) => n['read'] != true).length;
      if (mounted) setState(() => unreadNotifications = unread);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final role = session.role;
    final isStudent = role == 'STUDENT';
    final adminHome = isAdmin(role);
    final isTeacher = role == 'TEACHER';
    final tabs = role == 'STUDENT'
        ? <_Tab>[
            _Tab(
              'Home',
              Icons.home_outlined,
              StudentHomeDashboard(
                onLiveClasses: () => setState(() => index = 1),
                onVideos: () => setState(() => index = 2),
                onTests: () => setState(() => index = 3),
              ),
            ),
            _Tab('Classes', Icons.video_camera_front_outlined, const ClassesPage()),
            _Tab('Videos', Icons.play_circle_outline, const PortalVideosPage(embeddedInStudentShell: true)),
            _Tab('Tests', Icons.assignment_outlined, const TestsPage(embeddedInStudentShell: true)),
            _Tab('Inbox', Icons.campaign_outlined, InboxPage(embeddedInStudentShell: true, onOpenVideos: () => setState(() => index = 2))),
          ]
        : adminHome
            ? <_Tab>[
                _Tab('Home', Icons.dashboard_outlined, const CoachingAdminDashboard()),
                _Tab('Courses', Icons.menu_book_outlined, const CoursesPage()),
                _Tab('Classes', Icons.video_camera_front_outlined, const ClassesPage()),
                _Tab('Videos', Icons.play_circle_outline, const PortalVideosPage(embeddedInStudentShell: true)),
                _Tab('People', Icons.people_outline, const PeoplePage()),
                _Tab('Payments', Icons.payments_outlined, const PaymentsPage()),
                _Tab('Inbox', Icons.campaign_outlined, const InboxPage()),
              ]
            : <_Tab>[
                _Tab(
                  'Home',
                  Icons.home_outlined,
                  TeacherHomeDashboard(
                    onLiveClasses: () => setState(() => index = 1),
                    onVideos: () => setState(() => index = 2),
                    onTests: () => setState(() => index = 3),
                  ),
                ),
                _Tab('Classes', Icons.video_camera_front_outlined, const ClassesPage()),
                _Tab('Videos', Icons.play_circle_outline, const PortalVideosPage(embeddedInStudentShell: true)),
                _Tab('Tests', Icons.assignment_outlined, const TestsPage(embeddedInStudentShell: true)),
                _Tab('Inbox', Icons.campaign_outlined, InboxPage(embeddedInSchoolShell: true, onOpenVideos: () => setState(() => index = 2))),
              ];
    if (index >= tabs.length) index = 0;
    final studentTitle = switch (index) {
      0 => 'Online Coaching',
      1 => 'Live Classes',
      2 => 'Videos',
      3 => 'Tests',
      _ => 'Inbox',
    };
    final teacherTitle = switch (index) {
      0 => 'Coaching',
      1 => 'Live Classes',
      2 => 'Videos',
      3 => 'Tests',
      _ => 'Inbox',
    };
    final wide = MediaQuery.sizeOf(context).width >= 720;
    final pinSideMenu = wide;
    final adminTitle = switch (index) {
      0 => 'Admin Dashboard',
      1 => 'Courses',
      2 => 'Live Classes',
      3 => 'Videos',
      4 => 'People',
      5 => 'Payments',
      _ => 'Inbox',
    };
    final shell = Scaffold(
      backgroundColor: isStudent
          ? StudentCoachColors.pageBg
          : adminHome && index == 0
              ? const Color(0xFFF5F7FB)
              : null,
      drawer: pinSideMenu ? null : const SideMenu(),
      appBar: AppBar(
        backgroundColor: isStudent ? StudentCoachColors.header : null,
        foregroundColor: isStudent ? Colors.white : null,
        elevation: isStudent ? 0 : null,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: isStudent ? SystemUiOverlayStyle.light : null,
        iconTheme: isStudent ? const IconThemeData(color: Colors.white) : null,
        actionsIconTheme: isStudent ? const IconThemeData(color: Colors.white) : null,
        leading: pinSideMenu
            ? null
            : Builder(
                builder: (context) => IconButton(
                  icon: const Icon(Icons.menu),
                  tooltip: 'Menu',
                  onPressed: () => Scaffold.of(context).openDrawer(),
                ),
              ),
        automaticallyImplyLeading: !pinSideMenu,
        title: Text(isStudent ? studentTitle : (adminHome ? adminTitle : teacherTitle)),
        actions: [
          if (pinSideMenu)
            SidebarToggleButton(
              expanded: sideMenuOpen,
              light: isStudent,
              onPressed: () => setState(() => sideMenuOpen = !sideMenuOpen),
            ),
          if (isStudent || isTeacher)
            IconButton(
              tooltip: 'Notifications',
              onPressed: () => setState(() => index = isStudent || isTeacher ? 4 : index),
              icon: Badge(
                isLabelVisible: unreadNotifications > 0,
                label: Text(unreadNotifications > 99 ? '99+' : '$unreadNotifications'),
                child: const Icon(Icons.notifications_none_outlined),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ProfileMenuButton(light: isStudent),
          ),
        ],
      ),
      body: _homeBody(
        pinSideMenu: pinSideMenu,
        sideMenuOpen: sideMenuOpen,
        isStudent: isStudent,
        adminHome: adminHome,
        index: index,
        tab: tabs[index].page,
      ),
      bottomNavigationBar: isStudent
          ? NavigationBar(
              selectedIndex: index,
              backgroundColor: StudentCoachColors.navBarBg,
              indicatorColor: StudentCoachColors.header.withValues(alpha: 0.14),
              surfaceTintColor: Colors.transparent,
              shadowColor: const Color(0x1A000000),
              elevation: 8,
              onDestinationSelected: (value) => setState(() => index = value),
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              destinations: [
                for (final tab in tabs)
                  NavigationDestination(
                    icon: Icon(tab.icon),
                    selectedIcon: Icon(tab.icon, color: StudentCoachColors.header),
                    label: tab.label,
                  ),
              ],
            )
          : NavigationBar(
              selectedIndex: index,
              onDestinationSelected: (value) => setState(() => index = value),
              destinations: [for (final tab in tabs) NavigationDestination(icon: Icon(tab.icon), label: tab.label)],
            ),
    );

    return Theme(
      data: Theme.of(context).copyWith(
        scaffoldBackgroundColor: isStudent ? StudentCoachColors.pageBg : AppColors.scaffold,
        canvasColor: isStudent ? StudentCoachColors.pageBg : AppColors.scaffold,
        cardColor: Colors.white,
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 2,
          shadowColor: const Color(0x1A14213D),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        colorScheme: Theme.of(context).colorScheme.copyWith(
              surface: isStudent ? StudentCoachColors.pageBg : AppColors.scaffold,
              surfaceContainerLowest: isStudent ? StudentCoachColors.pageBg : AppColors.scaffold,
            ),
      ),
      child: shell,
    );
  }
}

class _Tab {
  const _Tab(this.label, this.icon, this.page);
  final String label;
  final IconData icon;
  final Widget page;
}

Widget _homeBody({
  required bool pinSideMenu,
  required bool sideMenuOpen,
  required bool isStudent,
  required bool adminHome,
  required int index,
  required Widget tab,
}) {
  Widget content = isStudent
      ? ColoredBox(color: StudentCoachColors.pageBg, child: tab)
      : adminHome && index == 0
          ? ColoredBox(color: const Color(0xFFF5F7FB), child: tab)
          : tab;

  if (!pinSideMenu) return content;

  return Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ClipRect(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          width: sideMenuOpen ? 280 : 0,
          child: sideMenuOpen
              ? LayoutBuilder(
                  builder: (context, c) {
                    if (c.maxWidth < 48) return const SizedBox.shrink();
                    return const SideMenu(pinnedRail: true);
                  },
                )
              : const SizedBox.shrink(),
        ),
      ),
      Expanded(
        child: SizedBox.expand(
          child: ScrollConfiguration(
            behavior: const AppScrollBehavior(),
            child: content,
          ),
        ),
      ),
    ],
  );
}

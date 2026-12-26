import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../format.dart';
import '../session.dart';
import '../theme/coach_layout.dart';
import '../widgets.dart';
import '../widgets/global_upload_progress_bar.dart';
import 'classes_page.dart';
import 'inbox_page.dart';
import 'payments_page.dart';
import 'people_page.dart';
import 'course_pages.dart';
import 'side_menu.dart';
import 'catalog/content_studio_page.dart';
import 'catalog/student_catalog_hub.dart';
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
  bool sideMenuOpen = true;

  String? _lastTabQuery;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (GoRouter.maybeOf(context) == null) return;
    final tab = GoRouterState.of(context).uri.queryParameters['tab'];
    if (tab == _lastTabQuery) return;
    _lastTabQuery = tab;
    final role = ref.read(sessionProvider).role;
    final next = switch (tab) {
      'classes' => isAdmin(role) ? 2 : 1,
      'inbox' => isAdmin(role) ? 6 : 4,
      _ => null,
    };
    if (next == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => index = next);
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final role = session.role;
    final isStudent = role == 'STUDENT';
    final adminHome = isAdmin(role);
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
            _Tab('Videos', Icons.play_circle_outline, const StudentCatalogHub()),
            _Tab('Tests', Icons.assignment_outlined, const TestsPage(embeddedInStudentShell: true)),
            _Tab('Notifications', Icons.notifications_none_outlined, InboxPage(embeddedInStudentShell: true, onOpenVideos: () => setState(() => index = 2))),
          ]
        : adminHome
            ? <_Tab>[
                _Tab('Home', Icons.dashboard_outlined, const CoachingAdminDashboard()),
                _Tab('Courses', Icons.menu_book_outlined, const CoursesPage()),
                _Tab('Classes', Icons.video_camera_front_outlined, const ClassesPage()),
                _Tab('Videos', Icons.play_circle_outline, const ContentStudioPage(embedded: true)),
                _Tab('People', Icons.people_outline, const PeoplePage()),
                _Tab('Payments', Icons.payments_outlined, const PaymentsPage()),
                _Tab('Notifications', Icons.notifications_none_outlined, const InboxPage()),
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
                _Tab('Videos', Icons.play_circle_outline, const ContentStudioPage(embedded: true)),
                _Tab('Tests', Icons.assignment_outlined, const TestsPage(embeddedInStudentShell: true)),
                _Tab('Notifications', Icons.notifications_none_outlined, InboxPage(embeddedInSchoolShell: true, onOpenVideos: () => setState(() => index = 2))),
              ];
    if (index >= tabs.length) index = 0;
    final studentTitle = switch (index) {
      0 => 'Online Coaching',
      1 => 'Live Classes',
      2 => 'Videos',
      3 => 'Tests',
      _ => 'Notifications',
    };
    final teacherTitle = switch (index) {
      0 => 'Coaching',
      1 => 'Live Classes',
      2 => 'Videos',
      3 => 'Tests',
      _ => 'Notifications',
    };
    final pinSideMenu = CoachLayout.pinSidebar(context);
    final phone = CoachLayout.isPhone(context);
    final adminTitle = switch (index) {
      0 => 'Admin Dashboard',
      1 => 'Courses',
      2 => 'Live Classes',
      3 => 'Videos',
      4 => 'People',
      5 => 'Payments',
      _ => 'Notifications',
    };
    final shell = Scaffold(
      backgroundColor: isStudent
          ? StudentCoachColors.pageBg
          : adminHome && index == 0
              ? const Color(0xFFF5F7FB)
              : null,
      drawer: pinSideMenu ? null : const SideMenu(),
      appBar: AppBar(
        toolbarHeight: CoachLayout.toolbarHeight(context),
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
        title: FairylandBrandTitle(
          isStudent ? studentTitle : (adminHome ? adminTitle : teacherTitle),
          onDark: isStudent,
          showLogo: !pinSideMenu,
        ),
        actions: [
          if (pinSideMenu)
            SidebarToggleButton(
              expanded: sideMenuOpen,
              light: isStudent,
              onPressed: () => setState(() => sideMenuOpen = !sideMenuOpen),
            ),
          NotificationBellButton(
            light: isStudent,
            onViewAll: () {
              final inboxIndex = tabs.indexWhere((tab) => tab.label == 'Notifications');
              setState(() => index = inboxIndex < 0 ? 0 : inboxIndex);
            },
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ProfileMenuButton(light: isStudent),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const GlobalUploadProgressBar(),
          Expanded(
            child: _homeBody(
              pinSideMenu: pinSideMenu,
              sideMenuOpen: sideMenuOpen,
              isStudent: isStudent,
              adminHome: adminHome,
              index: index,
              tab: tabs[index].page,
            ),
          ),
        ],
      ),
      bottomNavigationBar: pinSideMenu
          ? null
          : NavigationBar(
              selectedIndex: index,
              height: CoachLayout.navHeight(context),
              backgroundColor: StudentCoachColors.navBarBg,
              indicatorColor: StudentCoachColors.header.withValues(alpha: 0.14),
              surfaceTintColor: Colors.transparent,
              shadowColor: const Color(0x1A000000),
              elevation: 8,
              onDestinationSelected: (value) => setState(() => index = value),
              labelBehavior: phone
                  ? NavigationDestinationLabelBehavior.onlyShowSelected
                  : NavigationDestinationLabelBehavior.alwaysShow,
              destinations: [
                for (final tab in tabs)
                  NavigationDestination(
                    icon: Icon(tab.icon, size: phone ? 22 : 24),
                    selectedIcon: Icon(tab.icon, color: StudentCoachColors.header, size: phone ? 22 : 24),
                    label: tab.label,
                  ),
              ],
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
          width: sideMenuOpen ? SidebarLayout.expandedWidth : SidebarLayout.collapsedWidth,
          child: SideMenu(pinnedRail: true, collapsed: !sideMenuOpen),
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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../menu_rights.dart';
import '../session.dart';
import '../sidebar_expansion.dart';
import '../theme/coach_layout.dart';
import '../theme/sidebar_colors.dart';
import '../widgets/sidebar_brand_header.dart';
import '../widgets/sidebar_nav_tile.dart';
import 'school/school_manage_menu.dart';

/// [schoolSection] — when `compact`, only a link back to the school dashboard (used inside School manage).
class SideMenu extends ConsumerStatefulWidget {
  const SideMenu({
    super.key,
    this.schoolSection = SideMenuSchoolSection.full,
    this.pinnedRail = false,
    this.collapsed = false,
  });

  /// When true, menu is a fixed left column (not a drawer); skip closing drawer on navigate.
  final bool pinnedRail;

  /// Icon rail with compact logo (desktop collapse).
  final bool collapsed;

  final SideMenuSchoolSection schoolSection;

  @override
  ConsumerState<SideMenu> createState() => _SideMenuState();

  static const items = <_MenuItem>[
    _MenuItem('Content & Videos', Icons.video_library_outlined, '/content'),
    _MenuItem('Explore Courses', Icons.explore_outlined, '/content/explore'),
    _MenuItem('My Learning', Icons.menu_book_outlined, '/content/learning'),
    _MenuItem('Watch videos', Icons.play_circle_outline, '/menu/videos'),
    _MenuItem('Upload video', Icons.cloud_upload_outlined, '/menu/upload-video'),
    _MenuItem('Upload', Icons.video_file_outlined, '/menu/upload-advanced'),
    _MenuItem('Study menus', Icons.account_tree_outlined, '/menus'),
    _MenuItem('Video folders', Icons.folder_special_outlined, '/menu/video-library-setup'),
    _MenuItem('Syllabus', Icons.view_list_outlined, '/menu/syllabus'),
    _MenuItem('Downloads', Icons.download_outlined, '/menu/downloads'),
    _MenuItem('Usage history', Icons.history_outlined, '/menu/usage-history'),
    _MenuItem('Saved Items', Icons.bookmark_outline, '/menu/saved'),
    _MenuItem('Plus', Icons.workspace_premium_outlined, '/menu/plus'),
    _MenuItem('Pass Bookshala', Icons.menu_book_outlined, '/menu/bookshala'),
    _MenuItem('Khelo Quiz', Icons.quiz_outlined, '/menu/quiz'),
    _MenuItem('Current affairs', Icons.newspaper_outlined, '/menu/current-affairs'),
    _MenuItem('Khelo quiz feed', Icons.dynamic_feed_outlined, '/menu/quiz-feed'),
    _MenuItem('Ask Doubt', Icons.contact_support_outlined, '/menu/doubt'),
    _MenuItem('Wishlist', Icons.favorite_outline, '/menu/wishlist'),
    _MenuItem('Digital OMR', Icons.grid_on_outlined, '/menu/omr'),
    _MenuItem('Helpdesk', Icons.support_agent_outlined, '/menu/helpdesk'),
    _MenuItem('Scan QR code', Icons.qr_code_scanner_outlined, '/menu/scan'),
    _MenuItem('Settings', Icons.settings_outlined, '/menu/settings'),
  ];
}

enum SideMenuSchoolSection { full, compact, hidden }

class _SideMenuState extends ConsumerState<SideMenu> {
  void _afterNavigate(BuildContext context) {
    if (widget.pinnedRail) return;
    final scaffold = Scaffold.maybeOf(context);
    if (scaffold != null && scaffold.hasDrawer && scaffold.isDrawerOpen) {
      scaffold.closeDrawer();
      return;
    }
  }

  void _go(BuildContext context, String path) {
    _afterNavigate(context);
    context.go(path);
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      try {
        await ref.read(menuRightStateProvider).refresh(ref.read(apiProvider));
      } catch (_) {}
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final rights = ref.watch(menuRightStateProvider);
    bool on(String key) => rights.on(key);
    String? keyFor(String path) {
      return switch (path) {
        '/content' => 'content_studio',
        '/content/explore' => 'explore_courses',
        '/content/learning' => 'my_learning',
        '/menu/videos' => 'watch_videos',
        '/menu/upload-video' => 'upload_video',
        '/menu/upload' => 'watch_videos',
        '/menu/upload-advanced' => 'upload',
        '/menus' => 'study_menus',
        '/menu/syllabus' => 'syllabus',
        '/menu/downloads' => 'downloads',
        '/menu/usage-history' => 'downloads',
        '/menu/saved' => 'saved',
        '/menu/plus' => 'plus',
        '/menu/bookshala' => 'bookshala',
        '/menu/quiz' => 'quiz',
        '/menu/current-affairs' => 'study_menus',
        '/menu/quiz-feed' => 'quiz',
        '/tests' => session.role == 'STUDENT' ? 'give_test' : 'create_test',
        '/tests/give' => 'give_test',
        '/menu/doubt' => 'ask_doubt',
        '/menu/wishlist' => 'wishlist',
        '/menu/omr' => 'omr',
        '/menu/helpdesk' => 'helpdesk',
        '/menu/scan' => 'scan',
        '/menu/settings' => 'settings',
        _ => null,
      };
    }
    bool forRole(String? key) {
      if (isAdmin(session.role)) return true;
      const teacher = {
        'content_studio',
        'watch_videos',
        'upload_video',
        'upload',
        'study_menus',
        'syllabus',
        'downloads',
        'quiz',
        'create_test',
        'give_test',
        'helpdesk',
        'settings',
        'student_board',
        'hrm',
      };
      const student = {
        'explore_courses',
        'my_learning',
        'watch_videos',
        'study_menus',
        'syllabus',
        'downloads',
        'saved',
        'plus',
        'bookshala',
        'quiz',
        'give_test',
        'ask_doubt',
        'wishlist',
        'omr',
        'helpdesk',
        'settings',
      };
      final allowed = session.role == 'TEACHER' ? teacher : student;
      return key != null && allowed.contains(key);
    }
    bool menuAllowed(_MenuItem item) {
      final key = keyFor(item.path);
      if (!forRole(key)) return false;
      // Admins see the full FAIRYLAND menu; rights table is for teachers/students.
      if (isAdmin(session.role)) return true;
      if (session.role == 'TEACHER' && key == 'content_studio') return true;
      if (session.role == 'STUDENT' && (key == 'explore_courses' || key == 'my_learning')) {
        return on('watch_videos');
      }
      return on(key ?? item.path);
    }

    final schoolStudent = isSchoolStudent(session.role, session.studentType);
    final quizAt = SideMenu.items.indexWhere((item) => item.path == '/menu/quiz');
    final visible = schoolStudent
        ? const <_MenuItem>[
            _MenuItem('Dashboard', Icons.dashboard_outlined, '/school/student'),
            _MenuItem('My Calendar', Icons.calendar_month_outlined, '/school/student/calendar'),
            _MenuItem('Timetable', Icons.schedule_outlined, '/school/student/timetable'),
            _MenuItem('My Activities', Icons.timeline_outlined, '/school/student/activities'),
            _MenuItem('Notifications', Icons.notifications_none_outlined, '/school/student/notifications'),
            _MenuItem('Attendance', Icons.event_available_outlined, '/school/student/attendance'),
            _MenuItem('Homework', Icons.assignment_outlined, '/school/student/homework'),
            _MenuItem('Examinations', Icons.fact_check_outlined, '/school/student/exams'),
            _MenuItem('Fees', Icons.payments_outlined, '/school/student/fees'),
            _MenuItem('Settings', Icons.settings_outlined, '/menu/settings'),
          ]
        : <_MenuItem>[
            for (final item in [
              ...SideMenu.items.take(quizAt + 1),
              if (isAdmin(session.role) || session.role == 'TEACHER') const _MenuItem('Create Test', Icons.assignment_outlined, '/tests'),
              if (isAdmin(session.role) || session.role == 'TEACHER') const _MenuItem('Give test', Icons.fact_check_outlined, '/tests/give'),
              if (session.role == 'STUDENT') const _MenuItem('Tests & Exams', Icons.fact_check_outlined, '/tests'),
              if (isAdmin(session.role)) const _MenuItem('Schedule class', Icons.event_outlined, '/admin/schedule-class'),
              if (isAdmin(session.role)) const _MenuItem('Send message', Icons.send_outlined, '/admin/broadcast'),
              ...SideMenu.items.skip(quizAt + 1),
            ])
              if (menuAllowed(item)) item,
          ];
    const drawerTheme = TextStyle(color: SidebarColors.text, fontWeight: FontWeight.w600);
    const drawerSub = TextStyle(color: SidebarColors.textMuted, fontSize: 13);
    final routeUri = GoRouter.maybeOf(context) == null ? Uri(path: '/') : GoRouterState.of(context).uri;
    final location = routeUri.path;
    final locationWithQuery = routeUri.hasQuery ? '${routeUri.path}?${routeUri.query}' : routeUri.path;

    final collapsed = widget.collapsed;
    final panel = SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SidebarBrandHeader(
              collapsed: collapsed,
              onTap: () => _go(
                context,
                isSchoolStudent(session.role, session.studentType) ? '/school/student' : '/home',
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
            if (collapsed)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                child: Tooltip(
                  message: session.fullName ?? 'Fairyland',
                  child: CircleAvatar(
                    radius: 16,
                    backgroundColor: Colors.white,
                    foregroundColor: SidebarColors.background,
                    child: const Icon(Icons.person_outline, size: 18),
                  ),
                ),
              )
            else
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: Colors.white,
                  foregroundColor: SidebarColors.background,
                  child: const Icon(Icons.person_outline),
                ),
                title: Text(session.fullName ?? 'Fairyland', style: drawerTheme),
                subtitle: Text(roleLabel(session.role), style: drawerSub),
              ),
            if (isSchoolStudent(session.role, session.studentType))
              _ExpandableSidebarGroup(
                expansionId: SidebarExpansion.schoolStudentPortal,
                title: 'School',
                icon: Icons.school_outlined,
                collapsed: collapsed,
                underRoute: location.startsWith('/school/student'),
                onHeaderTap: () => _go(context, '/school/student'),
                children: [
                  for (final item in visible)
                    SidebarNavTile(
                      icon: item.icon,
                      label: item.label,
                      iconOnly: collapsed,
                      dense: true,
                      nested: true,
                      selected: _SideMenuState._routeSelected(item.path, location),
                      onTap: () => _go(context, item.path),
                    ),
                ],
              )
            else ...[
              if (canSchoolDashboard(session.role) && (isAdmin(session.role) || on('school_manage')))
                _SchoolMenu(
                  admin: isAdmin(session.role),
                  currentPath: location,
                  pinnedRail: widget.pinnedRail,
                  collapsed: collapsed,
                  showHrm: (isAdmin(session.role) || session.role == 'TEACHER') && (isAdmin(session.role) || on('hrm')),
                  showHrmAdmin: isAdmin(session.role) && (on('hrm_manage') || on('leave_admin_override')),
                ),
              if (visible.isNotEmpty)
                _CoachingMenu(
                  items: visible,
                  currentPath: location,
                  locationWithQuery: locationWithQuery,
                  pinnedRail: widget.pinnedRail,
                  collapsed: collapsed,
                  showCoachingHome: isAdmin(session.role) ||
                      session.role == 'TEACHER' ||
                      isCoachingStudent(session.role, session.studentType),
                  showBatchManagement: isAdmin(session.role) || session.role == 'TEACHER',
                ),
            ],
                ],
              ),
            ),
          ],
        ),
      );
    if (widget.pinnedRail) {
      return Material(color: SidebarColors.background, child: panel);
    }
    return Drawer(
      width: CoachLayout.drawerWidth(context),
      backgroundColor: SidebarColors.background,
      child: panel,
    );
  }

  static bool _routeSelected(String path, String location) {
    if (path == '/menus') return location == '/menus' || location.startsWith('/menus/');
    if (path == '/tests') return location.startsWith('/tests') && !location.startsWith('/tests/give');
    if (path == '/tests/give') return location.startsWith('/tests/give');
    return location == path || location.startsWith('$path/');
  }
}

class _MenuItem {
  const _MenuItem(this.label, this.icon, this.path);
  final String label;
  final IconData icon;
  final String path;
}

class _AdminMenuTree extends ConsumerStatefulWidget {
  const _AdminMenuTree({required this.currentPath, this.pinnedRail = false});

  final String currentPath;
  final bool pinnedRail;

  @override
  ConsumerState<_AdminMenuTree> createState() => _AdminMenuTreeState();
}

class _AdminMenuTreeState extends ConsumerState<_AdminMenuTree> {
  List<Map<String, dynamic>> rows = [];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final loaded = menuTree(await ref.read(apiProvider).menuOptions());
      if (!mounted) return;
      setState(() => rows = loaded);
      _expandAncestorsOfCurrent();
    } catch (_) {}
  }

  bool _hasChild(String id) => rows.any((row) => row['parentId']?.toString() == id);

  String? _parentOf(String id) {
    for (final row in rows) {
      if (row['id'].toString() == id) return row['parentId']?.toString();
    }
    return null;
  }

  void _expandAncestorsOfCurrent() {
    final match = RegExp(r'menuId=([^&]+)').firstMatch(widget.currentPath);
    var id = match?.group(1);
    if (id == null || id.isEmpty) return;
    final expansion = ref.read(sidebarExpansionProvider);
    var parent = _parentOf(id);
    while (parent != null && parent.isNotEmpty) {
      expansion.ensureOpen(SidebarExpansion.adminMenu(parent));
      parent = _parentOf(parent);
    }
  }

  bool _isShown(Map<String, dynamic> item, SidebarExpansion expansion) {
    var parent = item['parentId']?.toString();
    while (parent != null && parent.isNotEmpty) {
      if (!expansion.isOpen(SidebarExpansion.adminMenu(parent))) return false;
      parent = _parentOf(parent);
    }
    return true;
  }

  void _collapseBranch(SidebarExpansion expansion, String id) {
    final key = SidebarExpansion.adminMenu(id);
    if (expansion.isOpen(key)) {
      expansion.toggle(key, currentlyOpen: true);
    }
    for (final row in rows) {
      if (row['parentId']?.toString() == id) {
        _collapseBranch(expansion, row['id'].toString());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    final expansion = ref.watch(sidebarExpansionProvider);
    return Column(
      children: [
        for (final item in rows)
          if (_isShown(item, expansion)) ...[
            Builder(
              builder: (context) {
                final depth = (item['depth'] as num?)?.toInt() ?? 0;
                final leftPad = depth == 0 ? 12.0 : 22.0 + (depth - 1) * 12;
                final id = item['id'].toString();
                final selected = widget.currentPath.contains('menuId=$id');
                return Padding(
                  padding: EdgeInsets.only(left: leftPad, right: 6),
                  child: SidebarNavTile(
                    icon: Icons.folder_outlined,
                    label: item['name']?.toString() ?? 'Menu',
                    dense: true,
                    nested: depth > 0,
                    selected: selected,
                    onTap: () {
                      if (_hasChild(id)) {
                        final open = expansion.isOpen(SidebarExpansion.adminMenu(id));
                        if (open) {
                          _collapseBranch(expansion, id);
                        } else {
                          expansion.ensureOpen(SidebarExpansion.adminMenu(id));
                        }
                        return;
                      }
                      var parent = _parentOf(id);
                      while (parent != null && parent.isNotEmpty) {
                        expansion.ensureOpen(SidebarExpansion.adminMenu(parent));
                        parent = _parentOf(parent);
                      }
                      if (!widget.pinnedRail) Navigator.pop(context);
                      context.go('/menus?menuId=$id');
                    },
                  ),
                );
              },
            ),
          ],
      ],
    );
  }
}

class _ExpandableSidebarGroup extends ConsumerWidget {
  const _ExpandableSidebarGroup({
    required this.expansionId,
    required this.title,
    required this.icon,
    required this.children,
    required this.underRoute,
    this.collapsed = false,
    this.onHeaderTap,
  });

  final String expansionId;
  final String title;
  final IconData icon;
  final List<Widget> children;
  final bool underRoute;
  final bool collapsed;
  final VoidCallback? onHeaderTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expansion = ref.watch(sidebarExpansionProvider);
    if (collapsed) {
      return SidebarNavTile(
        icon: icon,
        label: title,
        iconOnly: true,
        selected: underRoute,
        onTap: () => onHeaderTap?.call(),
      );
    }
    final expanded = expansion.isOpen(expansionId, underRoute: underRoute);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ExpandableSidebarHeader(
          title: title,
          icon: icon,
          expanded: expanded,
          selected: underRoute && !expanded,
          onToggle: () => expansion.toggle(expansionId, currentlyOpen: expanded),
          onTitleTap: onHeaderTap,
        ),
        if (expanded) ...children,
      ],
    );
  }
}

class _ExpandableSidebarHeader extends StatelessWidget {
  const _ExpandableSidebarHeader({
    required this.title,
    required this.icon,
    required this.expanded,
    required this.selected,
    required this.onToggle,
    this.onTitleTap,
  });

  final String title;
  final IconData icon;
  final bool expanded;
  final bool selected;
  final VoidCallback onToggle;
  final VoidCallback? onTitleTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 2, 8, 2),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTitleTap ?? onToggle,
          hoverColor: SidebarColors.hover,
          borderRadius: BorderRadius.circular(10),
          child: Ink(
            decoration: BoxDecoration(
              color: selected ? SidebarColors.active : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
              child: Row(
                children: [
                  Icon(icon, size: 22, color: SidebarColors.text),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(color: SidebarColors.text, fontWeight: FontWeight.w600, fontSize: 14),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    tooltip: expanded ? 'Collapse' : 'Expand',
                    onPressed: onToggle,
                    icon: Icon(
                      expanded ? Icons.expand_less : Icons.expand_more,
                      color: SidebarColors.textMuted,
                      size: 22,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CoachingMenu extends ConsumerWidget {
  const _CoachingMenu({
    required this.items,
    required this.currentPath,
    required this.locationWithQuery,
    this.pinnedRail = false,
    this.collapsed = false,
    this.showCoachingHome = true,
    this.showBatchManagement = false,
  });

  final List<_MenuItem> items;
  final String currentPath;
  final String locationWithQuery;
  final bool pinnedRail;
  final bool collapsed;
  final bool showCoachingHome;
  final bool showBatchManagement;

  bool _coachingRoute(String location) {
    if (location.startsWith('/school/manage') || location.startsWith('/school/student')) return false;
    if (location.startsWith('/hrm')) return false;
    if (location.startsWith('/coaching/batches')) return true;
    if (location == '/home') return true;
    if (location.startsWith('/content') || location.startsWith('/tests') || location.startsWith('/admin')) {
      return true;
    }
    if (location == '/menus' || location.startsWith('/menus')) return true;
    return items.any((item) => _SideMenuState._routeSelected(item.path, location));
  }

  void _go(BuildContext context, String path) {
    if (!pinnedRail) {
      final scaffold = Scaffold.maybeOf(context);
      if (scaffold != null && scaffold.hasDrawer && scaffold.isDrawerOpen) {
        scaffold.closeDrawer();
      }
    }
    context.go(path);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final underCoaching = _coachingRoute(currentPath);
    if (collapsed) {
      return SidebarNavTile(
        icon: Icons.cast_for_education_outlined,
        label: 'Coaching',
        iconOnly: true,
        selected: underCoaching,
        onTap: () {
          ref.read(sidebarExpansionProvider).ensureOpen(SidebarExpansion.coachingManage);
          _go(context, showCoachingHome ? '/home' : (items.isNotEmpty ? items.first.path : '/home'));
        },
      );
    }
    return _ExpandableSidebarGroup(
      expansionId: SidebarExpansion.coachingManage,
      title: 'Coaching',
      icon: Icons.cast_for_education_outlined,
      collapsed: false,
      underRoute: underCoaching,
      onHeaderTap: () {
        ref.read(sidebarExpansionProvider).ensureOpen(SidebarExpansion.coachingManage);
        _go(context, showCoachingHome ? '/home' : (items.isNotEmpty ? items.first.path : '/home'));
      },
      children: [
        if (showCoachingHome)
          Padding(
            padding: const EdgeInsets.only(left: 22, right: 6),
            child: SidebarNavTile(
              icon: Icons.dashboard_customize_outlined,
              label: 'Coaching home',
              dense: true,
              nested: true,
              selected: currentPath == '/home',
              onTap: () => _go(context, '/home'),
            ),
          ),
        if (showBatchManagement)
          Padding(
            padding: const EdgeInsets.only(left: 22, right: 6),
            child: SidebarNavTile(
              icon: Icons.groups_3_outlined,
              label: 'Batches',
              dense: true,
              nested: true,
              selected: currentPath.startsWith('/coaching/batches') || currentPath.startsWith('/school/manage/batches'),
              onTap: () => _go(context, '/coaching/batches'),
            ),
          ),
        for (final item in items) ...[
          Padding(
            padding: const EdgeInsets.only(left: 22, right: 6),
            child: SidebarNavTile(
              icon: item.icon,
              label: item.label,
              dense: true,
              nested: true,
              selected: _SideMenuState._routeSelected(item.path, currentPath),
              onTap: () => _go(context, item.path),
            ),
          ),
          if (item.path == '/menus')
            _AdminMenuTree(currentPath: locationWithQuery, pinnedRail: pinnedRail),
        ],
      ],
    );
  }
}

class _SchoolMenu extends ConsumerWidget {
  const _SchoolMenu({
    required this.admin,
    required this.currentPath,
    this.pinnedRail = false,
    this.collapsed = false,
    this.showHrm = false,
    this.showHrmAdmin = false,
  });

  final bool admin;
  final String currentPath;
  final bool pinnedRail;
  final bool collapsed;
  final bool showHrm;
  final bool showHrmAdmin;

  bool _schoolRoute(String path) {
    return path.startsWith('/school/manage') || path.startsWith('/hrm');
  }

  void _openRoute(BuildContext context, WidgetRef ref, String route) {
    ref.read(sidebarExpansionProvider).ensureOpen(SidebarExpansion.schoolManage);
    if (!pinnedRail) {
      final scaffold = Scaffold.maybeOf(context);
      if (scaffold != null && scaffold.hasDrawer && scaffold.isDrawerOpen) {
        scaffold.closeDrawer();
      }
    }
    context.go(route);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final underRoute = _schoolRoute(currentPath);
  return _ExpandableSidebarGroup(
      expansionId: SidebarExpansion.schoolManage,
      title: 'School',
      icon: Icons.school_outlined,
      collapsed: collapsed,
      underRoute: underRoute,
      onHeaderTap: () => _openRoute(context, ref, SchoolManageMenu.defaultRoute),
      children: [
        for (final item in SchoolManageMenu.visibleItems(admin: admin))
          Padding(
            padding: const EdgeInsets.only(left: 22, right: 6),
            child: SidebarNavTile(
              icon: item.icon,
              label: item.label,
              dense: true,
              nested: true,
              selected: _SideMenuState._routeSelected(item.route.split('?').first, currentPath),
              onTap: () => _openRoute(context, ref, item.route),
            ),
          ),
        if (showHrm)
          Padding(
            padding: const EdgeInsets.only(left: 22, right: 6),
            child: SidebarNavTile(
              icon: Icons.badge_outlined,
              label: 'HRM',
              dense: true,
              nested: true,
              selected: currentPath.startsWith('/hrm') && !currentPath.startsWith('/hrm/manage'),
              onTap: () => _openRoute(context, ref, '/hrm/attendance'),
            ),
          ),
        if (showHrmAdmin)
          Padding(
            padding: const EdgeInsets.only(left: 22, right: 6),
            child: SidebarNavTile(
              icon: Icons.admin_panel_settings_outlined,
              label: 'HRM admin',
              dense: true,
              nested: true,
              selected: currentPath.startsWith('/hrm/manage'),
              onTap: () => _openRoute(context, ref, '/hrm/manage'),
            ),
          ),
      ],
    );
  }
}

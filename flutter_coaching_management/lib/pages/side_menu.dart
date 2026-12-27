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
import '../widgets/sidebar_toggle_button.dart';

/// Coaching app sidebar (no school-management UI).
class SideMenu extends ConsumerStatefulWidget {
  const SideMenu({
    super.key,
    this.schoolSection = SideMenuSchoolSection.full,
    this.pinnedRail = false,
    this.collapsed = false,
    this.onToggleCollapsed,
  });

  /// When true, menu is a fixed left column (not a drawer); skip closing drawer on navigate.
  final bool pinnedRail;

  /// Icon rail with compact logo (desktop collapse).
  final bool collapsed;

  /// Collapses or expands the pinned left menu.
  final VoidCallback? onToggleCollapsed;

  final SideMenuSchoolSection schoolSection;

  @override
  ConsumerState<SideMenu> createState() => _SideMenuState();

  static const items = <_MenuItem>[
    _MenuItem('Content & Videos', Icons.video_library_outlined, '/content'),
    _MenuItem('Content library', Icons.inventory_2_outlined, '/lms/content-library'),
    _MenuItem('Learning plans', Icons.route_outlined, '/lms/plans'),
    _MenuItem('Assignments', Icons.assignment_turned_in_outlined, '/lms/assignments'),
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
        '/lms/content-library' => 'content_library',
        '/lms/plans' => 'learning_plans',
        '/lms/assignments' => 'learning_assignments',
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
        '/coaching/courses' => 'course_management',
        _ => null,
      };
    }
    bool forRole(String? key) {
      if (isAdmin(session.role)) return true;
      const teacher = {
        'content_studio',
        'content_library',
        'learning_plans',
        'learning_assignments',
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
        'course_management',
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
    const adminHiddenPaths = {
      '/menu/upload-video',
      '/menu/upload-advanced',
      '/menu/video-library-setup',
      '/menu/upload',
      '/menus',
      '/lms/content-library',
    };

    bool menuAllowed(_MenuItem item) {
      if (item.path == '/coaching/courses') {
        return isAdmin(session.role) || session.role == 'TEACHER';
      }
      if (isAdmin(session.role) && adminHiddenPaths.contains(item.path)) return false;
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

    final quizAt = SideMenu.items.indexWhere((item) => item.path == '/menu/quiz');
    final visible = session.role == 'STUDENT'
        ? const <_MenuItem>[
            _MenuItem('Dashboard', Icons.dashboard_outlined, '/home'),
            _MenuItem('My Courses', Icons.menu_book_outlined, '/content/learning'),
            _MenuItem('Explore Courses', Icons.explore_outlined, '/content/explore'),
            _MenuItem('Assignments', Icons.assignment_turned_in_outlined, '/coaching/assignments'),
            _MenuItem('Tests', Icons.fact_check_outlined, '/tests'),
            _MenuItem('Live Classes', Icons.videocam_outlined, '/home?tab=classes'),
            _MenuItem('Profile', Icons.person_outline, '/profile'),
          ]
        : <_MenuItem>[
            for (final item in [
              ...SideMenu.items.take(quizAt + 1),
              if (isAdmin(session.role) || session.role == 'TEACHER') const _MenuItem('Create Test', Icons.assignment_outlined, '/tests'),
              if (isAdmin(session.role) || session.role == 'TEACHER') const _MenuItem('Give test', Icons.fact_check_outlined, '/tests/give'),
              if (isAdmin(session.role) || session.role == 'TEACHER') const _MenuItem('Schedule class', Icons.event_outlined, '/admin/schedule-class'),
              if (isAdmin(session.role)) const _MenuItem('Send message', Icons.send_outlined, '/admin/broadcast'),
              if (isAdmin(session.role)) const _MenuItem('Account access', Icons.toggle_on_outlined, '/admin/user-access'),
              if (isAdmin(session.role)) const _MenuItem('Check User status', Icons.fact_check_outlined, '/admin/user-status'),
              ...SideMenu.items.skip(quizAt + 1),
            ])
              if (menuAllowed(item)) item,
          ];
    const drawerTheme = TextStyle(color: SidebarColors.text, fontWeight: FontWeight.w600);
    const drawerSub = TextStyle(color: SidebarColors.textMuted, fontSize: 13);
    final routeUri = GoRouter.maybeOf(context) == null ? Uri(path: '/') : GoRouterState.of(context).uri;
    final location = routeUri.path;
    final locationWithQuery = routeUri.hasQuery ? '${routeUri.path}?${routeUri.query}' : routeUri.path;

    final role = session.role;
    final showHrmStaff = isAdmin(role) || role == 'TEACHER';
    final showHrmAdmin = isAdmin(role);

    final collapsed = widget.collapsed;
    final panel = SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SidebarBrandHeader(
              collapsed: collapsed,
              onTap: () => _go(context, '/home'),
              trailing: widget.pinnedRail && widget.onToggleCollapsed != null
                  ? SidebarToggleButton(
                      expanded: !collapsed,
                      light: true,
                      onPressed: widget.onToggleCollapsed!,
                    )
                  : null,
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
            if (isAdmin(session.role) || session.role == 'TEACHER')
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                child: SidebarNavTile(
                  icon: Icons.library_books_outlined,
                  label: isAdmin(session.role) ? 'All courses' : 'My courses',
                  iconOnly: collapsed,
                  selected: location.startsWith('/coaching/courses'),
                  onTap: () => _go(context, '/coaching/courses'),
                ),
              ),
            if (isAdmin(session.role) || session.role == 'TEACHER')
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                child: SidebarNavTile(
                  icon: Icons.menu_book_outlined,
                  label: 'Subjects',
                  iconOnly: collapsed,
                  selected: location.startsWith('/coaching/manage-subjects'),
                  onTap: () => _go(context, '/coaching/manage-subjects'),
                ),
              ),
            if (showHrmStaff)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                child: SidebarNavTile(
                  icon: Icons.badge_outlined,
                  label: 'HRM',
                  iconOnly: collapsed,
                  selected: location.startsWith('/hrm') && !location.startsWith('/hrm/manage'),
                  onTap: () => _go(context, '/hrm/attendance'),
                ),
              ),
            if (showHrmAdmin)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                child: SidebarNavTile(
                  icon: Icons.admin_panel_settings_outlined,
                  label: 'HRM admin',
                  iconOnly: collapsed,
                  selected: location.startsWith('/hrm/manage'),
                  onTap: () => _go(context, '/hrm/manage'),
                ),
              ),
            if (visible.isNotEmpty && session.role == 'STUDENT')
              for (final item in visible)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 2, 8, 2),
                  child: SidebarNavTile(
                    icon: item.icon,
                    label: item.label,
                    iconOnly: collapsed,
                    selected: _studentMenuSelected(item.path, location, locationWithQuery),
                    onTap: () => _go(context, item.path),
                  ),
                )
            else if (visible.isNotEmpty)
              _CoachingMenu(
                items: visible,
                currentPath: location,
                locationWithQuery: locationWithQuery,
                pinnedRail: widget.pinnedRail,
                collapsed: collapsed,
                showCoachingHome: isAdmin(session.role) || session.role == 'TEACHER',
                showBatchManagement: isAdmin(session.role) || session.role == 'TEACHER',
                showHrmStaff: showHrmStaff,
                showHrmAdmin: showHrmAdmin,
              ),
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

  static bool _studentMenuSelected(String path, String location, String locationWithQuery) {
    if (path == '/home') return location == '/home' && !locationWithQuery.contains('tab=');
    if (path.contains('?')) return locationWithQuery == path || locationWithQuery.startsWith('$path&');
    return _routeSelected(path, location);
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
      final loaded = menuTree(menusForStudyPicker(await ref.read(apiProvider).menuOptions()));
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
    this.showHrmStaff = false,
    this.showHrmAdmin = false,
  });

  final List<_MenuItem> items;
  final String currentPath;
  final String locationWithQuery;
  final bool pinnedRail;
  final bool collapsed;
  final bool showCoachingHome;
  final bool showBatchManagement;
  final bool showHrmStaff;
  final bool showHrmAdmin;

  bool _coachingRoute(String location) {
    if (location.startsWith('/school/manage') || location.startsWith('/school/student')) return false;
    if (location.startsWith('/hrm')) return true;
    if (location.startsWith('/coaching/')) return true;
    if (location.startsWith('/coaching/batches')) return true;
    if (location.startsWith('/coaching/assignments')) return true;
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
        if (showBatchManagement && isAdmin(ref.watch(sessionProvider).role))
          Padding(
            padding: const EdgeInsets.only(left: 22, right: 6),
            child: SidebarNavTile(
              icon: Icons.admin_panel_settings_outlined,
              label: 'Coaching management',
              dense: true,
              nested: true,
                  selected: currentPath.startsWith('/coaching/manage') ||
                  currentPath.startsWith('/coaching/batch') ||
                  currentPath.startsWith('/coaching/subjects') ||
                  currentPath.startsWith('/coaching/manage-subjects') ||
                  currentPath.startsWith('/coaching/content-library') ||
                  currentPath.startsWith('/admin/user-access'),
              onTap: () => _go(context, '/coaching/manage'),
            ),
          ),
        if (showBatchManagement && isAdmin(ref.watch(sessionProvider).role))
          Padding(
            padding: const EdgeInsets.only(left: 22, right: 6),
            child: SidebarNavTile(
              icon: Icons.toggle_on_outlined,
              label: 'Account access',
              dense: true,
              nested: true,
              selected: currentPath.startsWith('/admin/user-access'),
              onTap: () => _go(context, '/admin/user-access'),
            ),
          ),
        if (showBatchManagement && isAdmin(ref.watch(sessionProvider).role))
          Padding(
            padding: const EdgeInsets.only(left: 22, right: 6),
            child: SidebarNavTile(
              icon: Icons.fact_check_outlined,
              label: 'Check User status',
              dense: true,
              nested: true,
              selected: currentPath.startsWith('/admin/user-status'),
              onTap: () => _go(context, '/admin/user-status'),
            ),
          ),
        if (showBatchManagement)
          Padding(
            padding: const EdgeInsets.only(left: 22, right: 6),
            child: SidebarNavTile(
              icon: Icons.library_books_outlined,
              label: isAdmin(ref.watch(sessionProvider).role) ? 'All courses' : 'My courses',
              dense: true,
              nested: true,
              selected: currentPath.startsWith('/coaching/courses'),
              onTap: () => _go(context, '/coaching/courses'),
            ),
          ),
        if (showBatchManagement && !isAdmin(ref.watch(sessionProvider).role))
          Padding(
            padding: const EdgeInsets.only(left: 22, right: 6),
            child: SidebarNavTile(
              icon: Icons.menu_book_outlined,
              label: 'Subjects',
              dense: true,
              nested: true,
              selected: currentPath.startsWith('/coaching/courses') || currentPath.startsWith('/content'),
              onTap: () => _go(context, '/coaching/courses'),
            ),
          ),
        if (showBatchManagement) ..._assignmentMenuTiles(context, ref, currentPath),
        if (showHrmStaff)
          Padding(
            padding: const EdgeInsets.only(left: 22, right: 6),
            child: SidebarNavTile(
              icon: Icons.badge_outlined,
              label: 'HRM',
              dense: true,
              nested: true,
              selected: currentPath.startsWith('/hrm') && !currentPath.startsWith('/hrm/manage'),
              onTap: () => _go(context, '/hrm/attendance'),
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
              onTap: () => _go(context, '/hrm/manage'),
            ),
          ),
        if (ref.watch(sessionProvider).role == 'STUDENT') ..._assignmentMenuTiles(context, ref, currentPath),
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

List<Widget> _assignmentMenuTiles(BuildContext context, WidgetRef ref, String currentPath) {
  final role = ref.watch(sessionProvider).role;
  final items = <({String label, IconData icon, String path})>[];
  if (isAdmin(role)) {
    items.addAll(const [
      (label: 'All Assignments', icon: Icons.assignment_outlined, path: '/coaching/assignments'),
      (label: 'Create Assignment', icon: Icons.note_add_outlined, path: '/coaching/assignments/new'),
      (label: 'Submissions', icon: Icons.inbox_outlined, path: '/coaching/assignments?view=submissions'),
      (label: 'Results', icon: Icons.grading_outlined, path: '/coaching/assignments?view=results'),
    ]);
  } else if (role == 'TEACHER') {
    items.add(const (label: 'Create Assignment', icon: Icons.note_add_outlined, path: '/coaching/assignments/new'));
  } else if (role == 'STUDENT') {
    items.addAll(const [
      (label: 'My Assignments', icon: Icons.assignment_outlined, path: '/coaching/assignments'),
      (label: 'Pending', icon: Icons.pending_actions_outlined, path: '/coaching/assignments?view=pending'),
      (label: 'Submitted', icon: Icons.task_alt_outlined, path: '/coaching/assignments?view=submitted'),
      (label: 'Results', icon: Icons.grading_outlined, path: '/coaching/assignments?view=results'),
    ]);
  }
  if (items.isEmpty) return const [];
  final location = GoRouter.maybeOf(context) == null ? currentPath : GoRouterState.of(context).uri.toString();
  return [
    for (final item in items)
      Padding(
        padding: const EdgeInsets.only(left: 22, right: 6),
        child: SidebarNavTile(
          icon: item.icon,
          label: item.label,
          dense: true,
          nested: true,
          selected: _assignmentRouteSelected(item.path, location, currentPath),
          onTap: () {
            final scaffold = Scaffold.maybeOf(context);
            if (scaffold != null && scaffold.hasDrawer && scaffold.isDrawerOpen) {
              scaffold.closeDrawer();
            }
            context.go(item.path);
          },
        ),
      ),
  ];
}

bool _assignmentRouteSelected(String path, String location, String currentPath) {
  if (path == '/coaching/assignments') {
    return currentPath == '/coaching/assignments' && !location.contains('view=');
  }
  if (path.startsWith('/coaching/assignments?')) {
    return location.contains(path.split('?').last);
  }
  return currentPath == path;
}

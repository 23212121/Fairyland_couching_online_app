import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../menu_rights.dart';
import '../session.dart';
import '../router_utils.dart';
import '../theme/sidebar_colors.dart';
import '../widgets/fairyland_logo.dart';
import '../widgets/sidebar_nav_tile.dart';
import 'school/school_manage_menu.dart';

/// [schoolSection] — when `compact`, only a link back to the school dashboard (used inside School manage).
class SideMenu extends ConsumerStatefulWidget {
  const SideMenu({super.key, this.schoolSection = SideMenuSchoolSection.full, this.pinnedRail = false});

  /// When true, menu is a fixed left column (not a drawer); skip closing drawer on navigate.
  final bool pinnedRail;

  final SideMenuSchoolSection schoolSection;

  @override
  ConsumerState<SideMenu> createState() => _SideMenuState();

  static const items = <_MenuItem>[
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
        '/tests' => 'create_test',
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
              const _MenuItem('Give test', Icons.fact_check_outlined, '/tests/give'),
              if (isAdmin(session.role)) const _MenuItem('Schedule class', Icons.event_outlined, '/admin/schedule-class'),
              if (isAdmin(session.role)) const _MenuItem('Send message', Icons.send_outlined, '/admin/broadcast'),
              ...SideMenu.items.skip(quizAt + 1),
            ])
              if (menuAllowed(item)) item,
          ];
    const drawerTheme = TextStyle(color: SidebarColors.text, fontWeight: FontWeight.w600);
    const drawerSub = TextStyle(color: SidebarColors.textMuted, fontSize: 13);
    final location = currentRoutePath(context);

    final panel = SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Align(alignment: Alignment.centerLeft, child: FairylandLogo(height: 40, onDark: true)),
            ),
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
              SidebarNavTile(
                icon: Icons.school_outlined,
                label: 'School home',
                selected: location.startsWith('/school/student'),
                onTap: () => _go(context, '/school/student'),
              )
            else if (isAdmin(session.role) || session.role == 'TEACHER' || isCoachingStudent(session.role, session.studentType))
              SidebarNavTile(
                icon: Icons.dashboard_customize_outlined,
                label: 'Coaching home',
                selected: location == '/home',
                onTap: () => _go(context, '/home'),
              ),
            const Divider(color: SidebarColors.divider),
            if (canSchoolDashboard(session.role) &&
                widget.schoolSection != SideMenuSchoolSection.hidden &&
                (isAdmin(session.role) || on('school_manage')))
              _SchoolMenu(admin: isAdmin(session.role), currentPath: location, pinnedRail: widget.pinnedRail),
            if ((isAdmin(session.role) || session.role == 'TEACHER') && (isAdmin(session.role) || on('hrm')))
              SidebarNavTile(
                icon: Icons.badge_outlined,
                label: 'HRM',
                selected: location.startsWith('/hrm') && !location.startsWith('/hrm/manage'),
                onTap: () => _go(context, '/hrm/attendance'),
              ),
            if (isAdmin(session.role) && (isAdmin(session.role) || on('hrm_manage') || on('leave_admin_override')))
              SidebarNavTile(
                icon: Icons.admin_panel_settings_outlined,
                label: 'HRM Admin',
                selected: location.startsWith('/hrm/manage'),
                onTap: () => _go(context, '/hrm/manage'),
              ),
            if (widget.schoolSection == SideMenuSchoolSection.hidden && visible.isNotEmpty) ...[
              const Divider(color: SidebarColors.divider),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: Text('Coaching app menus', style: TextStyle(fontWeight: FontWeight.w700, color: SidebarColors.text)),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  'Upload, quiz, tests, and more. School tabs stay in the left panel.',
                  style: TextStyle(fontSize: 12, color: SidebarColors.textMuted),
                ),
              ),
            ],
            for (final item in visible) ...[
              SidebarNavTile(
                icon: item.icon,
                label: item.label,
                selected: _SideMenuState._routeSelected(item.path, location),
                onTap: () => _go(context, item.path),
              ),
              if (item.path == '/menus') _AdminMenuTree(currentPath: location, pinnedRail: widget.pinnedRail),
            ],
          ],
        ),
      );
    if (widget.pinnedRail) {
      return Material(color: SidebarColors.background, child: panel);
    }
    return Drawer(backgroundColor: SidebarColors.background, child: panel);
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
  final expanded = <String>{};

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final loaded = menuTree(await ref.read(apiProvider).menuOptions());
      if (mounted) setState(() => rows = loaded);
    } catch (_) {}
  }

  bool _hasChild(String id) => rows.any((row) => row['parentId']?.toString() == id);

  bool _isShown(Map<String, dynamic> item) {
    var parent = item['parentId']?.toString();
    while (parent != null && parent.isNotEmpty) {
      if (!expanded.contains(parent)) return false;
      String? next;
      for (final row in rows) {
        if (row['id'].toString() == parent) next = row['parentId']?.toString();
      }
      parent = next;
    }
    return true;
  }

  void _collapse(String id) {
    expanded.remove(id);
    for (final row in rows) {
      if (row['parentId']?.toString() == id) _collapse(row['id'].toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        for (final item in rows)
          if (_isShown(item)) ...[
            Builder(
              builder: (context) {
                final depth = (item['depth'] as num?)?.toInt() ?? 0;
                final leftPad = depth == 0 ? 12.0 : 22.0 + (depth - 1) * 12;
                return Padding(
                  padding: EdgeInsets.only(left: leftPad, right: 6),
                  child: SidebarNavTile(
                    icon: Icons.folder_outlined,
                    label: item['name']?.toString() ?? 'Menu',
                    dense: true,
                    nested: depth > 0,
                selected: widget.currentPath.contains('menuId=${item['id']}'),
                onTap: () {
                  final id = item['id'].toString();
                  if (_hasChild(id)) {
                    setState(() {
                      if (expanded.contains(id)) {
                        _collapse(id);
                      } else {
                        expanded.add(id);
                      }
                    });
                    return;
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

class _SchoolMenu extends StatefulWidget {
  const _SchoolMenu({required this.admin, required this.currentPath, this.pinnedRail = false});

  final bool admin;
  final String currentPath;
  final bool pinnedRail;

  @override
  State<_SchoolMenu> createState() => _SchoolMenuState();
}

class _SchoolMenuState extends State<_SchoolMenu> {
  bool expanded = false;

  void _openRoute(String route) {
    if (!widget.pinnedRail) {
      final scaffold = Scaffold.maybeOf(context);
      if (scaffold != null && scaffold.hasDrawer && scaffold.isDrawerOpen) {
        scaffold.closeDrawer();
      }
    }
    context.go(route);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 2, 8, 2),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => setState(() => expanded = !expanded),
              hoverColor: SidebarColors.hover,
              borderRadius: BorderRadius.circular(10),
              child: Ink(
                decoration: BoxDecoration(
                  color: widget.currentPath.startsWith('/school/manage') ? SidebarColors.active : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                  child: Row(
                    children: [
                      Icon(Icons.school_outlined, size: 22, color: SidebarColors.text),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'School manage',
                          style: TextStyle(color: SidebarColors.text, fontWeight: FontWeight.w600, fontSize: 14),
                        ),
                      ),
                      Icon(
                        expanded ? Icons.expand_less : Icons.expand_more,
                        color: SidebarColors.textMuted,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (expanded)
          for (final item in SchoolManageMenu.visibleItems(admin: widget.admin))
            Padding(
              padding: const EdgeInsets.only(left: 22, right: 6),
              child: SidebarNavTile(
                icon: item.icon,
                label: item.label,
                dense: true,
                nested: true,
                selected: _SideMenuState._routeSelected(item.route.split('?').first, widget.currentPath),
                onTap: () => _openRoute(item.route),
              ),
            ),
      ],
    );
  }
}

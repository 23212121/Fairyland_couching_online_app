import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../menu_rights.dart';
import '../session.dart';

class SideMenu extends ConsumerStatefulWidget {
  const SideMenu({super.key});

  @override
  ConsumerState<SideMenu> createState() => _SideMenuState();

  static const items = <_MenuItem>[
    _MenuItem('Upload', Icons.video_file_outlined, '/menu/upload'),
    _MenuItem('Study menus', Icons.account_tree_outlined, '/menus'),
    _MenuItem('Syllabus', Icons.view_list_outlined, '/menu/syllabus'),
    _MenuItem('Downloads', Icons.download_outlined, '/menu/downloads'),
    _MenuItem('Saved Items', Icons.bookmark_outline, '/menu/saved'),
    _MenuItem('Plus', Icons.workspace_premium_outlined, '/menu/plus'),
    _MenuItem('Pass Bookshala', Icons.menu_book_outlined, '/menu/bookshala'),
    _MenuItem('Khelo Quiz', Icons.quiz_outlined, '/menu/quiz'),
    _MenuItem('Ask Doubt', Icons.contact_support_outlined, '/menu/doubt'),
    _MenuItem('Wishlist', Icons.favorite_outline, '/menu/wishlist'),
    _MenuItem('Digital OMR', Icons.grid_on_outlined, '/menu/omr'),
    _MenuItem('Helpdesk', Icons.support_agent_outlined, '/menu/helpdesk'),
    _MenuItem('Scan QR code', Icons.qr_code_scanner_outlined, '/menu/scan'),
    _MenuItem('Settings', Icons.settings_outlined, '/menu/settings'),
  ];
}

class _SideMenuState extends ConsumerState<SideMenu> {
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
        '/menu/upload' => 'upload',
        '/menus' => 'study_menus',
        '/menu/syllabus' => 'syllabus',
        '/menu/downloads' => 'downloads',
        '/menu/saved' => 'saved',
        '/menu/plus' => 'plus',
        '/menu/bookshala' => 'bookshala',
        '/menu/quiz' => 'quiz',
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
    final quizAt = SideMenu.items.indexWhere((item) => item.path == '/menu/quiz');
    final visible = <_MenuItem>[
      for (final item in [
        ...SideMenu.items.take(quizAt + 1),
        if (isAdmin(session.role) || session.role == 'TEACHER') const _MenuItem('Create Test', Icons.assignment_outlined, '/tests'),
        const _MenuItem('Give test', Icons.fact_check_outlined, '/tests/give'),
        ...SideMenu.items.skip(quizAt + 1),
      ])
        if (forRole(keyFor(item.path)) && on(keyFor(item.path) ?? item.path)) item,
    ];
    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person_outline)),
              title: Text(session.fullName ?? 'Fairyland'),
              subtitle: Text(roleLabel(session.role)),
            ),
            const Divider(),
            if (isAdmin(session.role) && on('school_manage')) _SchoolMenu(on: on),
            if ((isAdmin(session.role) || session.role == 'TEACHER') && on('hrm'))
              ListTile(
                leading: const Icon(Icons.badge_outlined),
                title: const Text('HRM'),
                onTap: () {
                  Navigator.pop(context);
                  context.push('/hrm');
                },
              ),
            if (isAdmin(session.role) && on('hrm_manage'))
              ListTile(
                leading: const Icon(Icons.admin_panel_settings_outlined),
                title: const Text('HRM manage'),
                onTap: () {
                  Navigator.pop(context);
                  context.push('/hrm/manage');
                },
              ),
            if (session.role == 'TEACHER' && on('student_board'))
              ListTile(
                leading: const Icon(Icons.table_chart_outlined),
                title: const Text('Students'),
                onTap: () {
                  Navigator.pop(context);
                  context.push('/school/students');
                },
              ),
            for (final item in visible) ...[
              ListTile(
                leading: Icon(item.icon),
                title: Text(item.label),
                onTap: () {
                  Navigator.pop(context);
                  context.push(item.path);
                },
              ),
              if (item.path == '/menus') const _AdminMenuTree(),
            ],
          ],
        ),
      ),
    );
  }
}

class _MenuItem {
  const _MenuItem(this.label, this.icon, this.path);
  final String label;
  final IconData icon;
  final String path;
}

class _AdminMenuTree extends ConsumerStatefulWidget {
  const _AdminMenuTree();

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
    final session = ref.watch(sessionProvider);
    final headers = {if (session.accessToken != null) 'Authorization': 'Bearer ${session.accessToken}'};
    return Column(
      children: [
        for (final item in rows)
          if (_isShown(item))
            ListTile(
              dense: true,
              visualDensity: VisualDensity.compact,
              contentPadding: EdgeInsets.only(left: 28 + (((item['depth'] as num?)?.toInt() ?? 0) * 16), right: 16),
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  width: 28,
                  height: 28,
                  child: item['hasImage'] == true
                      ? Image.network(
                          '${session.apiBase}/api/menus/${item['id']}/image',
                          headers: headers,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFFE4DDD0), child: Icon(Icons.folder_outlined, size: 16)),
                        )
                      : const ColoredBox(color: Color(0xFFE4DDD0), child: Icon(Icons.folder_outlined, size: 16)),
                ),
              ),
              title: Text(item['name']?.toString() ?? 'Menu', maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: _hasChild(item['id'].toString()) ? Icon(expanded.contains(item['id'].toString()) ? Icons.expand_more : Icons.chevron_right, size: 20) : null,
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
                Navigator.pop(context);
                context.push('/menus?menuId=$id');
              },
            ),
      ],
    );
  }
}

class _SchoolMenu extends StatefulWidget {
  const _SchoolMenu({required this.on});

  final bool Function(String key) on;

  @override
  State<_SchoolMenu> createState() => _SchoolMenuState();
}

class _SchoolMenuState extends State<_SchoolMenu> {
  bool open = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.school_outlined),
          title: const Text('School manage'),
          trailing: Icon(open ? Icons.expand_more : Icons.chevron_right),
          onTap: () => setState(() => open = !open),
        ),
        if (open) ...[
          if (widget.on('teacher'))
            ListTile(
              dense: true,
              contentPadding: const EdgeInsets.only(left: 44, right: 16),
              leading: const Icon(Icons.person_outline, size: 20),
              title: const Text('Teacher'),
              onTap: () {
                Navigator.pop(context);
                context.push('/school?kind=teacher');
              },
            ),
          if (widget.on('teacher_onboard'))
            ListTile(
              dense: true,
              contentPadding: const EdgeInsets.only(left: 44, right: 16),
              leading: const Icon(Icons.badge_outlined, size: 20),
              title: const Text('Teacher onboard'),
              onTap: () {
                Navigator.pop(context);
                context.push('/school/onboard');
              },
            ),
          if (widget.on('student'))
            ListTile(
              dense: true,
              contentPadding: const EdgeInsets.only(left: 44, right: 16),
              leading: const Icon(Icons.school_outlined, size: 20),
              title: const Text('Student'),
              onTap: () {
                Navigator.pop(context);
                context.push('/school?kind=student');
              },
            ),
          if (widget.on('student_admission'))
            ListTile(
              dense: true,
              contentPadding: const EdgeInsets.only(left: 44, right: 16),
              leading: const Icon(Icons.how_to_reg_outlined, size: 20),
              title: const Text('Student admission'),
              onTap: () {
                Navigator.pop(context);
                context.push('/school/admission');
              },
            ),
          if (widget.on('student_board'))
            ListTile(
              dense: true,
              contentPadding: const EdgeInsets.only(left: 44, right: 16),
              leading: const Icon(Icons.table_chart_outlined, size: 20),
              title: const Text('Student board'),
              onTap: () {
                Navigator.pop(context);
                context.push('/school/students');
              },
            ),
          if (widget.on('menu_rights'))
            ListTile(
              dense: true,
              contentPadding: const EdgeInsets.only(left: 44, right: 16),
              leading: const Icon(Icons.rule_outlined, size: 20),
              title: const Text('Rights'),
              onTap: () {
                Navigator.pop(context);
                context.push('/school/rights');
              },
            ),
        ],
      ],
    );
  }
}

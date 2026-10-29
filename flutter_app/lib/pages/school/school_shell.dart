import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../format.dart';
import '../../session.dart';
import '../../theme/app_theme.dart';
import '../../theme/sidebar_colors.dart';
import '../../widgets/sidebar_nav_tile.dart';
import '../../widgets/sidebar_toggle_button.dart';
import '../side_menu.dart';
import 'classes/classes_menu.dart';
import 'school_manage_menu.dart';
import 'school_students_nav_group.dart';
import 'school_theme.dart';

class SchoolShell extends StatefulWidget {
  const SchoolShell({
    super.key,
    required this.session,
    required this.currentPath,
    required this.child,
    this.query = const {},
    this.topTab = SchoolTopTab.dashboard,
    this.embeddedInApp = false,
  });

  final Session session;
  final String currentPath;
  final Map<String, String> query;
  final SchoolTopTab topTab;
  final bool embeddedInApp;
  final Widget child;

  @override
  State<SchoolShell> createState() => _SchoolShellState();
}

class _SchoolShellState extends State<SchoolShell> {
  bool sideRailOpen = true;

  @override
  Widget build(BuildContext context) {
    final admin = isAdmin(widget.session.role);
    final compact = MediaQuery.sizeOf(context).width < 720;
    final showSideRail = !compact;
    // Always allow FAIRYLAND side menu on school pages (admin/teacher rights apply in [SideMenu]).
    final hasDrawer = widget.embeddedInApp || compact;

    Widget? drawer;
    if (compact) {
      drawer = Drawer(
        backgroundColor: SidebarColors.background,
        child: SafeArea(
          child: _SchoolSideNav(
            currentPath: widget.currentPath,
            query: widget.query,
            admin: admin,
            inDrawer: true,
          ),
        ),
      );
    } else if (widget.embeddedInApp) {
      drawer = const Drawer(child: SideMenu(schoolSection: SideMenuSchoolSection.hidden));
    }

    return Scaffold(
      backgroundColor: SchoolTheme.pageBg,
      drawer: drawer,
      body: SafeArea(
        top: false,
        bottom: true,
        child: Column(
          children: [
            _SchoolTopBar(
              session: widget.session,
              admin: admin,
              topTab: widget.topTab,
              embeddedInApp: widget.embeddedInApp,
              showMenuButton: hasDrawer,
              showInlineNav: false,
              showSideRailToggle: showSideRail,
              sideRailOpen: sideRailOpen,
              onToggleSideRail: showSideRail ? () => setState(() => sideRailOpen = !sideRailOpen) : null,
            ),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ClipRect(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      width: showSideRail && sideRailOpen ? (MediaQuery.sizeOf(context).width < 900 ? 240 : 260) : 0,
                      child: showSideRail && sideRailOpen
                          ? LayoutBuilder(
                              builder: (context, c) {
                                if (c.maxWidth < 48) return const SizedBox.shrink();
                                return _SchoolSideNav(
                                  currentPath: widget.currentPath,
                                  query: widget.query,
                                  admin: admin,
                                  compact: MediaQuery.sizeOf(context).width < 900,
                                );
                              },
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                  Expanded(
                    child: ScrollConfiguration(
                      behavior: const AppScrollBehavior(),
                      child: widget.child,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum SchoolTopTab { dashboard, students, teachers, classes, reports }

class _SchoolTopBar extends StatelessWidget {
  const _SchoolTopBar({
    required this.session,
    required this.admin,
    required this.topTab,
    this.embeddedInApp = false,
    this.showMenuButton = false,
    this.showInlineNav = true,
    this.showSideRailToggle = false,
    this.sideRailOpen = true,
    this.onToggleSideRail,
  });

  final Session session;
  final bool admin;
  final SchoolTopTab topTab;
  final bool embeddedInApp;
  final bool showMenuButton;
  final bool showInlineNav;
  final bool showSideRailToggle;
  final bool sideRailOpen;
  final VoidCallback? onToggleSideRail;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 720;
    final title = embeddedInApp ? 'School management' : 'School Admin';

    return Material(
      color: SchoolTheme.header,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 20, vertical: 8),
          child: Row(
            children: [
              if (embeddedInApp)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    if (context.canPop()) {
                      context.pop();
                    } else {
                      context.go('/home');
                    }
                  },
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  tooltip: 'Back',
                ),
              if (showMenuButton)
                Builder(
                  builder: (ctx) => IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Scaffold.maybeOf(ctx)?.openDrawer(),
                    icon: const Icon(Icons.menu, color: Colors.white),
                  ),
                ),
              if (!compact) ...[
                const Icon(Icons.school_outlined, color: Colors.white),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  compact && embeddedInApp ? 'School' : title,
                  style: TextStyle(color: Colors.white, fontSize: compact ? 16 : 18, fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ),
              if (showInlineNav)
                Flexible(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _link(context, 'Dashboard', SchoolTopTab.dashboard, '${SchoolTheme.managePrefix}/dashboard'),
                        _link(context, 'Students', SchoolTopTab.students, '${SchoolTheme.managePrefix}/students'),
                        if (admin) _link(context, 'Teachers', SchoolTopTab.teachers, '${SchoolTheme.managePrefix}/teachers'),
                        _link(context, 'Classes', SchoolTopTab.classes, '${SchoolTheme.managePrefix}/classes/dashboard'),
                        if (admin) _link(context, 'Reports', SchoolTopTab.reports, '${SchoolTheme.managePrefix}/modules'),
                      ],
                    ),
                  ),
                ),
              if (!compact && !showInlineNav && !embeddedInApp)
                Flexible(
                  child: Text(
                    'Welcome, ${session.fullName?.split(' ').first ?? 'Admin'}',
                    style: const TextStyle(color: Colors.white),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    textAlign: TextAlign.end,
                  ),
                ),
              if (!compact) ...[
                if (showSideRailToggle && onToggleSideRail != null)
                  SidebarToggleButton(
                    expanded: sideRailOpen,
                    light: true,
                    onPressed: onToggleSideRail!,
                  ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () {},
                  icon: Badge(label: const Text('3'), child: const Icon(Icons.notifications_none, color: Colors.white)),
                ),
                if (showInlineNav)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () {},
                    icon: Badge(label: const Text('5'), child: const Icon(Icons.mail_outline, color: Colors.white)),
                  ),
                CircleAvatar(
                  radius: 16,
                  backgroundColor: SchoolTheme.tealLight,
                  child: Text(
                    (session.fullName ?? 'A').substring(0, 1).toUpperCase(),
                    style: const TextStyle(color: SchoolTheme.header, fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _link(BuildContext context, String label, SchoolTopTab tab, String route) {
    final selected = topTab == tab;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: InkWell(
        onTap: () => context.go(route),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: TextStyle(color: Colors.white.withValues(alpha: selected ? 1 : 0.85), fontWeight: selected ? FontWeight.w600 : FontWeight.normal)),
            const SizedBox(height: 6),
            if (selected) Container(height: 2, width: 48, color: Colors.white),
          ],
        ),
      ),
    );
  }
}

class _SchoolSideNav extends ConsumerStatefulWidget {
  const _SchoolSideNav({
    required this.currentPath,
    required this.query,
    required this.admin,
    this.compact = false,
    this.inDrawer = false,
  });

  final String currentPath;
  final Map<String, String> query;
  final bool admin;
  final bool compact;
  final bool inDrawer;

  @override
  ConsumerState<_SchoolSideNav> createState() => _SchoolSideNavState();
}

class _SchoolSideNavState extends ConsumerState<_SchoolSideNav> {
  bool? _classesExpandedManual;

  bool get _onClassesRoute => ClassesMenu.isClassesPath(widget.currentPath);

  bool get _classesExpanded => _classesExpandedManual ?? _onClassesRoute;

  @override
  void didUpdateWidget(_SchoolSideNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_onClassesRoute && !ClassesMenu.isClassesPath(oldWidget.currentPath)) {
      _classesExpandedManual = true;
    }
  }

  void _afterNavigate() {
    if (widget.inDrawer) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    Widget tile(SchoolManageMenuItem item) {
      final selected = _selected(item.route);
      if (widget.compact && !widget.inDrawer) {
        return Tooltip(
          message: item.label,
          preferBelow: false,
          child: SidebarNavTile(
            icon: item.icon,
            label: item.label,
            selected: selected,
            dense: true,
            onTap: () {
              _afterNavigate();
              context.go(item.route);
            },
          ),
        );
      }
      return SidebarNavTile(
        icon: item.icon,
        label: item.label,
        selected: selected,
        dense: true,
        onTap: () {
          _afterNavigate();
          context.go(item.route);
        },
      );
    }

    Widget classesGroup() {
      final parentSelected = _onClassesRoute;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () {
                  setState(() => _classesExpandedManual = true);
                  _afterNavigate();
                  context.go(ClassesMenu.items.first.route);
                },
                hoverColor: SidebarColors.hover,
                borderRadius: BorderRadius.circular(10),
                child: Ink(
                  decoration: BoxDecoration(
                    color: parentSelected ? SidebarColors.active : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
                    child: Row(
                      children: [
                        Icon(Icons.class_outlined, size: 20, color: SidebarColors.text),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Classes',
                            style: TextStyle(color: SidebarColors.text, fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                          tooltip: _classesExpanded ? 'Collapse' : 'Expand',
                          onPressed: () => setState(() => _classesExpandedManual = !_classesExpanded),
                          icon: Icon(
                            _classesExpanded ? Icons.expand_less : Icons.expand_more,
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
          ),
          if (_classesExpanded)
            for (final sub in ClassesMenu.items)
              Padding(
                padding: const EdgeInsets.only(left: 22, right: 6),
                child: SidebarNavTile(
                  icon: sub.icon,
                  label: sub.label,
                  dense: true,
                  nested: true,
                  selected: widget.currentPath == sub.route,
                  onTap: () {
                    setState(() => _classesExpandedManual = true);
                    _afterNavigate();
                    context.go(sub.route);
                  },
                ),
              ),
        ],
      );
    }

    final list = ListView(
      primary: false,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Text(
            'School manage',
            style: TextStyle(fontWeight: FontWeight.w700, color: SidebarColors.text, fontSize: 15),
          ),
        ),
        for (final item in SchoolManageMenu.items)
          if (item.label == 'Classes')
            classesGroup()
          else if (item.label == 'Students')
            SchoolStudentsNavGroup(
              currentPath: widget.currentPath,
              query: widget.query,
              compact: widget.compact,
              onNavigate: _afterNavigate,
            )
          else
            tile(item),
      ],
    );

    return Material(
      color: SidebarColors.background,
      child: widget.inDrawer
          ? list
          : SizedBox(
              width: widget.compact ? 240 : 260,
              child: list,
            ),
    );
  }

  bool _selected(String route) {
    if (route.contains('/classes/')) {
      return false;
    }
    final uri = Uri.parse(route);
    if (uri.queryParameters.isNotEmpty) {
      if (widget.currentPath != uri.path) return false;
      for (final entry in uri.queryParameters.entries) {
        if (widget.query[entry.key] != entry.value) return false;
      }
      return true;
    }
    if (uri.path.contains('/records/')) {
      if (widget.currentPath != uri.path) return false;
      for (final entry in uri.queryParameters.entries) {
        if (widget.query[entry.key] != entry.value) return false;
      }
      return uri.queryParameters.isNotEmpty || widget.currentPath == uri.path;
    }
    return widget.currentPath == uri.path || widget.currentPath.startsWith('${uri.path}/');
  }
}

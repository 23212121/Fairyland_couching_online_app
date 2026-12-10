import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../format.dart';
import '../../session.dart';
import '../../sidebar_expansion.dart';
import '../../theme/app_theme.dart';
import '../../theme/sidebar_colors.dart';
import '../../widgets/fairyland_logo.dart';
import '../../widgets/notification_center.dart';
import '../../widgets/profile_menu_button.dart';
import '../../widgets/sidebar_brand_header.dart';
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
  bool compactMenuOpen = false;

  @override
  Widget build(BuildContext context) {
    final admin = isAdmin(widget.session.role);
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 720;
    final railOpen = compact ? compactMenuOpen : sideRailOpen;
    final expandedWidth = width < 900 ? SidebarLayout.schoolNarrow : SidebarLayout.schoolWide;
    final hideRail = compact && !railOpen;
    final collapsedRail = !compact && !sideRailOpen;
    final shownWidth = hideRail
        ? 0.0
        : collapsedRail
            ? SidebarLayout.collapsedWidth
            : expandedWidth;
    // Coaching FAIRYLAND drawer only on wide screens. Mobile uses a sliding school rail (no modal overlay).
    final drawer = !compact && widget.embeddedInApp
        ? const Drawer(child: SideMenu(schoolSection: SideMenuSchoolSection.hidden))
        : null;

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
              showMenuButton: compact || widget.embeddedInApp,
              menuOpensRail: compact,
              showInlineNav: false,
              showSideRailToggle: !compact,
              sideRailOpen: railOpen,
              onToggleSideRail: () => setState(() {
                if (compact) {
                  compactMenuOpen = !compactMenuOpen;
                } else {
                  sideRailOpen = !sideRailOpen;
                }
              }),
            ),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ClipRect(
                    child: IgnorePointer(
                      ignoring: hideRail,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        width: shownWidth,
                        child: hideRail
                            ? const SizedBox.shrink()
                            : _SchoolSideNav(
                                key: const ValueKey('school-side-nav'),
                                currentPath: widget.currentPath,
                                query: widget.query,
                                admin: admin,
                                compact: compact || width < 900,
                                collapsed: collapsedRail,
                                inDrawer: false,
                                onClose: compact ? () => setState(() => compactMenuOpen = false) : null,
                              ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: _VisiblePane(
                      child: ScrollConfiguration(
                        behavior: const AppScrollBehavior(),
                        child: widget.child,
                      ),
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

/// Sizes the school content pane to the pixels actually visible on screen.
/// Nested navigators often report a taller viewport, so lists think they fit and cannot scroll.
class _VisiblePane extends StatefulWidget {
  const _VisiblePane({required this.child});

  final Widget child;

  @override
  State<_VisiblePane> createState() => _VisiblePaneState();
}

class _VisiblePaneState extends State<_VisiblePane> {
  double? _height;

  void _measure() {
    if (!mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero).dy;
    final next = MediaQuery.sizeOf(context).height - top;
    if (next > 80 && (_height == null || (next - _height!).abs() > 1)) {
      setState(() => _height = next);
    }
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite && constraints.maxWidth > 0
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final fallback = constraints.maxHeight.isFinite && constraints.maxHeight > 0
            ? constraints.maxHeight
            : MediaQuery.sizeOf(context).height;
        final height = _height ?? fallback;
        return ClipRect(
          child: SizedBox(
            width: width,
            height: height,
            child: widget.child,
          ),
        );
      },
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
    this.menuOpensRail = false,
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
  final bool menuOpensRail;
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
                    tooltip: menuOpensRail ? (sideRailOpen ? 'Hide menu' : 'Show menu') : 'Menu',
                    onPressed: () {
                      if (menuOpensRail) {
                        onToggleSideRail?.call();
                        return;
                      }
                      Scaffold.maybeOf(ctx)?.openDrawer();
                    },
                    icon: Icon(menuOpensRail ? Icons.more_horiz : Icons.menu, color: Colors.white),
                  ),
                ),
              if (compact) ...[
                const FairylandLogo(height: 26, onDark: true),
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
                  tooltip: 'Coaching home',
                  onPressed: () => context.go('/home'),
                  icon: const Icon(Icons.cast_for_education_outlined, color: Colors.white),
                ),
              ],
              NotificationBellButton(
                light: true,
                onViewAll: () => context.go('${SchoolTheme.managePrefix}/notifications'),
              ),
              const Padding(
                padding: EdgeInsets.only(left: 4),
                child: ProfileMenuButton(light: true),
              ),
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
    super.key,
    required this.currentPath,
    required this.query,
    required this.admin,
    this.compact = false,
    this.collapsed = false,
    this.inDrawer = false,
    this.onClose,
  });

  final String currentPath;
  final Map<String, String> query;
  final bool admin;
  final bool compact;
  final bool collapsed;
  final bool inDrawer;
  final VoidCallback? onClose;

  @override
  ConsumerState<_SchoolSideNav> createState() => _SchoolSideNavState();
}

class _SchoolSideNavState extends ConsumerState<_SchoolSideNav> {
  final _navScroll = ScrollController();

  @override
  void dispose() {
    _navScroll.dispose();
    super.dispose();
  }

  bool get _onClassesRoute => ClassesMenu.isClassesPath(widget.currentPath);

  void _afterNavigate() {
    widget.onClose?.call();
    if (widget.inDrawer && widget.onClose == null && Scaffold.maybeOf(context)?.isDrawerOpen == true) {
      Scaffold.maybeOf(context)?.closeDrawer();
    }
  }

  void _keepSchoolOpen() {
    ref.read(sidebarExpansionProvider).ensureOpen(SidebarExpansion.schoolManage);
  }

  @override
  Widget build(BuildContext context) {
    final expansion = ref.watch(sidebarExpansionProvider);
    final underSchool = widget.currentPath.startsWith('/school/manage');
    final manageExpanded = expansion.isOpen(SidebarExpansion.schoolManage, underRoute: underSchool);
    final classesExpanded = expansion.isOpen(SidebarExpansion.schoolClasses, underRoute: _onClassesRoute);

    Widget tile(SchoolManageMenuItem item) {
      final selected = _selected(item.route);
      void open() {
        _keepSchoolOpen();
        _afterNavigate();
        context.go(item.route);
      }

      return SidebarNavTile(
        icon: item.icon,
        label: item.label,
        selected: selected,
        dense: true,
        iconOnly: widget.collapsed,
        onTap: open,
      );
    }

    Widget classesGroup() {
      if (widget.collapsed) {
        return SidebarNavTile(
          icon: Icons.class_outlined,
          label: 'Classes',
          iconOnly: true,
          selected: _onClassesRoute,
          dense: true,
          onTap: () {
            ref.read(sidebarExpansionProvider).ensureOpen(SidebarExpansion.schoolClasses);
            _keepSchoolOpen();
            _afterNavigate();
            context.go(ClassesMenu.items.first.route);
          },
        );
      }
      final parentSelected = _onClassesRoute && !classesExpanded;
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
                  ref.read(sidebarExpansionProvider).ensureOpen(SidebarExpansion.schoolClasses);
                  _keepSchoolOpen();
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
                          tooltip: classesExpanded ? 'Collapse' : 'Expand',
                          onPressed: () => expansion.toggle(
                            SidebarExpansion.schoolClasses,
                            currentlyOpen: classesExpanded,
                          ),
                          icon: Icon(
                            classesExpanded ? Icons.expand_less : Icons.expand_more,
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
          if (classesExpanded)
            for (final sub in ClassesMenu.visibleItems(admin: widget.admin))
              Padding(
                padding: const EdgeInsets.only(left: 22, right: 6),
                child: SidebarNavTile(
                  icon: sub.icon,
                  label: sub.label,
                  dense: true,
                  nested: true,
                  selected: widget.currentPath == sub.route,
                  onTap: () {
                    ref.read(sidebarExpansionProvider).ensureOpen(SidebarExpansion.schoolClasses);
                    _keepSchoolOpen();
                    _afterNavigate();
                    context.go(sub.route);
                  },
                ),
              ),
        ],
      );
    }

    final list = Scrollbar(
      controller: _navScroll,
      thumbVisibility: true,
      child: ListView(
        controller: _navScroll,
        primary: false,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        children: [
        if (!widget.collapsed)
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => expansion.toggle(SidebarExpansion.schoolManage, currentlyOpen: manageExpanded),
              hoverColor: SidebarColors.hover,
              borderRadius: BorderRadius.circular(10),
              child: Ink(
                decoration: BoxDecoration(
                  color: underSchool && !manageExpanded ? SidebarColors.active : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
                  child: Row(
                    children: [
                      Icon(Icons.school_outlined, size: 20, color: SidebarColors.text),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'School manage',
                          style: TextStyle(fontWeight: FontWeight.w700, color: SidebarColors.text, fontSize: 15),
                        ),
                      ),
                      Icon(
                        manageExpanded ? Icons.expand_less : Icons.expand_more,
                        color: SidebarColors.textMuted,
                        size: 22,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (widget.collapsed)
          for (final item in SchoolManageMenu.visibleItems(admin: widget.admin))
            if (item.label == 'Classes')
              classesGroup()
            else if (item.label == 'Students')
              SidebarNavTile(
                icon: Icons.groups_outlined,
                label: 'Students',
                iconOnly: true,
                dense: true,
                selected: widget.currentPath.contains('/students'),
                onTap: () {
                  ref.read(sidebarExpansionProvider).ensureOpen(SidebarExpansion.schoolStudents);
                  _keepSchoolOpen();
                  _afterNavigate();
                  context.go('${SchoolTheme.managePrefix}/students');
                },
              )
            else
              tile(item)
        else if (manageExpanded)
          for (final item in SchoolManageMenu.visibleItems(admin: widget.admin))
            if (item.label == 'Classes')
              classesGroup()
            else if (item.label == 'Students')
              SchoolStudentsNavGroup(
                currentPath: widget.currentPath,
                query: widget.query,
                compact: widget.compact,
                onNavigate: () {
                  _keepSchoolOpen();
                  _afterNavigate();
                },
              )
            else
              tile(item),
        ],
      ),
    );

    final rail = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SidebarBrandHeader(
          collapsed: widget.collapsed,
          onTap: () {
            _keepSchoolOpen();
            context.go(SchoolManageMenu.defaultRoute);
          },
        ),
        Expanded(child: list),
      ],
    );

    return Material(
      color: SidebarColors.background,
      child: widget.inDrawer
          ? rail
          : SizedBox(
              width: widget.collapsed
                  ? SidebarLayout.collapsedWidth
                  : (widget.compact ? SidebarLayout.schoolNarrow : SidebarLayout.schoolWide),
              child: rail,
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

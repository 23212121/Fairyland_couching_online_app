import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../pages/side_menu.dart';
import '../router_utils.dart';
import '../theme/app_theme.dart';
import '../theme/coach_layout.dart';
import 'coaching_app_header.dart';
import 'fairyland_app_bar.dart';
import 'global_upload_progress_bar.dart';
import 'sidebar_brand_header.dart';
import '../route_history.dart';

/// Opens the FAIRYLAND [SideMenu] from nested scaffolds (shell drawer or local drawer).
void openCoachingSideMenu(BuildContext context) {
  final shell = _CoachingMenuShellState.activeScaffold;
  if (shell != null && shell.hasDrawer) {
    shell.openDrawer();
    return;
  }
  final nested = Scaffold.maybeOf(context);
  if (nested != null && nested.hasDrawer) {
    nested.openDrawer();
  }
}

/// Wraps coaching routes so [SideMenu] is available on every page (rights-filtered inside [SideMenu]).
class CoachingMenuShell extends StatefulWidget {
  const CoachingMenuShell({super.key, required this.child});

  final Widget child;

  @override
  State<CoachingMenuShell> createState() => _CoachingMenuShellState();
}

class _CoachingMenuShellState extends State<CoachingMenuShell> {
  static _CoachingMenuShellState? _active;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>(debugLabel: 'coaching-menu-scaffold');
  bool sideMenuOpen = true;

  static ScaffoldState? get activeScaffold => _active?._scaffoldKey.currentState;

  @override
  void initState() {
    super.initState();
    _active = this;
  }

  @override
  void dispose() {
    if (_active == this) _active = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final path = currentRoutePath(context);
    final shellRoute = ModalRoute.of(context);
    if (GoRouter.maybeOf(context) != null && (shellRoute == null || shellRoute.isCurrent)) {
      CoachingRouteHistory.record(GoRouterState.of(context).uri.toString());
    }
    if (!coachingMenuDrawerEnabled(path)) {
      return widget.child;
    }
    final wide = CoachLayout.pinSidebar(context);
    final body = CoachingHeaderScope(
      showBack: coachingShowsBack(path),
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CoachingAppHeader(
          onOpenMenu: wide ? null : () => _scaffoldKey.currentState?.openDrawer(),
        ),
        const GlobalUploadProgressBar(),
        Expanded(
          child: ScrollConfiguration(
            behavior: const AppScrollBehavior(),
            child: widget.child,
          ),
        ),
      ],
    ),
    );
    return Scaffold(
      key: _scaffoldKey,
      drawer: wide
          ? null
          : Drawer(
              width: CoachLayout.drawerWidth(context),
              child: const SideMenu(),
            ),
      body: wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: sideMenuOpen ? SidebarLayout.expandedWidth : SidebarLayout.collapsedWidth,
                  child: SideMenu(
                    pinnedRail: true,
                    collapsed: !sideMenuOpen,
                    onToggleCollapsed: () => setState(() => sideMenuOpen = !sideMenuOpen),
                  ),
                ),
                Expanded(child: body),
              ],
            )
          : body,
    );
  }
}

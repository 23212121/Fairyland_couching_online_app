import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../pages/side_menu.dart';
import '../router_utils.dart';
import '../session.dart';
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
class CoachingMenuShell extends ConsumerStatefulWidget {
  const CoachingMenuShell({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<CoachingMenuShell> createState() => _CoachingMenuShellState();
}

class _CoachingMenuShellState extends ConsumerState<CoachingMenuShell> {
  static _CoachingMenuShellState? _active;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>(debugLabel: 'coaching-menu-scaffold');
  bool sideMenuOpen = true;
  String? _actionsPath;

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
    if (_actionsPath != path) {
      _actionsPath = path;
      coachingHeaderActions.setActivePath(path);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (coachingHeaderActions.activePath == path) coachingHeaderActions.clear();
      });
    }
    final shellRoute = ModalRoute.of(context);
    if (GoRouter.maybeOf(context) != null && (shellRoute == null || shellRoute.isCurrent)) {
      CoachingRouteHistory.record(GoRouterState.of(context).uri.toString());
    }
    if (!coachingMenuDrawerEnabled(path)) {
      return widget.child;
    }
    final wide = CoachLayout.pinSidebar(context);
    final student = ref.watch(sessionProvider).role == 'STUDENT';
    final showBack = coachingShowsBack(path) && !coachingMenuRoot(path);
    final body = CoachingHeaderScope(
      showBack: showBack,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Builder(
            builder: (context) => CoachingAppHeader(
              title: coachingMenuTitle(path),
              light: student,
              onOpenMenu: wide ? null : () => _scaffoldKey.currentState?.openDrawer(),
            ),
          ),
          const GlobalUploadProgressBar(),
          Expanded(
            child: _menuBody(
              wide: wide,
              sideMenuOpen: sideMenuOpen,
              child: widget.child,
              onToggleSideMenu: () => setState(() => sideMenuOpen = !sideMenuOpen),
            ),
          ),
        ],
      ),
    );
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: student ? null : AppColors.scaffold,
      drawer: wide
          ? null
          : Drawer(
              width: CoachLayout.drawerWidth(context),
              child: const SideMenu(),
            ),
      body: body,
    );
  }
}

Widget _menuBody({
  required bool wide,
  required bool sideMenuOpen,
  required Widget child,
  required VoidCallback onToggleSideMenu,
}) {
  final content = ScrollConfiguration(
    behavior: const AppScrollBehavior(),
    child: child,
  );
  if (!wide) return content;
  return Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ClipRect(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          width: sideMenuOpen ? SidebarLayout.expandedWidth : SidebarLayout.collapsedWidth,
          child: SideMenu(
            pinnedRail: true,
            collapsed: !sideMenuOpen,
            onToggleCollapsed: onToggleSideMenu,
          ),
        ),
      ),
      Expanded(child: SizedBox.expand(child: content)),
    ],
  );
}

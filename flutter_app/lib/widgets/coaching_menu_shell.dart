import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../pages/side_menu.dart';
import '../router_utils.dart';

/// Opens the FAIRYLAND [SideMenu] from nested scaffolds (shell drawer or local drawer).
void openCoachingSideMenu(BuildContext context) {
  final shell = _CoachingMenuShellState.scaffoldKey.currentState;
  if (shell != null && shell.hasDrawer) {
    shell.openDrawer();
    return;
  }
  final nested = Scaffold.maybeOf(context);
  if (nested != null && nested.hasDrawer) {
    nested.openDrawer();
  }
}

bool coachingMenuDrawerEnabled(String path) {
  if (path == '/home' || path == '/login' || path.startsWith('/splash')) return false;
  if (path.startsWith('/school/manage')) return false;
  return true;
}

/// Wraps coaching routes so [SideMenu] is available on every page (rights-filtered inside [SideMenu]).
class CoachingMenuShell extends StatefulWidget {
  const CoachingMenuShell({super.key, required this.child});

  final Widget child;

  @override
  State<CoachingMenuShell> createState() => _CoachingMenuShellState();
}

class _CoachingMenuShellState extends State<CoachingMenuShell> {
  static final GlobalKey<ScaffoldState> scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  Widget build(BuildContext context) {
    final path = currentRoutePath(context);
    if (!coachingMenuDrawerEnabled(path)) {
      return widget.child;
    }
    return Scaffold(
      key: scaffoldKey,
      drawer: const SideMenu(),
      body: widget.child,
    );
  }
}

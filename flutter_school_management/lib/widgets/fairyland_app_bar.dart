import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../router_utils.dart';
import '../theme/coach_layout.dart';
import 'coaching_menu_shell_stub.dart';
import 'fairyland_logo.dart';
import 'notification_center.dart';

/// Back: pop when possible, otherwise return to FAIRYLAND home.
void fairylandBack(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go('/school/manage/dashboard');
  }
}

AppBar fairylandAppBar(
  BuildContext context, {
  required String title,
  List<Widget>? actions,
  PreferredSizeWidget? bottom,
  bool showBack = true,
  bool? showMenu,
}) {
  final path = currentRoutePath(context);
  final menu = showMenu ?? coachingMenuDrawerEnabled(path);
  final wide = CoachLayout.pinSidebar(context);
  final hamburger = menu && !wide;
  return AppBar(
    toolbarHeight: CoachLayout.toolbarHeight(context),
    automaticallyImplyLeading: false,
    leading: hamburger
        ? IconButton(
            icon: const Icon(Icons.menu),
            tooltip: 'Menu',
            onPressed: () => openCoachingSideMenu(context),
          )
        : showBack
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Back',
                onPressed: () => fairylandBack(context),
              )
            : null,
    title: FairylandBrandTitle(title, showLogo: !wide),
    actions: [
      if (hamburger && showBack)
        IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          onPressed: () => fairylandBack(context),
        ),
      NotificationBellButton(
        onViewAll: () => context.go('/home?tab=inbox'),
      ),
      ...?actions,
    ],
    bottom: bottom,
  );
}

/// Standard page shell with back arrow (use outside [HomeShell] / school shell).
class FairylandPageScaffold extends StatelessWidget {
  const FairylandPageScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions,
    this.bottom,
    this.showBack = true,
    this.floatingActionButton,
  });

  final String title;
  final Widget body;
  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;
  final bool showBack;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: fairylandAppBar(context, title: title, actions: actions, bottom: bottom, showBack: showBack),
      body: body,
      floatingActionButton: floatingActionButton,
    );
  }
}

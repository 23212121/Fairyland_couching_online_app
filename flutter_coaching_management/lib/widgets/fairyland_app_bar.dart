import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../route_history.dart';
import '../router_utils.dart';
import '../theme/coach_layout.dart';

/// Marks pages that already show Back in [CoachingAppHeader].
class CoachingHeaderScope extends InheritedWidget {
  const CoachingHeaderScope({super.key, required this.showBack, required super.child});

  final bool showBack;

  static CoachingHeaderScope? maybeOf(BuildContext context) {
    return context.getInheritedWidgetOfExactType<CoachingHeaderScope>();
  }

  @override
  bool updateShouldNotify(CoachingHeaderScope oldWidget) => showBack != oldWidget.showBack;
}

/// Page AppBar back button. Hidden when the coaching header already shows Back.
Widget? coachingAppBarLeading(BuildContext context) {
  final path = currentRoutePath(context);
  if (CoachingHeaderScope.maybeOf(context) != null || (coachingMenuDrawerEnabled(path) && coachingShowsBack(path))) {
    return null;
  }
  final canLeave = coachingShowsBack(path) || (ModalRoute.of(context)?.canPop ?? false);
  if (!canLeave) return null;
  return IconButton(
    icon: const Icon(Icons.arrow_back),
    tooltip: 'Back',
    onPressed: () => fairylandBack(context),
  );
}

/// Back: reopen the previous page, otherwise pop, otherwise home.
/// Side-menu and hub links use `go`, which replaces the stack, so history is
/// the reliable previous page. `pop` is only used when history has no entry.
void fairylandBack(BuildContext context) {
  final previous = CoachingRouteHistory.previous();
  if (previous != null && previous.isNotEmpty) {
    context.go(previous);
    return;
  }
  if (context.canPop()) {
    context.pop();
    return;
  }
  context.go('/home');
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
  final headerHasBack = CoachingHeaderScope.maybeOf(context) != null ||
      (coachingMenuDrawerEnabled(path) && coachingShowsBack(path));
  final canLeave = coachingShowsBack(path) || (ModalRoute.of(context)?.canPop ?? false);
  final leadingBack = showBack && canLeave && !headerHasBack;
  return AppBar(
    toolbarHeight: CoachLayout.toolbarHeight(context),
    automaticallyImplyLeading: false,
    leading: leadingBack
        ? IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Back',
            onPressed: () => fairylandBack(context),
          )
        : null,
    title: Text(title),
    actions: [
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

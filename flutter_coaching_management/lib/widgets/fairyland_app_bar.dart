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

/// True when the page sits under the shared coaching header.
bool coachingHeaderVisible(BuildContext context) {
  return CoachingHeaderScope.maybeOf(context) != null;
}

/// Page actions lifted into [CoachingAppHeader] so menu pages keep one header.
class CoachingHeaderActionStore extends ChangeNotifier {
  List<Widget> actions = const [];
  String? activePath;

  void setActivePath(String path) {
    activePath = path;
  }

  void setActions(String path, List<Widget> next) {
    if (path != activePath) return;
    actions = List<Widget>.unmodifiable(next);
    notifyListeners();
  }

  void clear() {
    if (actions.isEmpty) return;
    actions = const [];
    notifyListeners();
  }
}

final coachingHeaderActions = CoachingHeaderActionStore();

void _publishHeaderActions(BuildContext context, List<Widget>? actions) {
  final path = currentRoutePath(context);
  final next = actions ?? const <Widget>[];
  WidgetsBinding.instance.addPostFrameCallback((_) {
    coachingHeaderActions.setActions(path, next);
  });
}

/// Page AppBar back button. Hidden when the coaching header already shows Back.
Widget? coachingAppBarLeading(BuildContext context) {
  final path = currentRoutePath(context);
  if (coachingHeaderVisible(context) || (coachingMenuDrawerEnabled(path) && coachingShowsBack(path))) {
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

PreferredSizeWidget? fairylandAppBar(
  BuildContext context, {
  required String title,
  List<Widget>? actions,
  PreferredSizeWidget? bottom,
  bool showBack = true,
  bool? showMenu,
}) {
  final path = currentRoutePath(context);
  final headerVisible = coachingHeaderVisible(context);
  final headerHasBack = headerVisible ||
      (coachingMenuDrawerEnabled(path) && coachingShowsBack(path));
  final canLeave = coachingShowsBack(path) || (ModalRoute.of(context)?.canPop ?? false);
  final leadingBack = showBack && canLeave && !headerHasBack;
  final bar = AppBar(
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
  if (coachingHeaderVisible(context) && (actions == null || actions.isEmpty) && bottom == null) {
    _publishHeaderActions(context, const []);
  }
  return coachingAlignedAppBar(context, bar);
}

/// Drops a second title bar when the dashboard header is already on screen.
/// Page actions move into that header. Tabs stay under it.
PreferredSizeWidget? coachingAlignedAppBar(BuildContext context, PreferredSizeWidget appBar) {
  if (!coachingHeaderVisible(context)) return appBar;
  if (appBar is! AppBar) return appBar;
  _publishHeaderActions(context, appBar.actions);
  final bottom = appBar.bottom;
  if (bottom == null) return null;
  return AppBar(
    toolbarHeight: 0,
    automaticallyImplyLeading: false,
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

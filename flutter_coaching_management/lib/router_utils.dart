import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Safe route path when [GoRouter] is not in the widget tree yet.
String currentRoutePath(BuildContext context, {String fallback = '/'}) {
  if (GoRouter.maybeOf(context) == null) return fallback;
  return GoRouterState.of(context).uri.path;
}

/// True when this page is already inside [SchoolManagementShell] (do not nest another Scaffold).
bool inSchoolManageShell(BuildContext context) {
  return currentRoutePath(context).startsWith('/school/manage');
}

bool coachingMenuDrawerEnabled(String path) {
  if (path == '/home' || path == '/portal' || path.startsWith('/login') || path.startsWith('/splash')) return false;
  if (path.startsWith('/school/manage') || path.startsWith('/live/')) return false;
  return true;
}

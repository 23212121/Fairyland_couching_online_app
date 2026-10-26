import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Safe route path when [GoRouter] is not in the widget tree yet.
String currentRoutePath(BuildContext context, {String fallback = '/'}) {
  if (GoRouter.maybeOf(context) == null) return fallback;
  return GoRouterState.of(context).uri.path;
}

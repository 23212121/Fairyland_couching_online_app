import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/coach_layout.dart';

/// Back: pop when possible, otherwise return to FAIRYLAND home.
void fairylandBack(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go('/home');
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
  return AppBar(
    toolbarHeight: CoachLayout.toolbarHeight(context),
    automaticallyImplyLeading: false,
    leading: showBack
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

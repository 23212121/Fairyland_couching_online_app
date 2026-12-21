import 'package:flutter/material.dart';

import '../theme/coach_layout.dart';

/// Scrollable, keyboard-safe body for portal landing and sign-in screens.
class PortalScrollBody extends StatelessWidget {
  const PortalScrollBody({
    super.key,
    required this.child,
    this.alignTopOnWide = false,
  });

  final Widget child;
  final bool alignTopOnWide;

  @override
  Widget build(BuildContext context) {
    final phone = CoachLayout.isPhone(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final minHeight = constraints.maxHeight;
        return SingleChildScrollView(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom + 16),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight > 0 ? minHeight : 0),
            child: Align(
              alignment: (phone || alignTopOnWide) ? Alignment.topCenter : Alignment.center,
              child: child,
            ),
          ),
        );
      },
    );
  }
}
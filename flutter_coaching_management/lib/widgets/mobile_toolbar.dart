import 'package:flutter/material.dart';

import '../theme/coach_layout.dart';

/// Primary action that becomes an icon on narrow screens (avoids AppBar overflow).
class AdaptiveToolbarAction extends StatelessWidget {
  const AdaptiveToolbarAction({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (CoachLayout.isPhone(context)) {
      return IconButton(tooltip: label, icon: Icon(icon), onPressed: onPressed);
    }
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilledButton.tonalIcon(
        onPressed: onPressed,
        icon: Icon(icon, size: 20),
        label: Text(label),
      ),
    );
  }
}
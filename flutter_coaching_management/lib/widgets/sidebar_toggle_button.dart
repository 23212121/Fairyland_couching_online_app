import 'package:flutter/material.dart';

/// Top-bar control: collapse / expand the left navigation rail.
class SidebarToggleButton extends StatelessWidget {
  const SidebarToggleButton({
    super.key,
    required this.expanded,
    required this.onPressed,
    this.light = false,
  });

  final bool expanded;
  final VoidCallback onPressed;
  final bool light;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: expanded ? 'Hide menu' : 'Show menu',
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
      icon: Icon(
        expanded ? Icons.keyboard_double_arrow_left : Icons.keyboard_double_arrow_right,
        color: light ? Colors.white : null,
        size: 22,
      ),
    );
  }
}

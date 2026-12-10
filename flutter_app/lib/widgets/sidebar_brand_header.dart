import 'package:flutter/material.dart';

import '../theme/sidebar_colors.dart';
import 'fairyland_logo.dart';

/// Shared sidebar widths so every portal collapses the same way.
abstract final class SidebarLayout {
  static const expandedWidth = 280.0;
  static const collapsedWidth = 72.0;
  static const schoolWide = 260.0;
  static const schoolNarrow = 240.0;
}

/// Pinned brand block at the top of every left sidebar.
///
/// Stays out of the nav [ListView] so the logo never scrolls away or overlaps
/// menu items. [collapsed] shows a square mark for the icon rail.
class SidebarBrandHeader extends StatelessWidget {
  const SidebarBrandHeader({
    super.key,
    this.collapsed = false,
    this.onTap,
  });

  final bool collapsed;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final logo = collapsed
        ? const FairylandLogo.mark(height: 36)
        : const FairylandLogo(height: 40, onDark: true);

    final inner = Padding(
      padding: collapsed
          ? const EdgeInsets.fromLTRB(12, 14, 12, 14)
          : const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Align(
        alignment: collapsed ? Alignment.center : Alignment.centerLeft,
        child: logo,
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: Colors.transparent,
          child: onTap == null
              ? inner
              : InkWell(
                  onTap: onTap,
                  hoverColor: SidebarColors.hover,
                  child: inner,
                ),
        ),
        const Divider(height: 1, color: SidebarColors.divider),
      ],
    );
  }
}

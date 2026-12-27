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
    this.trailing,
  });

  final bool collapsed;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final logo = collapsed
        ? const FairylandLogo.mark(height: 36)
        : const FairylandLogo(height: 40, onDark: true);

    final logoButton = onTap == null
        ? logo
        : InkWell(
            onTap: onTap,
            hoverColor: SidebarColors.hover,
            child: logo,
          );

    final inner = Padding(
      padding: collapsed
          ? const EdgeInsets.fromLTRB(8, 8, 8, 12)
          : const EdgeInsets.fromLTRB(12, 8, 4, 12),
      child: collapsed
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (trailing != null) trailing!,
                logoButton,
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: logoButton,
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: Colors.transparent,
          child: inner,
        ),
        const Divider(height: 1, color: SidebarColors.divider),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../theme/sidebar_colors.dart';

class SidebarNavTile extends StatelessWidget {
  const SidebarNavTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.dense = false,
    this.nested = false,
    this.iconOnly = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;
  final bool dense;
  /// Indented child item under a parent menu (arrow + smaller icon).
  final bool nested;
  /// Force icon+tooltip (collapsed sidebar rail).
  final bool iconOnly;

  @override
  Widget build(BuildContext context) {
    final iconColor = selected ? SidebarColors.text : SidebarColors.iconUnselected;
    return Padding(
      padding: EdgeInsets.fromLTRB(nested && !iconOnly ? 2 : 8, dense ? 1 : 2, 8, dense ? 1 : 2),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: Tooltip(
          message: iconOnly ? label : '',
          waitDuration: const Duration(milliseconds: 400),
          child: InkWell(
            onTap: onTap,
            hoverColor: SidebarColors.hover,
            borderRadius: BorderRadius.circular(10),
            child: Ink(
              decoration: BoxDecoration(
                color: selected ? SidebarColors.active : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: iconOnly ? 0 : (dense ? 8 : 12),
                  vertical: dense ? 8 : 10,
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth < 24) {
                      return const SizedBox.shrink();
                    }
                    final hideLabel = iconOnly || constraints.maxWidth < 56;
                    final itemIconSize = nested ? 16.0 : (dense ? 20.0 : 22.0);
                    if (hideLabel) {
                      return Center(child: Icon(icon, size: itemIconSize, color: iconColor));
                    }
                    return Row(
                      children: [
                        if (nested) ...[
                          Icon(Icons.arrow_right, size: 14, color: SidebarColors.textMuted),
                          const SizedBox(width: 4),
                        ],
                        Icon(icon, size: itemIconSize, color: iconColor),
                        SizedBox(width: nested ? 8 : 12),
                        Expanded(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: nested && !selected ? SidebarColors.textMuted : SidebarColors.text,
                              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                              fontSize: nested ? 12 : (dense ? 13 : 14),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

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
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;
  final bool dense;
  /// Indented child item under a parent menu (arrow + smaller icon).
  final bool nested;

  @override
  Widget build(BuildContext context) {
    final iconColor = selected ? SidebarColors.text : SidebarColors.iconUnselected;
    return Padding(
      padding: EdgeInsets.fromLTRB(nested ? 2 : 8, dense ? 1 : 2, 8, dense ? 1 : 2),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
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
              padding: EdgeInsets.symmetric(horizontal: dense ? 8 : 12, vertical: dense ? 8 : 10),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth < 32) {
                    return const SizedBox.shrink();
                  }
                  final iconOnly = constraints.maxWidth < 56;
                  final itemIconSize = nested ? 16.0 : (dense ? 20.0 : 22.0);
                  return Row(
                    children: [
                      if (nested && !iconOnly) ...[
                        Icon(Icons.arrow_right, size: 14, color: SidebarColors.textMuted),
                        const SizedBox(width: 4),
                      ],
                      Icon(icon, size: itemIconSize, color: iconColor),
                      if (!iconOnly) ...[
                        SizedBox(width: nested ? 8 : 12),
                        Expanded(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: nested ? SidebarColors.textMuted : SidebarColors.text,
                              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                              fontSize: nested ? 12 : (dense ? 13 : 14),
                            ),
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../theme/sidebar_colors.dart';

abstract final class SchoolTheme {
  static const header = Color(0xFF0B4F4A);
  static const teal = Color(0xFF2D8B8B);
  static const tealLight = Color(0xFF7CCFC8);
  static const navy = Color(0xFF1A2B48);
  static const orange = Color(0xFFE77D66);
  static const pageBg = Color(0xFFF3F6F8);
  static const sideBg = SidebarColors.background;
  static const paidGreen = Color(0xFF5CB88A);
  static const cardShadow = BoxShadow(color: Color(0x1A1A2B48), blurRadius: 12, offset: Offset(0, 4));
  static const presentGreen = Color(0xFF22C55E);
  static const absentRed = Color(0xFFEF4444);
  static const leaveOrange = Color(0xFFF97316);
  static const pendingGray = Color(0xFFCBD5E1);
  static const emerald = Color(0xFF10B981);
  static const coral = Color(0xFFF87171);
  static const amber = Color(0xFFF59E0B);
  static const slate = Color(0xFF94A3B8);
  static const primaryBlue = Color(0xFF3B82F6);

  static const managePrefix = '/school/manage';
}

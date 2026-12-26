import 'package:flutter/material.dart';

import 'sidebar_colors.dart';

export 'coach_layout.dart';

/// Colors aligned with the Online Coaching student mockup.
abstract final class StudentCoachColors {
  static const header = Color(0xFF4F46E5);
  static const headerDark = Color(0xFF4338CA);
  static const pageBg = Color(0xFFF1F5F9);
  static const navBarBg = Colors.white;
  static const drawerBg = SidebarColors.background;
  static const menuSelected = SidebarColors.active;
  static const menuText = SidebarColors.text;
  static const menuIconUnselected = SidebarColors.iconUnselected;
  static const menuHover = SidebarColors.hover;
  static const cardShadow = BoxShadow(color: Color(0x1A14213D), blurRadius: 12, offset: Offset(0, 4));
  static const join = Color(0xFF7C3AED);
  static const link = Color(0xFF2563EB);
  static const statLive = Color(0xFF22C55E);
  static const statAssign = Color(0xFF3B82F6);
  static const statTests = Color(0xFF8B5CF6);
  static const courseBlue = Color(0xFF5B7CFA);
  static const courseTeal = Color(0xFF14B8A6);
  static const courseOrange = Color(0xFFF97316);
}

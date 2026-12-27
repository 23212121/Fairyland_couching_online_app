import 'package:flutter/material.dart';

/// Phone / iPad / tablet-first breakpoints for coaching student and teacher UI.
abstract final class CoachLayout {
  static const phoneMax = 600.0;
  static const tabletMax = 1024.0;
  static const pinSidebarMin = 1400.0;

  static Size sizeOf(BuildContext context) => MediaQuery.sizeOf(context);

  static double widthOf(BuildContext context) => sizeOf(context).width;

  static bool isPhone(BuildContext context) => widthOf(context) < phoneMax;

  static bool isTablet(BuildContext context) {
    final width = widthOf(context);
    return width >= phoneMax && width < pinSidebarMin;
  }

  /// Phones, iPads, and tablets — hamburger + bottom tabs, no pinned sidebar.
  static bool compact(BuildContext context) => widthOf(context) < pinSidebarMin;

  static bool pinSidebar(BuildContext context) => widthOf(context) >= pinSidebarMin;

  static double drawerWidth(BuildContext context) {
    return (widthOf(context) * 0.86).clamp(240.0, 304.0);
  }

  static EdgeInsets pagePadding(BuildContext context, {double bottom = 28}) {
    if (isPhone(context)) return EdgeInsets.fromLTRB(12, 8, 12, bottom);
    if (compact(context)) return EdgeInsets.fromLTRB(20, 12, 20, bottom);
    return EdgeInsets.fromLTRB(24, 16, 24, bottom);
  }

  static int statColumns(BuildContext context) => widthOf(context) >= 700 ? 4 : 2;

  static double statAspect(BuildContext context) {
    final width = widthOf(context);
    if (width < 380) return 1.15;
    if (width < phoneMax) return 1.35;
    if (width < 900) return 1.45;
    return 1.55;
  }

  static int courseColumns(BuildContext context) {
    final width = widthOf(context);
    if (width < phoneMax) return 1;
    if (width < 800) return 2;
    if (width < 1024) return 3;
    if (width < 1600) return 5;
    return 6;
  }

  static bool splitPay(BuildContext context) => widthOf(context) >= 700;

  static double toolbarHeight(BuildContext context) => isPhone(context) ? 52 : kToolbarHeight;

  static double navHeight(BuildContext context) => isPhone(context) ? 64 : 72;

  /// Dialogs and sheets on phones use nearly full width.
  static double dialogMaxWidth(BuildContext context) {
    final w = widthOf(context) - 32;
    return w.clamp(280, 480);
  }

  static double portalTitleSize(BuildContext context) => isPhone(context) ? 22 : 28;

  static double portalLogoHeight(BuildContext context) => isPhone(context) ? 64 : 80;

  static EdgeInsets portalScreenPadding(BuildContext context) {
    return EdgeInsets.symmetric(horizontal: isPhone(context) ? 16 : 24, vertical: isPhone(context) ? 12 : 20);
  }

  /// Course cover strip in cards (always under 200px).
  static const double courseBannerHeight = 160;

  /// Scroll cap for long course descriptions and chapter video lists.
  static const double courseContentMaxHeight = 200;
}

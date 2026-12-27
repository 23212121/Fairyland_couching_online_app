import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'sidebar_colors.dart';

/// Desktop browser keeps a right-side up/down scrollbar. Phones swipe the page.
bool appUseDesktopScrollbar(BuildContext context) {
  final size = MediaQuery.maybeSizeOf(context);
  if (size == null) return true;
  return size.width >= 720;
}

/// Always show a vertical scrollbar when content is taller than the tab.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };

  @override
  Widget buildScrollbar(BuildContext context, Widget child, ScrollableDetails details) {
    final controller = details.controller;
    if (controller == null) return child;
    final axis = axisDirectionToAxis(details.direction);
    final desktop = appUseDesktopScrollbar(context);
    if (!desktop) return child;
    return Scrollbar(
      controller: controller,
      thumbVisibility: true,
      trackVisibility: true,
      interactive: true,
      thickness: 10,
      radius: const Radius.circular(8),
      scrollbarOrientation: axis == Axis.horizontal ? ScrollbarOrientation.bottom : ScrollbarOrientation.right,
      notificationPredicate: (notification) => notification.depth == 0,
      child: child,
    );
  }
}

/// Full-page slide/scroll. Header stays outside this view.
class AppPageScroll extends StatelessWidget {
  const AppPageScroll({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: padding,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight.isFinite ? constraints.maxHeight : 0),
            child: child,
          ),
        );
      },
    );
  }
}

/// Horizontal scrollbar for wide tables. Shows only when columns overflow the screen.
class AppTableScroll extends StatefulWidget {
  const AppTableScroll({super.key, required this.child, this.minWidth});

  final Widget child;
  final double? minWidth;

  @override
  State<AppTableScroll> createState() => _AppTableScrollState();
}

class _AppTableScrollState extends State<AppTableScroll> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = constraints.maxWidth.isFinite ? constraints.maxWidth : 0.0;
        final minW = widget.minWidth ?? viewport;
        final width = minW > viewport ? minW : (viewport > 0 ? viewport : minW);
        Widget table = widget.child;
        if (width > 0) {
          table = ConstrainedBox(
            constraints: BoxConstraints.tightFor(width: width),
            child: widget.child,
          );
        }
        return Listener(
          onPointerSignal: (event) {
            if (event is! PointerScrollEvent || event.scrollDelta.dy == 0) return;
            final state = Scrollable.maybeOf(context, axis: Axis.vertical);
            if (state == null || !state.position.hasPixels) return;
            final pos = state.position;
            final next = (pos.pixels + event.scrollDelta.dy).clamp(pos.minScrollExtent, pos.maxScrollExtent);
            if (next != pos.pixels) pos.jumpTo(next);
          },
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
            child: Scrollbar(
              controller: _controller,
              thumbVisibility: appUseDesktopScrollbar(context),
              trackVisibility: appUseDesktopScrollbar(context),
              interactive: true,
              thickness: appUseDesktopScrollbar(context) ? 8 : 4,
              radius: const Radius.circular(8),
              scrollbarOrientation: ScrollbarOrientation.bottom,
              notificationPredicate: (n) => n.depth == 0 && n.metrics.axis == Axis.horizontal,
              child: SingleChildScrollView(
                controller: _controller,
                scrollDirection: Axis.horizontal,
                child: table,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Central colors for forms and UI — avoid hardcoding in screens.
abstract final class AppColors {
  static const primary = Color(0xFF0E6B56);
  static const primaryDark = Color(0xFF083E33);
  static const secondary = Color(0xFFB8893A);
  static const ink = Color(0xFF1B2430);
  static const scaffold = Colors.white;
  static const fieldFill = Colors.white;
  static const border = Color(0xFFE5E7EB);
  static const borderFocused = primary;
  static const hint = Color(0xFF9CA3AF);
  static const label = Color(0xFF374151);
  static const helper = Color(0xFF6B7280);
  static const error = Color(0xFFB42318);
  static const disabledFill = Color(0xFFF3F4F6);
  static const cardBorder = Color(0xFFE4DDD0);
}

abstract final class AppFieldMetrics {
  static const radius = 13.0;
  static const gap = 18.0;
  static const contentPadding = EdgeInsets.symmetric(horizontal: 16, vertical: 16);
  static const contentPaddingCompact = EdgeInsets.symmetric(horizontal: 12, vertical: 12);
  static const focusShadowBlur = 10.0;
}

ThemeData buildAppTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primary, brightness: Brightness.light),
  );

  OutlineInputBorder outline(Color color, [double width = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppFieldMetrics.radius),
        borderSide: BorderSide(color: color, width: width),
      );

  // Inter on text only — do NOT set ThemeData.fontFamily or Material Icons won't render.
  final inter = GoogleFonts.inter().fontFamily;
  final text = base.textTheme.apply(bodyColor: AppColors.ink, displayColor: AppColors.ink, fontFamily: inter);

  return base.copyWith(
    colorScheme: base.colorScheme.copyWith(secondary: AppColors.secondary, error: AppColors.error),
    scaffoldBackgroundColor: AppColors.scaffold,
    canvasColor: AppColors.scaffold,
    textTheme: text,
    primaryTextTheme: text,
    iconTheme: const IconThemeData(color: AppColors.ink),
    appBarTheme: const AppBarTheme(centerTitle: false, backgroundColor: AppColors.scaffold, foregroundColor: AppColors.ink, elevation: 0),
    drawerTheme: const DrawerThemeData(
      backgroundColor: SidebarColors.background,
      surfaceTintColor: Colors.transparent,
      scrimColor: Color(0x99000000),
    ),
    cardTheme: CardThemeData(
      color: AppColors.fieldFill,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: AppColors.cardBorder)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.fieldFill,
      contentPadding: AppFieldMetrics.contentPadding,
      floatingLabelBehavior: FloatingLabelBehavior.auto,
      labelStyle: text.bodyMedium?.copyWith(color: AppColors.label, fontWeight: FontWeight.w500),
      floatingLabelStyle: text.bodyMedium?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600),
      hintStyle: text.bodyLarge?.copyWith(color: AppColors.hint, fontWeight: FontWeight.w400),
      helperStyle: text.bodySmall?.copyWith(color: AppColors.helper, height: 1.35),
      errorStyle: text.bodySmall?.copyWith(color: AppColors.error, fontWeight: FontWeight.w500, height: 1.3),
      prefixIconColor: AppColors.primary,
      suffixIconColor: AppColors.helper,
      border: outline(AppColors.border),
      enabledBorder: outline(AppColors.border),
      focusedBorder: outline(AppColors.borderFocused, 1.5),
      errorBorder: outline(AppColors.error),
      focusedErrorBorder: outline(AppColors.error, 1.5),
      disabledBorder: outline(AppColors.border.withValues(alpha: 0.6)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primary,
        side: const BorderSide(color: AppColors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    scrollbarTheme: ScrollbarThemeData(
      thickness: WidgetStateProperty.all(8),
      radius: const Radius.circular(8),
      thumbColor: WidgetStateProperty.all(const Color(0xFF94A3B8)),
      trackColor: WidgetStateProperty.all(const Color(0xFFE2E8F0)),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.macOS: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
      },
    ),
  );
}

InputDecoration appInputDecoration({
  String? label,
  String? hintText,
  String? helperText,
  String? errorText,
  Widget? prefixIcon,
  Widget? suffixIcon,
  bool isRequired = false,
  bool enabled = true,
  bool compact = false,
  Color? fillColor,
}) {
  final labelText = label == null ? null : (isRequired ? '$label *' : label);
  return InputDecoration(
    labelText: labelText,
    hintText: hintText,
    helperText: helperText,
    errorText: errorText,
    prefixIcon: prefixIcon,
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: enabled ? (fillColor ?? AppColors.fieldFill) : AppColors.disabledFill,
    contentPadding: compact ? AppFieldMetrics.contentPaddingCompact : AppFieldMetrics.contentPadding,
    floatingLabelBehavior: FloatingLabelBehavior.auto,
  );
}

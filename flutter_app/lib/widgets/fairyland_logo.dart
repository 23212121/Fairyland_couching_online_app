import 'package:flutter/material.dart';

/// Fairyland Education Group wordmark. Use [onDark] on navy/green headers.
class FairylandLogo extends StatelessWidget {
  const FairylandLogo({
    super.key,
    this.height = 36,
    this.onDark = false,
    this.compact = false,
  });

  /// Square mark for a collapsed sidebar rail.
  const FairylandLogo.mark({
    super.key,
    this.height = 36,
    this.onDark = true,
  }) : compact = true;

  static const assetPath = 'assets/branding/Fairyland_logo.png';

  final double height;
  final bool onDark;
  /// When true, clips to a square emblem so it fits a collapsed rail.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (compact) {
      final pad = onDark ? 4.0 : 0.0;
      final inner = (height - pad * 2).clamp(16.0, height);
      return SizedBox(
        width: height,
        height: height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: onDark ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Padding(
            padding: EdgeInsets.all(pad),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.asset(
                assetPath,
                width: inner,
                height: inner,
                fit: BoxFit.cover,
                alignment: Alignment.centerLeft,
                filterQuality: FilterQuality.high,
                semanticLabel: 'Fairyland Education Group',
              ),
            ),
          ),
        ),
      );
    }

    final image = Image.asset(
      assetPath,
      height: height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      semanticLabel: 'Fairyland Education Group',
    );
    if (!onDark) return image;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: height * 0.22, vertical: height * 0.12),
        child: image,
      ),
    );
  }
}

class FairylandBrandTitle extends StatelessWidget {
  const FairylandBrandTitle(
    this.title, {
    super.key,
    this.onDark = false,
    this.logoHeight = 28,
    this.showLogo = true,
  });

  final String title;
  final bool onDark;
  final double logoHeight;
  /// Set false when the sidebar already shows the brand mark.
  final bool showLogo;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      title,
      overflow: TextOverflow.ellipsis,
      maxLines: 1,
    );
    if (!showLogo) return text;
    return Row(
      children: [
        FairylandLogo(height: logoHeight, onDark: onDark),
        const SizedBox(width: 10),
        Flexible(child: text),
      ],
    );
  }
}

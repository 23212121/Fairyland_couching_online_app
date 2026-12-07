import 'package:flutter/material.dart';

/// Fairyland Education Group wordmark. Use [onDark] on navy/green headers.
class FairylandLogo extends StatelessWidget {
  const FairylandLogo({
    super.key,
    this.height = 36,
    this.onDark = false,
  });

  static const assetPath = 'assets/branding/Fairyland_logo.png';

  final double height;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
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
  const FairylandBrandTitle(this.title, {super.key, this.onDark = false, this.logoHeight = 28});

  final String title;
  final bool onDark;
  final double logoHeight;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        FairylandLogo(height: logoHeight, onDark: onDark),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            title,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ),
      ],
    );
  }
}

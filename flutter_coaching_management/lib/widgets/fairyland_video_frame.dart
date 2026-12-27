import 'package:flutter/material.dart';

import '../theme/coach_layout.dart';

enum FairylandVideoDevice { mobile, tablet, laptop, desktop }

enum FairylandVideoSizeMode { minimum, normal, maximum }

/// Shared recorded-video sizing for Fairyland coaching players.
abstract final class FairylandVideoLayout {
  static const aspectRatio = 16 / 9;
  static const laptopDefaultWidth = 800.0;
  static const desktopDefaultWidth = 960.0;
  static const minWidth = 480.0;
  static const maxWidth = 1200.0;
  static const desktopMinWidth = 1440.0;

  static FairylandVideoDevice deviceFor(double screenWidth) {
    if (screenWidth < CoachLayout.phoneMax) return FairylandVideoDevice.mobile;
    if (screenWidth < CoachLayout.tabletMax) return FairylandVideoDevice.tablet;
    if (screenWidth < desktopMinWidth) return FairylandVideoDevice.laptop;
    return FairylandVideoDevice.desktop;
  }

  static bool usesFixedFrame(FairylandVideoDevice device) {
    return device == FairylandVideoDevice.laptop || device == FairylandVideoDevice.desktop;
  }

  static double defaultWidth(FairylandVideoDevice device) {
    return device == FairylandVideoDevice.desktop ? desktopDefaultWidth : laptopDefaultWidth;
  }

  static Size frameSize({
    required double screenWidth,
    required double availableWidth,
    required double availableHeight,
    FairylandVideoSizeMode mode = FairylandVideoSizeMode.normal,
  }) {
    final device = deviceFor(screenWidth);
    final safeAvailableWidth = availableWidth.isFinite && availableWidth > 0 ? availableWidth : screenWidth;
    late double width;
    if (!usesFixedFrame(device)) {
      width = safeAvailableWidth;
    } else {
      width = switch (mode) {
        FairylandVideoSizeMode.minimum => minWidth,
        FairylandVideoSizeMode.normal => defaultWidth(device),
        FairylandVideoSizeMode.maximum => maxWidth,
      };
      if (width > safeAvailableWidth) width = safeAvailableWidth;
    }
    var height = width / aspectRatio;
    if (availableHeight.isFinite && availableHeight > 0 && height > availableHeight) {
      height = availableHeight;
      width = height * aspectRatio;
      if (width > safeAvailableWidth) {
        width = safeAvailableWidth;
        height = width / aspectRatio;
      }
    }
    return Size(width, height);
  }
}

class FairylandVideoFrame extends StatefulWidget {
  const FairylandVideoFrame({
    super.key,
    required this.builder,
    this.allowSizeControls = true,
  });

  final WidgetBuilder builder;
  final bool allowSizeControls;

  @override
  State<FairylandVideoFrame> createState() => _FairylandVideoFrameState();
}

class _FairylandVideoFrameState extends State<FairylandVideoFrame> {
  FairylandVideoSizeMode mode = FairylandVideoSizeMode.normal;

  Future<void> _openFullscreen() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (context) => FairylandVideoFullscreenPage(builder: widget.builder),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final device = FairylandVideoLayout.deviceFor(screenWidth);
    final showControls = widget.allowSizeControls;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = FairylandVideoLayout.frameSize(
          screenWidth: screenWidth,
          availableWidth: constraints.maxWidth,
          availableHeight: constraints.maxHeight,
          mode: mode,
        );
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.center,
              child: SizedBox(
                width: size.width,
                height: size.height,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(FairylandVideoLayout.usesFixedFrame(device) ? 12 : 0),
                  child: ColoredBox(
                    color: Colors.black,
                    child: widget.builder(context),
                  ),
                ),
              ),
            ),
            if (showControls) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  if (FairylandVideoLayout.usesFixedFrame(device)) ...[
                    _SizeChip(
                      label: 'Small',
                      selected: mode == FairylandVideoSizeMode.minimum,
                      onTap: () => setState(() => mode = FairylandVideoSizeMode.minimum),
                    ),
                    _SizeChip(
                      label: 'Default',
                      selected: mode == FairylandVideoSizeMode.normal,
                      onTap: () => setState(() => mode = FairylandVideoSizeMode.normal),
                    ),
                    _SizeChip(
                      label: 'Large',
                      selected: mode == FairylandVideoSizeMode.maximum,
                      onTap: () => setState(() => mode = FairylandVideoSizeMode.maximum),
                    ),
                  ],
                  _SizeChip(
                    label: 'Fullscreen',
                    selected: false,
                    onTap: _openFullscreen,
                  ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

class FairylandVideoFullscreenPage extends StatelessWidget {
  const FairylandVideoFullscreenPage({super.key, required this.builder});

  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: AspectRatio(
                aspectRatio: FairylandVideoLayout.aspectRatio,
                child: builder(context),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton.filled(
                tooltip: 'Exit fullscreen',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SizeChip extends StatelessWidget {
  const _SizeChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
    );
  }
}

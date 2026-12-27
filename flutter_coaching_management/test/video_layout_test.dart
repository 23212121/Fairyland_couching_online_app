import 'package:fairyland_coaching_management/widgets/fairyland_video_frame.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('laptop default player is 800 by 450', () {
    final size = FairylandVideoLayout.frameSize(
      screenWidth: 1280,
      availableWidth: 1200,
      availableHeight: 800,
    );
    expect(size.width, 800);
    expect(size.height, 450);
  });

  test('desktop default player is 960 by 540', () {
    final size = FairylandVideoLayout.frameSize(
      screenWidth: 1600,
      availableWidth: 1500,
      availableHeight: 900,
    );
    expect(size.width, 960);
    expect(size.height, 540);
  });

  test('mobile and tablet players use full available width at 16:9', () {
    final mobile = FairylandVideoLayout.frameSize(
      screenWidth: 390,
      availableWidth: 390,
      availableHeight: 800,
    );
    expect(mobile.width, 390);
    expect(mobile.height, closeTo(390 * 9 / 16, 0.01));

    final tablet = FairylandVideoLayout.frameSize(
      screenWidth: 800,
      availableWidth: 760,
      availableHeight: 900,
    );
    expect(tablet.width, 760);
    expect(tablet.height, closeTo(760 * 9 / 16, 0.01));
  });

  test('laptop minimum and maximum keep 16:9', () {
    final minimum = FairylandVideoLayout.frameSize(
      screenWidth: 1280,
      availableWidth: 1200,
      availableHeight: 800,
      mode: FairylandVideoSizeMode.minimum,
    );
    expect(minimum, const Size(480, 270));

    final maximum = FairylandVideoLayout.frameSize(
      screenWidth: 1280,
      availableWidth: 1240,
      availableHeight: 900,
      mode: FairylandVideoSizeMode.maximum,
    );
    expect(maximum, const Size(1200, 675));
  });
}

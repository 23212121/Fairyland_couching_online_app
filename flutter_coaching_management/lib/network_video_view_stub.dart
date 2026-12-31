import 'package:flutter/material.dart';

/// Non-web platforms use [video_player] instead.
Widget buildNetworkVideoView({
  required String url,
  required ValueChanged<String?> onError,
  VoidCallback? onEnded,
  ValueChanged<bool>? onPlayingChanged,
  Key? viewKey,
}) {
  return const SizedBox.shrink();
}

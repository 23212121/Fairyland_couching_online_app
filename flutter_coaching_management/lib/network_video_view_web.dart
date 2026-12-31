import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';

Widget buildNetworkVideoView({
  required String url,
  required ValueChanged<String?> onError,
  VoidCallback? onEnded,
  ValueChanged<bool>? onPlayingChanged,
  Key? viewKey,
}) {
  final viewType = 'fairyland-video-${url.hashCode}-${DateTime.now().microsecondsSinceEpoch}';
  final video = html.VideoElement()
    ..src = url
    ..controls = true
    ..preload = 'metadata'
    ..style.border = 'none'
    ..style.width = '100%'
    ..style.height = '100%'
    ..style.objectFit = 'contain'
    ..style.backgroundColor = '#000';
  video.onError.listen((_) {
    onPlayingChanged?.call(false);
    onError('Browser could not decode this video. Re-encode as H.264 MP4 and sign in with API http://localhost:9080.');
  });
  if (onPlayingChanged != null) {
    video.onPlay.listen((_) => onPlayingChanged(true));
    video.onPlaying.listen((_) => onPlayingChanged(true));
    video.onPause.listen((_) => onPlayingChanged(false));
    video.onEnded.listen((_) => onPlayingChanged(false));
  }
  if (onEnded != null) {
    video.onEnded.listen((_) => onEnded());
  }
  ui_web.platformViewRegistry.registerViewFactory(viewType, (int _) => video);
  return SizedBox.expand(
    child: HtmlElementView(key: viewKey, viewType: viewType),
  );
}

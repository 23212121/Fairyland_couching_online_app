import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'network_video_view.dart';
import 'session_activity.dart';
import 'web_video_url.dart';
import 'widgets/fairyland_app_bar.dart';
import 'widgets/fairyland_video_frame.dart';

/// Local file preview — no `dart:io`, safe on Flutter web.
class LocalVideoPreviewPage extends StatefulWidget {
  const LocalVideoPreviewPage({
    super.key,
    required this.title,
    required this.bytes,
    this.mimeType = 'video/mp4',
  });

  final String title;
  final Uint8List bytes;
  final String mimeType;

  @override
  State<LocalVideoPreviewPage> createState() => _LocalVideoPreviewPageState();
}

class _LocalVideoPreviewPageState extends State<LocalVideoPreviewPage> {
  String? blobUrl;
  String? error;

  @override
  void initState() {
    super.initState();
    if (widget.bytes.isEmpty) {
      error = 'No video data loaded. Pick a smaller MP4 and try again.';
      return;
    }
    if (kIsWeb) {
      blobUrl = webVideoObjectUrl(widget.bytes, widget.mimeType);
      if (blobUrl == null) {
        error = 'Could not open preview in this browser';
      }
    }
  }

  @override
  void dispose() {
    VideoPlayback.setPlaying(this, false);
    if (blobUrl != null) revokeWebVideoObjectUrl(blobUrl!);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: coachingAlignedAppBar(
        context,
        AppBar(
          automaticallyImplyLeading: false,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Back',
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          title: Text(widget.title),
        ),
      ),
      body: Center(
        child: error != null
            ? Padding(padding: const EdgeInsets.all(24), child: Text(error!, textAlign: TextAlign.center))
            : kIsWeb && blobUrl != null
                ? FairylandVideoFrame(
                    builder: (_) => buildNetworkVideoView(
                      url: blobUrl!,
                      onPlayingChanged: (playing) => VideoPlayback.setPlaying(this, playing),
                      onError: (message) => setState(() => error = message ?? 'Could not play preview'),
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Before-upload preview on web uses the browser player. '
                      'If this screen is empty, upload the file and play it from Watch videos.',
                      textAlign: TextAlign.center,
                    ),
                  ),
      ),
    );
  }
}

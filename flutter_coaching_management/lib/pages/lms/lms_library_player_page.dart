import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session_activity.dart';
import '../../widgets/fairyland_app_bar.dart';
import '../../widgets/fairyland_video_frame.dart';

class LmsLibraryPlayerPage extends ConsumerStatefulWidget {
  const LmsLibraryPlayerPage({super.key, required this.contentLibraryId, this.title});

  final String contentLibraryId;
  final String? title;

  @override
  ConsumerState<LmsLibraryPlayerPage> createState() => _LmsLibraryPlayerPageState();
}

class _LmsLibraryPlayerPageState extends ConsumerState<LmsLibraryPlayerPage> {
  VideoPlayerController? controller;
  String? error;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    try {
      final play = await ref.read(apiProvider).lmsContentPlayUrl(widget.contentLibraryId);
      final url = play['playUrl']?.toString();
      if (url == null || url.isEmpty) throw StateError('No play URL');
      final c = VideoPlayerController.networkUrl(Uri.parse(url));
      await c.initialize();
      c.addListener(_onTick);
      c.addListener(_syncPlayback);
      setState(() => controller = c);
      await c.play();
      _syncPlayback();
    } catch (err) {
      setState(() => error = errorText(err));
    }
  }

  void _syncPlayback() {
    final c = controller;
    VideoPlayback.setPlaying(this, c != null && c.value.isPlaying);
  }

  void _onTick() {
    final c = controller;
    if (c == null || !c.value.isInitialized) return;
    final pos = c.value.position.inSeconds;
    final dur = c.value.duration.inSeconds;
    final pct = dur > 0 ? ((pos / dur) * 100).round().clamp(0, 100) : 0;
    ref.read(apiProvider).lmsUpsertProgress(
          contentLibraryId: widget.contentLibraryId,
          positionSeconds: pos,
          watchedSeconds: pos,
          completionPercent: pct,
          completed: dur > 0 && pos >= dur - 5,
        );
  }

  @override
  void dispose() {
    VideoPlayback.setPlaying(this, false);
    controller?.removeListener(_onTick);
    controller?.removeListener(_syncPlayback);
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Scaffold(
      appBar: coachingAlignedAppBar(
        context,
        AppBar(
          automaticallyImplyLeading: false,
          leading: coachingAppBarLeading(context),
          title: Text(widget.title ?? 'Lesson'),
        ),
      ),
      body: error != null
          ? Center(child: Text(error!))
          : c == null || !c.value.isInitialized
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: EdgeInsets.symmetric(
                    horizontal: FairylandVideoLayout.usesFixedFrame(FairylandVideoLayout.deviceFor(MediaQuery.sizeOf(context).width)) ? 16 : 0,
                    vertical: 16,
                  ),
                  children: [
                    FairylandVideoFrame(
                      builder: (_) => Center(
                        child: AspectRatio(
                          aspectRatio: c.value.aspectRatio == 0 ? FairylandVideoLayout.aspectRatio : c.value.aspectRatio,
                          child: VideoPlayer(c),
                        ),
                      ),
                    ),
                    VideoProgressIndicator(c, allowScrubbing: true),
                  ],
                ),
    );
  }
}
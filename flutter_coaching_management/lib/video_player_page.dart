import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import 'network_video_view.dart';
import 'session_activity.dart';
import 'web_auth_video_fetch.dart';
import 'web_video_url.dart';
import 'widgets/fairyland_app_bar.dart';
import 'widgets/fairyland_video_frame.dart';

class S3MediaPlayerPage extends StatefulWidget {
  const S3MediaPlayerPage({
    super.key,
    required this.title,
    required this.playUrl,
    this.authFileUrl,
    this.accessToken,
    this.qualityLabel,
    this.onCompleted,
    this.embedded = false,
  });

  final String title;
  final String playUrl;
  final String? authFileUrl;
  final String? accessToken;
  final String? qualityLabel;
  final VoidCallback? onCompleted;
  final bool embedded;

  @override
  State<S3MediaPlayerPage> createState() => _S3MediaPlayerPageState();
}

class _S3MediaPlayerPageState extends State<S3MediaPlayerPage> {
  VideoPlayerController? controller;
  String? error;
  bool webPlayer = false;
  String? webPlayUrl;
  String? webBlobUrl;
  bool webAuthLoading = false;
  bool completedSent = false;

  void _markCompleted() {
    if (completedSent || widget.onCompleted == null) return;
    completedSent = true;
    widget.onCompleted!();
  }

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _openExternal() async {
    final uri = Uri.tryParse(widget.playUrl);
    if (uri == null || !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open the video link')));
      }
    }
  }

  Future<void> _start() async {
    if (widget.playUrl.isEmpty) {
      setState(() => error = 'No play link is available');
      return;
    }
    if (kIsWeb) {
      var url = widget.playUrl;
      final authFile = widget.authFileUrl;
      final token = widget.accessToken;
      if (authFile != null &&
          authFile.isNotEmpty &&
          token != null &&
          token.isNotEmpty &&
          (!_presignedUrlReachableOnDevice(url) || url.isEmpty)) {
        final sep = authFile.contains('?') ? '&' : '?';
        url = '$authFile${sep}access_token=${Uri.encodeComponent(token)}';
      }
      setState(() {
        webPlayer = true;
        webPlayUrl = url;
        error = null;
      });
      return;
    }
    try {
      final headers = _videoAuthHeaders(widget.accessToken);
      var uri = widget.playUrl;
      if (headers.isNotEmpty && widget.authFileUrl != null && widget.authFileUrl!.isNotEmpty) {
        uri = widget.authFileUrl!;
      } else if (!_presignedUrlReachableOnDevice(uri) && widget.authFileUrl != null && widget.authFileUrl!.isNotEmpty) {
        uri = widget.authFileUrl!;
      }
      final player = VideoPlayerController.networkUrl(
        Uri.parse(uri),
        httpHeaders: headers,
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
      );
      await player.initialize();
      player.addListener(() {
        VideoPlayback.setPlaying(this, player.value.isPlaying);
        if (!mounted) return;
        final duration = player.value.duration;
        final position = player.value.position;
        if (duration > Duration.zero && position >= duration - const Duration(milliseconds: 400)) {
          _markCompleted();
        }
        setState(() {});
      });
      await player.play();
      if (!mounted) {
        await player.dispose();
        return;
      }
      setState(() => controller = player);
    } catch (err) {
      if (mounted) {
        setState(() => error = 'Playback failed on this device. Use H.264 MP4, check API at 10.0.2.2:9080, or open externally.\n($err)');
      }
    }
  }

  Future<void> _retryWebWithAuth() async {
    final fileUrl = widget.authFileUrl;
    final token = widget.accessToken;
    if (fileUrl == null || token == null || token.isEmpty || webAuthLoading) return;
    setState(() {
      webAuthLoading = true;
      error = null;
    });
    final blob = await fetchAuthorizedVideoBlobUrl(fileUrl: fileUrl, accessToken: token);
    if (!mounted) return;
    if (blob == null) {
      setState(() {
        webAuthLoading = false;
        error = 'Could not load video from the server. Sign in again or use Open in browser.';
      });
      return;
    }
    if (webBlobUrl != null) revokeAuthorizedVideoBlobUrl(webBlobUrl!);
    setState(() {
      webBlobUrl = blob;
      webPlayUrl = blob;
      webAuthLoading = false;
    });
  }

  @override
  void dispose() {
    VideoPlayback.setPlaying(this, false);
    controller?.dispose();
    if (webBlobUrl != null) revokeAuthorizedVideoBlobUrl(webBlobUrl!);
    super.dispose();
  }

  String _timeLabel(Duration value) {
    final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    final hours = value.inHours;
    return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
  }

  Widget _playerSurface() {
    final player = controller;
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(error!, style: const TextStyle(color: Colors.white), textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _openExternal,
                icon: const Icon(Icons.open_in_new_outlined),
                label: const Text('Open in browser'),
              ),
            ],
          ),
        ),
      );
    }
    if (webPlayer) {
      if (webAuthLoading) {
        return const Center(child: CircularProgressIndicator(color: Colors.white));
      }
      return buildNetworkVideoView(
        url: webPlayUrl ?? widget.playUrl,
        onEnded: _markCompleted,
        onPlayingChanged: (playing) => VideoPlayback.setPlaying(this, playing),
        onError: (message) {
          if (!mounted) return;
          if (widget.authFileUrl != null && webBlobUrl == null) {
            _retryWebWithAuth();
            return;
          }
          setState(() => error = message);
        },
      );
    }
    if (player == null || !player.value.isInitialized) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }
    return Stack(
      alignment: Alignment.center,
      children: [
        Center(
          child: AspectRatio(
            aspectRatio: player.value.aspectRatio == 0 ? FairylandVideoLayout.aspectRatio : player.value.aspectRatio,
            child: VideoPlayer(player),
          ),
        ),
        if (!player.value.isPlaying)
          IconButton.filled(
            iconSize: 56,
            onPressed: () => player.play(),
            icon: const Icon(Icons.play_arrow_rounded),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final player = controller;
    final duration = player?.value.duration ?? Duration.zero;
    final position = player?.value.position ?? Duration.zero;
    if (widget.embedded) {
      return ColoredBox(color: Colors.black, child: _playerSurface());
    }
    return Scaffold(
      appBar: coachingAlignedAppBar(
        context,
        AppBar(
          automaticallyImplyLeading: false,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Back',
            onPressed: () => fairylandBack(context),
          ),
          title: Text(widget.title),
        ),
      ),
      body: ListView(
        padding: EdgeInsets.symmetric(
          horizontal: FairylandVideoLayout.usesFixedFrame(FairylandVideoLayout.deviceFor(MediaQuery.sizeOf(context).width)) ? 16 : 0,
          vertical: 16,
        ),
        children: [
          if (widget.qualityLabel != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(widget.qualityLabel!, style: Theme.of(context).textTheme.bodyMedium),
            ),
          FairylandVideoFrame(builder: (_) => _playerSurface()),
          if (kIsWeb && error == null) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _openExternal,
                  icon: const Icon(Icons.open_in_new_outlined),
                  label: const Text('Open in browser if playback fails'),
                ),
              ),
            ),
          ],
          if (player != null && player.value.isInitialized) ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () {
                      if (player.value.isPlaying) {
                        player.pause();
                      } else {
                        player.play();
                      }
                      setState(() {});
                    },
                    icon: Icon(player.value.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
                  ),
                  Expanded(
                    child: Slider(
                      value: position.inMilliseconds.clamp(0, duration.inMilliseconds == 0 ? 1 : duration.inMilliseconds).toDouble(),
                      max: (duration.inMilliseconds == 0 ? 1 : duration.inMilliseconds).toDouble(),
                      onChanged: duration.inMilliseconds == 0
                          ? null
                          : (value) => player.seekTo(Duration(milliseconds: value.round())),
                    ),
                  ),
                  Text('${_timeLabel(position)} / ${_timeLabel(duration)}', style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class LocalPickPreviewPage extends StatefulWidget {
  const LocalPickPreviewPage({super.key, required this.title, required this.path, this.bytes, this.mimeType});

  final String title;
  final String? path;
  final Uint8List? bytes;
  final String? mimeType;

  @override
  State<LocalPickPreviewPage> createState() => _LocalPickPreviewPageState();
}

class _LocalPickPreviewPageState extends State<LocalPickPreviewPage> {
  VideoPlayerController? controller;
  String? error;
  String? blobUrl;
  bool webPreview = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    if (kIsWeb) {
      final bytes = widget.bytes;
      if (bytes == null || bytes.isEmpty) {
        if (mounted) {
          setState(() => error = 'On web, pick the video again so it loads in memory (try a smaller MP4).');
        }
        return;
      }
      blobUrl = webVideoObjectUrl(bytes, widget.mimeType ?? 'video/mp4');
      if (blobUrl == null) {
        if (mounted) setState(() => error = 'Could not build a preview link for this file');
        return;
      }
      if (mounted) setState(() => webPreview = true);
      return;
    }
    try {
      late final VideoPlayerController player;
      if (widget.path != null && widget.path!.isNotEmpty) {
        player = VideoPlayerController.file(File(widget.path!));
      } else if (widget.bytes != null && widget.bytes!.isNotEmpty) {
        blobUrl = webVideoObjectUrl(widget.bytes!, widget.mimeType ?? 'video/mp4');
        if (blobUrl == null) {
          if (mounted) setState(() => error = 'Preview is not available for this file');
          return;
        }
        player = VideoPlayerController.networkUrl(Uri.parse(blobUrl!));
      } else {
        if (mounted) setState(() => error = 'No preview is available for this file');
        return;
      }
      await player.initialize();
      player.addListener(() => VideoPlayback.setPlaying(this, player.value.isPlaying));
      await player.play();
      if (!mounted) {
        await player.dispose();
        return;
      }
      setState(() => controller = player);
    } catch (_) {
      if (mounted) setState(() => error = 'Could not preview this video');
    }
  }

  @override
  void dispose() {
    VideoPlayback.setPlaying(this, false);
    controller?.dispose();
    if (blobUrl != null) revokeWebVideoObjectUrl(blobUrl!);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final player = controller;
    return Scaffold(
      appBar: coachingAlignedAppBar(
        context,
        AppBar(
          automaticallyImplyLeading: false,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Back',
            onPressed: () => fairylandBack(context),
          ),
          title: Text(widget.title),
        ),
      ),
      body: Center(
        child: error != null
            ? Padding(padding: const EdgeInsets.all(24), child: Text(error!, textAlign: TextAlign.center))
            : webPreview && blobUrl != null
                ? FairylandVideoFrame(
                    builder: (_) => buildNetworkVideoView(
                      url: blobUrl!,
                      onPlayingChanged: (playing) => VideoPlayback.setPlaying(this, playing),
                      onError: (message) {
                        if (mounted) setState(() => error = message ?? 'Could not play preview');
                      },
                    ),
                  )
                : player == null || !player.value.isInitialized
                    ? const CircularProgressIndicator()
                    : FairylandVideoFrame(
                        builder: (_) => Center(
                          child: AspectRatio(
                            aspectRatio: player.value.aspectRatio == 0 ? FairylandVideoLayout.aspectRatio : player.value.aspectRatio,
                            child: VideoPlayer(player),
                          ),
                        ),
                      ),
      ),
    );
  }
}

Map<String, String> _videoAuthHeaders(String? accessToken) {
  if (accessToken == null || accessToken.isEmpty) return const {};
  return {'Authorization': 'Bearer $accessToken'};
}

bool _presignedUrlReachableOnDevice(String url) {
  if (url.isEmpty) return false;
  final host = Uri.tryParse(url)?.host.toLowerCase();
  if (host == null || host.isEmpty) return false;
  const local = {'localhost', '127.0.0.1', 'minio', 'host.docker.internal'};
  return !local.contains(host);
}

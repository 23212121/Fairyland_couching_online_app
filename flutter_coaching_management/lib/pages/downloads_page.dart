import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../downloads.dart';
import '../format.dart';
import '../session_activity.dart';
import '../widgets.dart';
import '../widgets/fairyland_video_frame.dart';
import 'student_home_dashboard.dart';

class DownloadsPage extends StatefulWidget {
  const DownloadsPage({super.key, this.embeddedInStudentShell = false});

  final bool embeddedInStudentShell;

  @override
  State<DownloadsPage> createState() => _DownloadsPageState();
}

class _DownloadsPageState extends State<DownloadsPage> {
  late Future<List<SavedClass>> future = DownloadLibrary.all();

  @override
  Widget build(BuildContext context) {
    final embedded = widget.embeddedInStudentShell;
    final content = RefreshIndicator(
      color: embedded ? StudentCoachColors.header : null,
      onRefresh: () async => setState(() => future = DownloadLibrary.all()),
      child: FutureBuilder(
        future: future,
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final items = snapshot.data!;
          if (items.isEmpty) {
            return const EmptyView(title: 'No downloaded classes', detail: 'Open a subject folder and download a recording. It stays on this device.');
          }
          return ListView.builder(
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              return ListTile(
                title: Text(item.title),
                subtitle: Text(formatWhen(item.savedAt)),
                leading: const Icon(Icons.play_circle_outline),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    await DownloadLibrary.forget(item.recordingId);
                    setState(() => future = DownloadLibrary.all());
                  },
                ),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LocalPlayerPage(filePath: item.filePath, title: item.title))),
              );
            },
          );
        },
      ),
    );
    if (!embedded) return content;
    return ColoredBox(color: StudentCoachColors.pageBg, child: content);
  }
}

class LocalPlayerPage extends StatefulWidget {
  const LocalPlayerPage({super.key, required this.filePath, required this.title});
  final String filePath;
  final String title;

  @override
  State<LocalPlayerPage> createState() => _LocalPlayerPageState();
}

class _LocalPlayerPageState extends State<LocalPlayerPage> {
  late final VideoPlayerController controller = VideoPlayerController.file(File(widget.filePath));
  String? error;

  @override
  void initState() {
    super.initState();
    controller.addListener(_syncPlayback);
    controller.initialize().then((_) {
      controller.play();
      _syncPlayback();
      if (mounted) setState(() {});
    }).catchError((Object err) {
      if (mounted) setState(() => error = 'This file cannot be played here');
    });
  }

  void _syncPlayback() {
    VideoPlayback.setPlaying(this, controller.value.isPlaying);
  }

  @override
  void dispose() {
    VideoPlayback.setPlaying(this, false);
    controller.removeListener(_syncPlayback);
    controller.dispose();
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
      body: error != null
          ? EmptyView(title: error!)
          : controller.value.isInitialized
              ? Center(
                  child: FairylandVideoFrame(
                    builder: (_) => Center(
                      child: AspectRatio(
                        aspectRatio: controller.value.aspectRatio == 0 ? FairylandVideoLayout.aspectRatio : controller.value.aspectRatio,
                        child: VideoPlayer(controller),
                      ),
                    ),
                  ),
                )
              : const Center(child: CircularProgressIndicator()),
    );
  }
}

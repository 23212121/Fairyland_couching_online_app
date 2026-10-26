import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:livekit_client/livekit_client.dart';

import '../api.dart';
import '../session.dart';
import '../widgets.dart';

class LivePage extends ConsumerStatefulWidget {
  const LivePage({super.key, required this.classId, required this.title});
  final String classId;
  final String title;

  @override
  ConsumerState<LivePage> createState() => _LivePageState();
}

class _LivePageState extends ConsumerState<LivePage> {
  Room? room;
  String? error;
  bool joining = true;

  @override
  void initState() {
    super.initState();
    connect();
  }

  Future<void> connect() async {
    try {
      final join = await ref.read(apiProvider).joinClass(widget.classId);
      final next = Room();
      await next.connect(join['url'].toString(), join['token'].toString());
      if (ref.read(sessionProvider).role == 'TEACHER') {
        await next.localParticipant?.setCameraEnabled(true);
        await next.localParticipant?.setMicrophoneEnabled(true);
      }
      next.addListener(refresh);
      if (!mounted) {
        await next.disconnect();
        return;
      }
      setState(() {
        room = next;
        joining = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        joining = false;
      });
    }
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    room?.removeListener(refresh);
    room?.disconnect();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tracks = <VideoTrack>[];
    final current = room;
    if (current != null) {
      final local = current.localParticipant;
      if (local != null) {
        for (final publication in local.videoTrackPublications) {
          final track = publication.track;
          if (track != null) tracks.add(track);
        }
      }
      for (final participant in current.remoteParticipants.values) {
        for (final publication in participant.videoTrackPublications) {
          final track = publication.track;
          if (track != null) tracks.add(track);
        }
      }
    }
    return Scaffold(
      appBar: fairylandAppBar(context, title: widget.title),
      body: joining
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: error!)
              : tracks.isEmpty
                  ? const EmptyView(title: 'Connected', detail: 'Waiting for the teacher to start the camera.')
                  : ListView(
                      padding: const EdgeInsets.all(12),
                      children: [
                        for (final track in tracks)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: AspectRatio(aspectRatio: 16 / 9, child: VideoTrackRenderer(track)),
                          ),
                      ],
                    ),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../format.dart';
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
  LocalVideoTrack? cameraTrack;
  String? error;
  bool joining = true;
  bool chatOpen = true;
  bool micOn = false;
  bool camOn = false;
  bool publishing = false;
  String? teacherId;
  bool canPublish = false;
  bool chatEnabled = true;
  List<MediaDevice> cameras = [];
  String? selectedCameraId;
  String? cameraWarning;
  List<Map<String, dynamic>> messages = [];
  final chatCtrl = TextEditingController();
  Timer? poll;

  bool get isTeacher {
    final role = ref.read(sessionProvider).role;
    return role == 'TEACHER' || isAdmin(role);
  }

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
      next.addListener(refresh);
      teacherId = join['teacherId']?.toString();
      canPublish = join['canPublish'] == true;
      chatEnabled = join['chatEnabled'] != false;
      if (!mounted) {
        await next.disconnect();
        return;
      }
      setState(() {
        room = next;
        joining = false;
      });
      if (canPublish) {
        await _loadCameras();
      }
      await _loadMessages();
      poll = Timer.periodic(const Duration(seconds: 3), (_) => _loadMessages());
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        joining = false;
      });
    }
  }

  Future<void> _loadCameras() async {
    try {
      final devices = await Hardware.instance.enumerateDevices(type: 'videoinput');
      final external = devices.where((device) => !_isBuiltInCamera(device.label)).toList();
      final prefs = await SharedPreferences.getInstance();
      final remembered = prefs.getString('live.externalCamera');
      String? selected;
      if (external.any((device) => device.deviceId == remembered)) {
        selected = remembered;
      } else if (external.isNotEmpty) {
        selected = external.first.deviceId;
      }
      if (!mounted) return;
      setState(() {
        cameras = external;
        selectedCameraId = selected;
        cameraWarning = external.isEmpty
            ? 'Connect an external camera. The laptop webcam is not used for live classes.'
            : null;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() => cameraWarning = 'Could not list cameras. Allow camera permission, then try again.');
    }
  }

  bool _isBuiltInCamera(String label) {
    final value = label.toLowerCase();
    return value.contains('integrated') ||
        value.contains('built-in') ||
        value.contains('builtin') ||
        value.contains('facetime') ||
        value.contains('isight') ||
        value.contains('laptop') ||
        value.contains('internal');
  }

  Future<void> _publishCamera() async {
    if (!canPublish) return;
    if (selectedCameraId == null) {
      setState(() => cameraWarning = 'Select an external camera before going live.');
      return;
    }
    setState(() => publishing = true);
    try {
      await cameraTrack?.stop();
      cameraTrack = await LocalVideoTrack.createCameraTrack(
        CameraCaptureOptions(deviceId: selectedCameraId, params: VideoParametersPresets.h720_169),
      );
      await room?.localParticipant?.publishVideoTrack(cameraTrack!);
      await room?.localParticipant?.setMicrophoneEnabled(true);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('live.externalCamera', selectedCameraId!);
      if (!mounted) return;
      setState(() {
        camOn = true;
        micOn = true;
        publishing = false;
        cameraWarning = null;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        publishing = false;
        cameraWarning = errorText(err);
      });
    }
  }

  Future<void> _toggleMic() async {
    if (!canPublish) return;
    final next = !micOn;
    await room?.localParticipant?.setMicrophoneEnabled(next);
    setState(() => micOn = next);
  }

  Future<void> _stopCamera() async {
    await cameraTrack?.stop();
    cameraTrack = null;
    await room?.localParticipant?.setCameraEnabled(false);
    setState(() => camOn = false);
  }

  Future<void> _loadMessages() async {
    try {
      final rows = isTeacher
          ? await ref.read(apiProvider).liveClassMessages(widget.classId)
          : await ref.read(apiProvider).liveClassMyMessages(widget.classId);
      if (!mounted) return;
      setState(() => messages = rows);
    } catch (_) {}
  }

  Future<void> _sendChat() async {
    final text = chatCtrl.text.trim();
    if (text.isEmpty) return;
    try {
      if (isTeacher) {
        showMessage(context, 'Tap Reply privately on a student question.');
        return;
      }
      await ref.read(apiProvider).sendLiveClassMessage(widget.classId, text);
      chatCtrl.clear();
      await _loadMessages();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> _replyTo(Map<String, dynamic> row) async {
    final text = chatCtrl.text.trim();
    if (text.isEmpty) {
      showMessage(context, 'Type a reply first.');
      return;
    }
    try {
      await ref.read(apiProvider).replyLiveClassMessage(widget.classId, row['id'].toString(), text);
      chatCtrl.clear();
      await _loadMessages();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  List<VideoTrack> _teacherTracks() {
    final tracks = <VideoTrack>[];
    final current = room;
    if (current == null) return tracks;
    if (canPublish) {
      final local = current.localParticipant;
      if (local != null) {
        for (final publication in local.videoTrackPublications) {
          final track = publication.track;
          if (track != null) tracks.add(track);
        }
      }
    }
    for (final participant in current.remoteParticipants.values) {
      if (teacherId != null && participant.identity != teacherId) continue;
      for (final publication in participant.videoTrackPublications) {
        final track = publication.track;
        if (track != null) tracks.add(track);
      }
    }
    return tracks;
  }

  @override
  void dispose() {
    poll?.cancel();
    chatCtrl.dispose();
    cameraTrack?.stop();
    room?.removeListener(refresh);
    final id = widget.classId;
    final api = ref.read(apiProvider);
    api.leaveLiveClass(id).catchError((_) {});
    room?.disconnect();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tracks = _teacherTracks();
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Scaffold(
      appBar: fairylandAppBar(
        context,
        title: widget.title,
        actions: [
          if (isTeacher)
            IconButton(
              tooltip: chatEnabled ? 'Chat on' : 'Chat off',
              onPressed: () async {
                try {
                  final next = !chatEnabled;
                  await ref.read(apiProvider).setLiveClassChat(widget.classId, next);
                  setState(() => chatEnabled = next);
                } catch (err) {
                  if (mounted) showMessage(context, errorText(err));
                }
              },
              icon: Icon(chatEnabled ? Icons.chat_bubble_outline : Icons.speaker_notes_off_outlined),
            ),
          IconButton(
            tooltip: 'Ask teacher',
            onPressed: () => setState(() => chatOpen = !chatOpen),
            icon: const Icon(Icons.forum_outlined),
          ),
        ],
      ),
      body: joining
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: error!)
              : Row(
                  children: [
                    Expanded(child: _stage(tracks)),
                    if (chatOpen && wide) SizedBox(width: 340, child: _chatPanel()),
                  ],
                ),
      bottomSheet: chatOpen && !wide && !joining && error == null ? SizedBox(height: 280, child: _chatPanel()) : null,
    );
  }

  Widget _stage(List<VideoTrack> tracks) {
    return Column(
      children: [
        if (canPublish) _cameraBar(),
        Expanded(
          child: tracks.isEmpty
              ? EmptyView(
                  title: canPublish ? 'Camera preview' : 'Waiting for the teacher',
                  detail: canPublish
                      ? (cameraWarning ?? 'Select an external camera, then start broadcasting.')
                      : 'You will see and hear only your teacher. Other students are not shown.',
                )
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
        ),
        if (canPublish)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Wrap(
              spacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: publishing ? null : (camOn ? _stopCamera : _publishCamera),
                  icon: Icon(camOn ? Icons.videocam_off_outlined : Icons.videocam_outlined),
                  label: Text(camOn ? 'Stop camera' : 'Broadcast external camera'),
                ),
                OutlinedButton.icon(
                  onPressed: _toggleMic,
                  icon: Icon(micOn ? Icons.mic_outlined : Icons.mic_off_outlined),
                  label: Text(micOn ? 'Mute' : 'Unmute'),
                ),
                OutlinedButton(
                  onPressed: () async {
                    try {
                      await ref.read(apiProvider).endLiveClass(widget.classId);
                      if (mounted) Navigator.pop(context);
                    } catch (err) {
                      if (mounted) showMessage(context, errorText(err));
                    }
                  },
                  child: const Text('End class'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _cameraBar() {
    return Material(
      color: const Color(0xFFF8FAFC),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('External camera', style: TextStyle(fontWeight: FontWeight.w700)),
            if (cameraWarning != null) Text(cameraWarning!, style: const TextStyle(color: AppColors.error, fontSize: 12)),
            Row(
              children: [
                Expanded(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    hint: const Text('Select external camera'),
                    value: cameras.any((device) => device.deviceId == selectedCameraId) ? selectedCameraId : null,
                    items: [
                      for (final device in cameras)
                        DropdownMenuItem(value: device.deviceId, child: Text(device.label.isEmpty ? 'Camera' : device.label)),
                    ],
                    onChanged: (value) => setState(() => selectedCameraId = value),
                  ),
                ),
                IconButton(onPressed: _loadCameras, tooltip: 'Refresh cameras', icon: const Icon(Icons.refresh)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _chatPanel() {
    final visible = isTeacher
        ? messages
        : messages.where((row) {
            final mine = row['studentUserId']?.toString() == ref.read(sessionProvider).userId;
            return mine || row['senderType'] == 'TEACHER';
          }).toList();
    return Material(
      elevation: 8,
      child: Column(
        children: [
          ListTile(
            dense: true,
            title: Text(isTeacher ? 'Student questions' : 'Ask your teacher'),
            subtitle: Text(isTeacher ? 'Only you see every student. Replies stay private.' : 'Only you and your teacher see this chat.'),
          ),
          const Divider(height: 1),
          Expanded(
            child: visible.isEmpty
                ? const Center(child: Text('No messages yet'))
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: visible.length,
                    itemBuilder: (_, i) {
                      final row = visible[i];
                      final teacher = row['senderType'] == 'TEACHER';
                      return Align(
                        alignment: teacher ? Alignment.centerLeft : Alignment.centerRight,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: teacher ? const Color(0xFFE0F2FE) : const Color(0xFFEEF2FF),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (isTeacher && !teacher)
                                Text(row['studentName']?.toString() ?? 'Student', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                              Text(row['body']?.toString() ?? ''),
                              if (isTeacher && !teacher)
                                TextButton(onPressed: () => _replyTo(row), child: const Text('Reply privately')),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: AppTextField(
                    controller: chatCtrl,
                    chatStyle: true,
                    hintText: isTeacher ? 'Private reply…' : 'Ask the teacher…',
                    enabled: chatEnabled || isTeacher,
                    onSubmitted: (_) {
                      if (!isTeacher) _sendChat();
                    },
                  ),
                ),
                IconButton(onPressed: _sendChat, icon: const Icon(Icons.send)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

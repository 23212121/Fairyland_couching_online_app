import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../session_activity.dart';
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
  Map<String, dynamic>? classCard;
  String? replyToId;
  final chatCtrl = TextEditingController();
  Timer? poll;

  String _liveKitUrl(String url) {
    if (kIsWeb && url.contains('10.0.2.2')) {
      return url.replaceFirst('10.0.2.2', 'localhost');
    }
    return url;
  }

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
      await next.connect(_liveKitUrl(join['url']?.toString() ?? ''), join['token'].toString());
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
      VideoPlayback.setPlaying(this, true);
      if (canPublish) {
        await _loadCameras();
      }
      await _loadCard();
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
      final usable = external.isNotEmpty ? external : devices;
      final prefs = await SharedPreferences.getInstance();
      final remembered = prefs.getString('live.externalCamera');
      String? selected;
      if (usable.any((device) => device.deviceId == remembered)) {
        selected = remembered;
      } else if (usable.isNotEmpty) {
        selected = usable.first.deviceId;
      }
      if (!mounted) return;
      setState(() {
        cameras = usable;
        selectedCameraId = selected;
        cameraWarning = usable.isEmpty
            ? 'No camera was found. Allow camera permission, then refresh.'
            : external.isEmpty
                ? 'No external camera found. The available camera will be used for this class.'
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
      setState(() => cameraWarning = 'Select a camera before going live.');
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

  Future<void> _loadCard() async {
    try {
      final card = await ref.read(apiProvider).liveClassCard(widget.classId);
      if (!mounted) return;
      setState(() => classCard = card);
    } catch (_) {}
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
        if (replyToId == null) {
          showMessage(context, 'Choose a student question, then send the private reply.');
          return;
        }
        await ref.read(apiProvider).replyLiveClassMessage(widget.classId, replyToId!, text);
        replyToId = null;
      } else {
        await ref.read(apiProvider).sendLiveClassMessage(widget.classId, text);
      }
      chatCtrl.clear();
      await _loadMessages();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  void _replyTo(Map<String, dynamic> row) {
    setState(() => replyToId = row['id']?.toString());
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
    VideoPlayback.setPlaying(this, false);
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
      backgroundColor: const Color(0xFF0B1220),
      appBar: fairylandAppBar(
        context,
        title: widget.title,
        actions: [
          if (isTeacher)
            IconButton(
              tooltip: chatEnabled ? 'Comments on' : 'Comments off',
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
            tooltip: 'Class comments',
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
                    if (chatOpen && wide) SizedBox(width: 380, child: _chatPanel()),
                  ],
                ),
      bottomSheet: chatOpen && !wide && !joining && error == null ? SizedBox(height: 320, child: _chatPanel()) : null,
    );
  }

  Widget _stage(List<VideoTrack> tracks) {
    final card = classCard ?? const <String, dynamic>{};
    final course = card['courseTitle']?.toString() ?? '';
    final subject = card['subjectName']?.toString() ?? '';
    final teacher = card['teacherName']?.toString() ?? '';
    final start = formatWhen(card['startAt']);
    final end = formatWhen(card['endAt']);
    return Column(
      children: [
        Container(
          width: double.infinity,
          color: const Color(0xFF111827),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)),
              const SizedBox(height: 4),
              Text(
                [
                  if (course.isNotEmpty) course,
                  if (subject.isNotEmpty) subject,
                  if (teacher.isNotEmpty) 'Teacher: $teacher',
                  if (start.isNotEmpty) 'Starts $start',
                  if (end.isNotEmpty) 'Ends $end',
                ].join('  ·  '),
                style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 13),
              ),
            ],
          ),
        ),
        if (canPublish) _cameraBar(),
        Expanded(
          child: tracks.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.videocam_outlined, color: Color(0xFF94A3B8), size: 42),
                        const SizedBox(height: 12),
                        Text(
                          canPublish ? 'Camera preview' : 'Waiting for the teacher',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          canPublish
                              ? (cameraWarning ?? 'Select a camera, then start broadcasting.')
                              : 'You will see and hear only your teacher. Other students are not shown.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(0xFFCBD5E1)),
                        ),
                      ],
                    ),
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.all(12),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: ColoredBox(
                      color: Colors.black,
                      child: VideoTrackRenderer(tracks.first),
                    ),
                  ),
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
                  label: Text(camOn ? 'Stop camera' : 'Start camera'),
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
            const Text('Class camera', style: TextStyle(fontWeight: FontWeight.w700)),
            if (cameraWarning != null) Text(cameraWarning!, style: const TextStyle(color: AppColors.error, fontSize: 12)),
            Row(
              children: [
                Expanded(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    hint: const Text('Select camera'),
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
    final selected = messages.cast<Map<String, dynamic>?>().firstWhere(
          (row) => row?['id']?.toString() == replyToId,
          orElse: () => null,
        );
    return Material(
      color: Colors.white,
      elevation: 8,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            color: const Color(0xFFF8FAFC),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(isTeacher ? 'Class comments' : 'Ask your teacher', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                const SizedBox(height: 2),
                Text(
                  isTeacher ? 'Student comments stay private. Reply to one student at a time.' : 'Only you and your teacher can see these comments.',
                  style: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: visible.isEmpty
                ? const Center(child: Text('No comments yet', style: TextStyle(color: Color(0xFF64748B))))
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: visible.length,
                    itemBuilder: (_, i) {
                      final row = visible[i];
                      final teacher = row['senderType'] == 'TEACHER';
                      final selectedRow = replyToId != null && replyToId == row['id']?.toString();
                      return Align(
                        alignment: teacher ? Alignment.centerLeft : Alignment.centerRight,
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 300),
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                          decoration: BoxDecoration(
                            color: teacher ? const Color(0xFFE0F2FE) : const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(14),
                            border: selectedRow ? Border.all(color: const Color(0xFF0E6B56)) : null,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                teacher ? 'Teacher' : (row['studentName']?.toString() ?? 'You'),
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF334155)),
                              ),
                              const SizedBox(height: 4),
                              Text(row['body']?.toString() ?? '', style: const TextStyle(height: 1.35)),
                              const SizedBox(height: 4),
                              Text(formatWhen(row['createdAt']), style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                              if (isTeacher && !teacher)
                                TextButton(
                                  onPressed: () => _replyTo(row),
                                  child: Text(row['answered'] == true ? 'Reply again' : 'Reply'),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (isTeacher && selected != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Replying to ${selected['studentName'] ?? 'student'}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF0E6B56)),
                    ),
                  ),
                  TextButton(onPressed: () => setState(() => replyToId = null), child: const Text('Cancel')),
                ],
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
                    hintText: isTeacher ? 'Write a private reply…' : 'Write a comment for the teacher…',
                    enabled: chatEnabled || isTeacher,
                    onSubmitted: (_) => _sendChat(),
                  ),
                ),
                IconButton(onPressed: chatEnabled || isTeacher ? _sendChat : null, icon: const Icon(Icons.send)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

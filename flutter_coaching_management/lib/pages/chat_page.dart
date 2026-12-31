import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../widgets.dart';

class ChatPage extends ConsumerStatefulWidget {
  const ChatPage({super.key, required this.courseId, required this.title});
  final String courseId;
  final String title;

  @override
  ConsumerState<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends ConsumerState<ChatPage> {
  final text = TextEditingController();
  final scroll = ScrollController();
  List<Map<String, dynamic>> messages = [];
  Timer? timer;
  WebSocketChannel? channel;
  bool sending = false;

  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(seconds: 4), (_) => load(silent: true));
    connect();
  }

  Future<void> load({bool silent = false}) async {
    try {
      final next = await ref.read(apiProvider).messages(widget.courseId);
      if (!mounted) return;
      final follow = !scroll.hasClients || scroll.position.pixels >= scroll.position.maxScrollExtent - 80;
      setState(() => messages = next);
      if (follow) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
        });
      }
    } catch (error) {
      if (!silent && mounted) showMessage(context, errorText(error));
    }
  }

  void connect() {
    final session = ref.read(sessionProvider);
    final uri = _chatSocketUri(session);
    try {
      channel = WebSocketChannel.connect(uri);
      channel!.sink.add(jsonEncode({'action': 'join', 'courseId': widget.courseId}));
      channel!.stream.listen((_) => load(silent: true), onError: (_) {});
    } catch (_) {}
  }

  Future<void> send() async {
    final body = text.text.trim();
    if (body.isEmpty || sending) return;
    text.clear();
    setState(() => sending = true);
    try {
      await ref.read(apiProvider).sendMessage(widget.courseId, body);
      await load(silent: true);
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    channel?.sink.close();
    text.dispose();
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider).userId;
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: fairylandAppBar(context, title: widget.title),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: const Text(
              'Course comments are shared with everyone enrolled in this course.',
              style: TextStyle(color: Color(0xFF64748B)),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: messages.isEmpty
                ? const EmptyView(title: 'No comments yet', detail: 'Write the first comment for this course.')
                : ListView.builder(
                    controller: scroll,
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final message = messages[index];
                      final mine = message['senderId']?.toString() == me;
                      return Align(
                        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.72),
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                          decoration: BoxDecoration(
                            color: mine ? const Color(0xFFDCFCE7) : Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFE5E7EB)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                message['senderName']?.toString() ?? (mine ? 'You' : 'Member'),
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF0E6B56)),
                              ),
                              const SizedBox(height: 4),
                              Text(message['body']?.toString() ?? '', style: const TextStyle(height: 1.35)),
                              const SizedBox(height: 4),
                              Text(formatWhen(message['sentAt']), style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Material(
            color: Colors.white,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        controller: text,
                        hintText: 'Write a course comment',
                        chatStyle: true,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => send(),
                        fillColor: AppColors.fieldFill,
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(onPressed: sending ? null : send, icon: const Icon(Icons.send)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Uri _chatSocketUri(Session session) {
  final base = '${session.apiBase.replaceFirst(RegExp(r'^http'), 'ws')}/ws/chat';
  final token = session.accessToken;
  if (token == null || token.isEmpty) return Uri.parse(base);
  return Uri.parse('$base?access_token=${Uri.encodeQueryComponent(token)}');
}

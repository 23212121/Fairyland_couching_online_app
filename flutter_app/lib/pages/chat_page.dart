import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/io.dart';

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
  List<Map<String, dynamic>> messages = [];
  Timer? timer;
  IOWebSocketChannel? channel;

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
      if (mounted) setState(() => messages = next);
    } catch (error) {
      if (!silent && mounted) showMessage(context, errorText(error));
    }
  }

  void connect() {
    final session = ref.read(sessionProvider);
    final uri = Uri.parse('${session.apiBase.replaceFirst(RegExp(r'^http'), 'ws')}/ws/chat');
    try {
      channel = IOWebSocketChannel.connect(uri, headers: {'Authorization': 'Bearer ${session.accessToken}'});
      channel!.sink.add(jsonEncode({'action': 'join', 'courseId': widget.courseId}));
      channel!.stream.listen((_) => load(silent: true), onError: (_) {});
    } catch (_) {}
  }

  Future<void> send() async {
    final body = text.text.trim();
    if (body.isEmpty) return;
    text.clear();
    try {
      await ref.read(apiProvider).sendMessage(widget.courseId, body);
      await load(silent: true);
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    channel?.sink.close();
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: fairylandAppBar(context, title: widget.title),
      body: Column(
        children: [
          Expanded(
            child: messages.isEmpty
                ? const EmptyView(title: 'No messages yet')
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final message = messages[index];
                      return ListTile(
                        title: Text(message['senderName']?.toString() ?? ''),
                        subtitle: Text(message['body']?.toString() ?? ''),
                        trailing: Text(formatWhen(message['sentAt']), style: Theme.of(context).textTheme.labelSmall),
                      );
                    },
                  ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: AppTextField(
                      controller: text,
                      hintText: 'Message the course',
                      chatStyle: true,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => send(),
                      fillColor: AppColors.fieldFill,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(onPressed: send, icon: const Icon(Icons.send)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

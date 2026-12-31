import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../router_utils.dart';
import '../session.dart';
import '../widgets.dart';

const _green = Color(0xFF075E54);
const _send = Color(0xFF128C7E);
const _mine = Color(0xFFDCF8C6);
const _paper = Color(0xFFECE5DD);

class SupportDeskPage extends ConsumerWidget {
  const SupportDeskPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const _SupportInbox();
  }
}

class _SupportInbox extends ConsumerStatefulWidget {
  const _SupportInbox();

  @override
  ConsumerState<_SupportInbox> createState() => _SupportInboxState();
}

class _SupportInboxState extends ConsumerState<_SupportInbox> {
  List<Map<String, dynamic>> threads = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final rows = await ref.read(apiProvider).supportInbox();
      if (!mounted) return;
      setState(() {
        threads = rows;
        loading = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(sessionProvider).role;
    final student = !isAdmin(role) && role != 'TEACHER';
    final visible = <Map<String, dynamic>>[
      if (student && !threads.any((row) => row['direct'] != true)) {'userName': 'Support team', 'direct': false, 'lastMessage': 'Message the school'},
      ...threads,
    ];
    final body = loading
        ? const Center(child: CircularProgressIndicator())
        : error != null
            ? EmptyView(title: error!)
            : visible.isEmpty
                ? const EmptyView(title: 'No chats yet', detail: 'Open a student and choose Chat. The messages stay between you and that student.')
                : ListView.separated(
                      itemCount: visible.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final row = visible[index];
                        final name = row['userName']?.toString() ?? 'Student';
                        final direct = row['direct'] == true;
                        return ListTile(
                          leading: CircleAvatar(backgroundColor: _green, foregroundColor: Colors.white, child: Text(name.isEmpty ? '?' : name[0].toUpperCase())),
                          title: Text(name),
                          subtitle: Text(row['lastMessage']?.toString() ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
                          trailing: Text(_clock(row['sentAt']), style: Theme.of(context).textTheme.labelSmall),
                          onTap: () async {
                            await context.push('/menu/helpdesk/chat', extra: {
                              'userId': row['userId']?.toString(),
                              'name': name,
                              'direct': direct,
                            });
                            await load();
                          },
                        );
                      },
                    );
    if (inSchoolManageShell(context)) {
      return ColoredBox(
        color: Colors.white,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text(
                student ? 'Chats' : 'Student chats',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            Expanded(child: body),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: coachingAlignedAppBar(
        context,
        AppBar(
          automaticallyImplyLeading: false,
          leading: coachingAppBarLeading(context),
          backgroundColor: _green,
          foregroundColor: Colors.white,
          title: Text(student ? 'Chats' : 'Student chats'),
        ),
      ),
      body: body,
    );
  }
}

class SupportChatPage extends ConsumerStatefulWidget {
  const SupportChatPage({super.key, this.withUserId, this.title = 'Support team', this.direct = false});

  final String? withUserId;
  final String title;
  final bool direct;

  @override
  ConsumerState<SupportChatPage> createState() => _SupportChatPageState();
}

class _SupportChatPageState extends ConsumerState<SupportChatPage> {
  final text = TextEditingController();
  final scroll = ScrollController();
  List<Map<String, dynamic>> messages = [];
  Timer? timer;
  bool sending = false;

  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(seconds: 3), (_) => load(silent: true));
  }

  @override
  void dispose() {
    timer?.cancel();
    text.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> load({bool silent = false}) async {
    try {
      final rows = await ref.read(apiProvider).supportMessages(userId: widget.withUserId, direct: widget.direct);
      if (!mounted) return;
      final follow = !scroll.hasClients || scroll.position.pixels >= scroll.position.maxScrollExtent - 80;
      setState(() => messages = rows);
      if (follow) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
        });
      }
    } catch (err) {
      if (!silent && mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> send() async {
    final body = text.text.trim();
    if (body.isEmpty || sending) return;
    text.clear();
    setState(() => sending = true);
    try {
      await ref.read(apiProvider).sendSupport(
            body,
            userId: widget.withUserId,
            ownerName: widget.direct ? widget.title : null,
            direct: widget.direct,
          );
      await load(silent: true);
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider).userId;
    return Scaffold(
      backgroundColor: _paper,
      appBar: coachingAlignedAppBar(
        context,
        AppBar(
          automaticallyImplyLeading: false,
          leading: coachingAppBarLeading(context),
          backgroundColor: _green,
          foregroundColor: Colors.white,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.title),
              Text(widget.direct ? 'Direct chat' : 'We usually reply in a few minutes', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.normal)),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: messages.isEmpty
                ? const Center(child: Text('Say hello to the support team'))
                : ListView.builder(
                    controller: scroll,
                    padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final message = messages[index];
                      final mine = message['senderId']?.toString() == me;
                      return _Bubble(message: message, mine: mine);
                    },
                  ),
          ),
          Material(
            color: const Color(0xFFF0F0F0),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        controller: text,
                        hintText: 'Message',
                        chatStyle: true,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => send(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    CircleAvatar(
                      backgroundColor: _send,
                      child: IconButton(onPressed: sending ? null : send, icon: const Icon(Icons.send, color: Colors.white)),
                    ),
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

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.mine});

  final Map<String, dynamic> message;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final name = message['senderName']?.toString() ?? '';
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
        decoration: BoxDecoration(
          color: mine ? _mine : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(12),
            topRight: const Radius.circular(12),
            bottomLeft: Radius.circular(mine ? 12 : 2),
            bottomRight: Radius.circular(mine ? 2 : 12),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!mine) Text(name, style: const TextStyle(color: _green, fontWeight: FontWeight.w600, fontSize: 12)),
            Text(message['body']?.toString() ?? ''),
            Align(
              alignment: Alignment.centerRight,
              child: Text(_clock(message['sentAt']), style: TextStyle(color: Colors.black.withValues(alpha: 0.45), fontSize: 11)),
            ),
          ],
        ),
      ),
    );
  }
}

String _clock(dynamic value) {
  final parsed = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
  if (parsed == null) return '';
  final hour = parsed.hour % 12 == 0 ? 12 : parsed.hour % 12;
  final minute = parsed.minute.toString().padLeft(2, '0');
  return '$hour:$minute ${parsed.hour >= 12 ? 'PM' : 'AM'}';
}

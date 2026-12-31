import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../theme/student_coach_theme.dart';
import '../widgets.dart';

class TeacherStudentChatPage extends ConsumerStatefulWidget {
  const TeacherStudentChatPage({super.key});

  @override
  ConsumerState<TeacherStudentChatPage> createState() => _TeacherStudentChatPageState();
}

class _TeacherStudentChatPageState extends ConsumerState<TeacherStudentChatPage> {
  List<Map<String, dynamic>> people = [];
  bool loading = true;
  String? error;
  Timer? timer;
  WebSocketChannel? channel;

  bool get teacher => ref.read(sessionProvider).role == 'TEACHER';

  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(seconds: 3), (_) => load(silent: true));
    connect();
  }

  @override
  void dispose() {
    timer?.cancel();
    channel?.sink.close();
    super.dispose();
  }

  void connect() {
    final session = ref.read(sessionProvider);
    final uri = _chatSocketUri(session);
    try {
      channel = WebSocketChannel.connect(uri);
      channel!.sink.add(jsonEncode({'action': 'inbox'}));
      channel!.stream.listen((_) => load(silent: true), onError: (_) {});
    } catch (_) {}
  }

  Future<void> load({bool silent = false}) async {
    try {
      final rows = await ref.read(apiProvider).teacherChatRoster();
      if (!mounted) return;
      setState(() {
        people = rows;
        loading = false;
        error = null;
      });
    } catch (err) {
      if (!mounted) return;
      if (!silent) {
        setState(() {
          error = errorText(err);
          loading = false;
        });
      }
    }
  }

  int get unreadTotal => people.fold<int>(0, (sum, row) => sum + ((row['unreadCount'] as num?)?.toInt() ?? 0));

  @override
  Widget build(BuildContext context) {
    final heading = teacher ? 'Student chat' : 'Teacher chat';
    final detail = teacher
        ? 'Students enrolled in your assigned classes. Tap a profile to open that conversation.'
        : 'Message only your assigned teachers. Other students are not shown here.';
    if (loading && people.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: CoachLayout.pagePadding(context),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(heading, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              ),
              if (unreadTotal > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: const Color(0xFFDC2626), borderRadius: BorderRadius.circular(999)),
                  child: Text('$unreadTotal unread', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(detail, style: const TextStyle(color: Color(0xFF64748B))),
          const SizedBox(height: 16),
          if (error != null) Text(error!, style: const TextStyle(color: AppColors.error)),
          if (people.isEmpty)
            EmptyView(
              title: teacher ? 'No students yet' : 'No assigned teachers yet',
              detail: teacher
                  ? 'Students appear here after they join a course assigned to you.'
                  : 'Teachers appear here after you join their course.',
            )
          else
            TeacherChatPeopleGrid(
              people: people,
              onOpen: (row) async {
                await context.push('/teacher-chat/thread', extra: {
                  'userId': row['userId']?.toString(),
                  'name': row['fullName']?.toString() ?? 'Chat',
                });
                await load(silent: true);
              },
            ),
        ],
      ),
    );
  }
}

class TeacherChatPeopleGrid extends ConsumerWidget {
  const TeacherChatPeopleGrid({super.key, required this.people, required this.onOpen});

  final List<Map<String, dynamic>> people;
  final ValueChanged<Map<String, dynamic>> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = CoachLayout.widthOf(context);
    if (CoachLayout.isPhone(context)) {
      return Column(
        children: [
          for (final row in people) ...[
            _PersonTile(row: row, compact: true, onOpen: () => onOpen(row)),
            const SizedBox(height: 8),
          ],
        ],
      );
    }
    final columns = width >= 1400
        ? 6
        : width >= 1100
            ? 5
            : width >= 800
                ? 4
                : 3;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: people.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: width >= 1100 ? 0.92 : 0.86,
      ),
      itemBuilder: (context, index) {
        final row = people[index];
        return _PersonTile(row: row, compact: false, onOpen: () => onOpen(row));
      },
    );
  }
}

class _PersonTile extends ConsumerWidget {
  const _PersonTile({required this.row, required this.compact, required this.onOpen});

  final Map<String, dynamic> row;
  final bool compact;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = row['fullName']?.toString() ?? 'Member';
    final unread = (row['unreadCount'] as num?)?.toInt() ?? 0;
    final photo = ChatPersonAvatar(userId: row['userId']?.toString() ?? '', name: name, hasPhoto: row['hasPhoto'] == true, radius: compact ? 22 : 32);
    final badge = unread > 0
        ? Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: const Color(0xFFDC2626),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
          )
        : null;
    if (compact) {
      return Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: ListTile(
          onTap: onOpen,
          leading: Stack(clipBehavior: Clip.none, children: [photo, if (badge != null) Positioned(right: -1, top: -1, child: badge)]),
          title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(
            unread > 0 ? '$unread unread message${unread == 1 ? '' : 's'}' : (row['lastMessage']?.toString() ?? 'Tap to chat'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: unread > 0
              ? CircleAvatar(radius: 12, backgroundColor: const Color(0xFFDC2626), child: Text('$unread', style: const TextStyle(color: Colors.white, fontSize: 11)))
              : const Icon(Icons.chevron_right),
        ),
      );
    }
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  photo,
                  if (badge != null) Positioned(right: -2, top: -2, child: badge),
                ],
              ),
              const SizedBox(height: 10),
              Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                unread > 0 ? '$unread unread' : 'Open chat',
                style: TextStyle(color: unread > 0 ? const Color(0xFFDC2626) : const Color(0xFF64748B), fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ChatPersonAvatar extends ConsumerWidget {
  const ChatPersonAvatar({super.key, required this.userId, required this.name, required this.hasPhoto, this.radius = 24});

  final String userId;
  final String name;
  final bool hasPhoto;
  final double radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    if (!hasPhoto || userId.isEmpty || session.accessToken == null) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: StudentCoachColors.header.withValues(alpha: 0.12),
        child: Text(initial, style: TextStyle(color: StudentCoachColors.header, fontWeight: FontWeight.w800, fontSize: radius * 0.7)),
      );
    }
    return CircleAvatar(
      radius: radius,
      backgroundColor: StudentCoachColors.header.withValues(alpha: 0.12),
      backgroundImage: NetworkImage(
        '${session.apiBase}/api/portal/chat-photo/$userId',
        headers: {'Authorization': 'Bearer ${session.accessToken}'},
      ),
      onBackgroundImageError: (_, __) {},
      child: null,
    );
  }
}

class TeacherStudentChatThreadPage extends ConsumerStatefulWidget {
  const TeacherStudentChatThreadPage({super.key, required this.withUserId, required this.title});

  final String withUserId;
  final String title;

  @override
  ConsumerState<TeacherStudentChatThreadPage> createState() => _TeacherStudentChatThreadPageState();
}

class _TeacherStudentChatThreadPageState extends ConsumerState<TeacherStudentChatThreadPage> {
  final text = TextEditingController();
  final scroll = ScrollController();
  List<Map<String, dynamic>> messages = [];
  Timer? timer;
  WebSocketChannel? channel;
  bool sending = false;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(seconds: 3), (_) => load(silent: true));
    connect();
  }

  @override
  void dispose() {
    timer?.cancel();
    channel?.sink.close();
    text.dispose();
    scroll.dispose();
    super.dispose();
  }

  void connect() {
    final session = ref.read(sessionProvider);
    final uri = _chatSocketUri(session);
    try {
      channel = WebSocketChannel.connect(uri);
      channel!.sink.add(jsonEncode({'action': 'inbox'}));
      channel!.stream.listen((_) => load(silent: true), onError: (_) {});
    } catch (_) {}
  }

  Future<void> load({bool silent = false}) async {
    try {
      final rows = await ref.read(apiProvider).teacherChatMessages(widget.withUserId);
      if (!mounted) return;
      final follow = !scroll.hasClients || scroll.position.pixels >= scroll.position.maxScrollExtent - 80;
      setState(() {
        messages = rows;
        error = null;
      });
      if (follow) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
        });
      }
    } catch (err) {
      if (!silent && mounted) setState(() => error = errorText(err));
    }
  }

  Future<void> send() async {
    final body = text.text.trim();
    if (body.isEmpty || sending) return;
    text.clear();
    setState(() => sending = true);
    try {
      await ref.read(apiProvider).sendTeacherChat(widget.withUserId, body);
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
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: StudentCoachColors.header,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          if (error != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(error!, style: const TextStyle(color: AppColors.error)),
            ),
          Expanded(
            child: messages.isEmpty
                ? const Center(child: Text('No messages yet. Write the first message.'))
                : ListView.builder(
                    controller: scroll,
                    padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final message = messages[index];
                      final mine = message['senderId']?.toString() == me;
                      return Align(
                        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                          constraints: BoxConstraints(maxWidth: CoachLayout.widthOf(context) * 0.78),
                          decoration: BoxDecoration(
                            color: mine ? const Color(0xFFDCF8C6) : Colors.white,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(message['body']?.toString() ?? ''),
                              const SizedBox(height: 4),
                              Text(formatWhen(message['sentAt']), style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: text,
                      minLines: 1,
                      maxLines: 4,
                      decoration: const InputDecoration(hintText: 'Write a message', filled: true, fillColor: Colors.white),
                      onSubmitted: (_) => send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: sending ? null : send,
                    icon: const Icon(Icons.send),
                  ),
                ],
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

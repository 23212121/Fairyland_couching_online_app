import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../widgets.dart';

/// Read-only chat saved with one completed live class.
class LiveClassChatPage extends ConsumerStatefulWidget {
  const LiveClassChatPage({super.key, required this.classId, required this.title});

  final String classId;
  final String title;

  @override
  ConsumerState<LiveClassChatPage> createState() => _LiveClassChatPageState();
}

class _LiveClassChatPageState extends ConsumerState<LiveClassChatPage> {
  Map<String, dynamic>? card;
  List<Map<String, dynamic>> messages = [];
  bool loading = true;
  String? error;

  bool get staff {
    final role = ref.read(sessionProvider).role;
    return role == 'TEACHER' || isAdmin(role);
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      final nextCard = await api.liveClassCard(widget.classId);
      final rows = staff ? await api.liveClassMessages(widget.classId) : await api.liveClassMyMessages(widget.classId);
      if (!mounted) return;
      setState(() {
        card = nextCard;
        messages = rows;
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
    final detail = card ?? const <String, dynamic>{};
    final course = detail['courseTitle']?.toString() ?? '';
    final subject = detail['subjectName']?.toString() ?? '';
    final teacher = detail['teacherName']?.toString() ?? '';
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: fairylandAppBar(context, title: 'Class chat'),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: error!)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      color: Colors.white,
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
                          const SizedBox(height: 6),
                          Text(
                            [
                              if (course.isNotEmpty) course,
                              if (subject.isNotEmpty) subject,
                              if (teacher.isNotEmpty) teacher,
                              if (detail['startAt'] != null) formatWhen(detail['startAt']),
                            ].join(' · '),
                            style: const TextStyle(color: Color(0xFF64748B)),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            staff
                                ? 'This chat belongs to this class only. Student comments stay private to each student.'
                                : 'This chat belongs to this class only. Only you and your teacher can see it.',
                            style: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: messages.isEmpty
                          ? const EmptyView(title: 'No chat in this class', detail: 'Comments sent during the live class appear here.')
                          : ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: messages.length,
                              itemBuilder: (_, i) {
                                final row = messages[i];
                                final teacherMsg = row['senderType'] == 'TEACHER';
                                return Align(
                                  alignment: teacherMsg ? Alignment.centerLeft : Alignment.centerRight,
                                  child: Container(
                                    constraints: const BoxConstraints(maxWidth: 520),
                                    margin: const EdgeInsets.only(bottom: 10),
                                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                                    decoration: BoxDecoration(
                                      color: teacherMsg ? const Color(0xFFE0F2FE) : const Color(0xFFECFDF5),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          teacherMsg ? 'Teacher' : (row['studentName']?.toString() ?? 'Student'),
                                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF334155)),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(row['body']?.toString() ?? '', style: const TextStyle(height: 1.35)),
                                        const SizedBox(height: 4),
                                        Text(formatWhen(row['createdAt']), style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
    );
  }
}

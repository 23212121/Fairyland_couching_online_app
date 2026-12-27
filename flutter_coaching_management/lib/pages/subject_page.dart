import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../downloads.dart';
import '../format.dart';
import '../session.dart';
import '../widgets.dart';

class SubjectPage extends ConsumerStatefulWidget {
  const SubjectPage({super.key, required this.id});
  final String id;

  @override
  ConsumerState<SubjectPage> createState() => _SubjectPageState();
}

class _SubjectPageState extends ConsumerState<SubjectPage> {
  Map<String, dynamic>? subject;
  List<Map<String, dynamic>> classes = [];
  List<Map<String, dynamic>> recordings = [];
  List<Map<String, dynamic>> quizzes = [];
  String? error;
  bool loading = true;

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
      final loaded = await api.subject(widget.id);
      final locked = loaded['locked'] == true;
      final subjectId = loaded['id'].toString();
      final results = locked
          ? <List<Map<String, dynamic>>>[[], [], []]
          : await Future.wait([
              api.classes(subjectId),
              api.recordings(subjectId),
              api.quizzes(subjectId),
            ]);
      if (!mounted) return;
      setState(() {
        subject = loaded;
        classes = results[0];
        recordings = results[1];
        quizzes = results[2];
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

  Future<void> upload(bool recording) async {
    final picked = await FilePicker.platform.pickFiles(withData: kIsWeb);
    final file = picked?.files.single;
    if (file == null) return;
    if (kIsWeb && file.bytes == null) {
      if (mounted) showMessage(context, 'Could not read this file in the browser. Try a smaller video or use MP4.');
      return;
    }
    final path = kIsWeb ? '' : (file.path ?? '');
    if (!kIsWeb && path.isEmpty) return;
    final title = TextEditingController(text: file.name);
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(recording ? 'Class recording' : 'Subject material'),
        content: AppTextField(label: 'Title', controller: title, prefixIconData: Icons.title),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Upload')),
        ],
      ),
    );
    if (saved != true) return;
    try {
      final api = ref.read(apiProvider);
      if (recording) {
        await api.uploadRecording(
          widget.id,
          title.text.trim(),
          path,
          bytes: kIsWeb ? file.bytes : null,
          filename: file.name,
        );
      } else {
        await api.uploadMaterial(
          widget.id,
          title.text.trim(),
          path,
          bytes: kIsWeb ? file.bytes : null,
          filename: file.name,
        );
      }
      await load();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> schedule() async {
    final title = TextEditingController();
    var start = DateTime.now().add(const Duration(hours: 1));
    var end = start.add(const Duration(hours: 1));
    final admin = isAdmin(ref.read(sessionProvider).role);
    var teachers = <Map<String, dynamic>>[];
    String? teacherId;
    if (admin) {
      try {
        teachers = await ref.read(apiProvider).users(role: 'TEACHER');
      } catch (err) {
        if (mounted) showMessage(context, errorText(err));
        return;
      }
      if (!mounted) return;
      if (teachers.isEmpty) {
        showMessage(context, 'Create a teacher account before scheduling');
        return;
      }
      teacherId = teachers.first['id']?.toString();
    }
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Schedule live class'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTextField(label: 'Title', controller: title, prefixIconData: Icons.title),
              if (admin) ...[
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: teacherId,
                  decoration: const InputDecoration(labelText: 'Teacher'),
                  items: [
                    for (final teacher in teachers)
                      DropdownMenuItem(
                        value: teacher['id']?.toString(),
                        child: Text(teacher['fullName']?.toString() ?? teacher['email']?.toString() ?? 'Teacher'),
                      ),
                  ],
                  onChanged: (value) => setLocal(() => teacherId = value),
                ),
              ],
              ListTile(title: const Text('Starts'), subtitle: Text(formatWhen(start.toUtc().toIso8601String())), onTap: () async {
                final picked = await _pick(context, start);
                if (picked != null) setLocal(() => start = picked);
              }),
              ListTile(title: const Text('Ends'), subtitle: Text(formatWhen(end.toUtc().toIso8601String())), onTap: () async {
                final picked = await _pick(context, end);
                if (picked != null) setLocal(() => end = picked);
              }),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Schedule')),
          ],
        ),
      ),
    );
    if (saved != true || title.text.trim().isEmpty) return;
    if (admin && (teacherId == null || teacherId!.isEmpty)) {
      if (mounted) showMessage(context, 'Choose the teacher who will host this class');
      return;
    }
    try {
      await ref.read(apiProvider).scheduleClass({
        'subjectId': widget.id,
        'title': title.text.trim(),
        'startAt': start.toUtc().toIso8601String(),
        'endAt': end.toUtc().toIso8601String(),
        if (admin && teacherId != null) 'teacherId': teacherId,
      });
      await load();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> saveRecording(Map<String, dynamic> recording) async {
    try {
      final file = await DownloadLibrary.targetFile(recording['fileName']?.toString() ?? 'class.mp4');
      await ref.read(apiProvider).download('/api/recordings/${recording['id']}/file', file.path);
      await DownloadLibrary.remember(SavedClass(
        recordingId: recording['id'].toString(),
        title: recording['title']?.toString() ?? 'Class',
        filePath: file.path,
        savedAt: DateTime.now().toIso8601String(),
      ));
      if (mounted) showMessage(context, 'Saved to Downloads');
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(sessionProvider).role;
    final canManage = isAdmin(role) || role == 'TEACHER';
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (error != null) return Scaffold(appBar: fairylandAppBar(context, title: 'Subject'), body: EmptyView(title: error!));
    final locked = subject?['locked'] == true;
    return Scaffold(
      appBar: fairylandAppBar(context, title: subject?['title']?.toString() ?? 'Subject'),
      body: RefreshIndicator(
        onRefresh: load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(subject?['description']?.toString() ?? ''),
            if (locked)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text('Buy this course to open files, videos, live classes, and quizzes.'),
              )
            else ...[
            const SectionLabel('Files and videos'),
            TextButton.icon(
              onPressed: () => context.push('/subject/${widget.id}/files'),
              icon: const Icon(Icons.folder_open),
              label: const Text('Open folders'),
            ),
            const SectionLabel('Live classes'),
            if (canManage) TextButton.icon(onPressed: schedule, icon: const Icon(Icons.video_call_outlined), label: const Text('Schedule class')),
            for (final item in classes)
              ListTile(
                title: Text(item['title']?.toString() ?? 'Class'),
                subtitle: Text('${formatWhen(item['startAt'])} – ${formatWhen(item['endAt'])}'),
                trailing: const Icon(Icons.play_circle_outline),
                onTap: () => context.push('/live/${item['id']}', extra: item['title']?.toString()),
              ),
            const SectionLabel('Recorded classes'),
            if (canManage) TextButton.icon(onPressed: () => upload(true), icon: const Icon(Icons.video_file_outlined), label: const Text('Upload recording')),
            for (final item in recordings)
              ListTile(
                title: Text(item['title']?.toString() ?? 'Recording'),
                subtitle: Text(item['fileName']?.toString() ?? ''),
                trailing: IconButton(icon: const Icon(Icons.download_outlined), onPressed: () => saveRecording(item)),
              ),
            const SectionLabel('Quizzes'),
            if (canManage)
              TextButton.icon(
                onPressed: () async {
                  await context.push('/quiz-form?subjectId=${widget.id}');
                  await load();
                },
                icon: const Icon(Icons.quiz_outlined),
                label: const Text('Create quiz'),
              ),
            for (final item in quizzes)
              ListTile(
                title: Text(item['title']?.toString() ?? 'Quiz'),
                subtitle: Text('${formatWhen(item['openAt'])} – ${formatWhen(item['closeAt'])}'),
                trailing: Text(item['attemptStatus']?.toString() ?? ''),
                onTap: () async {
                  if (role == 'STUDENT') {
                    await context.push('/quiz/${item['id']}');
                  } else {
                    await context.push('/quiz/${item['id']}/results');
                  }
                  await load();
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Future<DateTime?> _pick(BuildContext context, DateTime current) async {
  final date = await showDatePicker(context: context, firstDate: DateTime(2024), lastDate: DateTime(2100), initialDate: current);
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(current));
  if (time == null) return null;
  return DateTime(date.year, date.month, date.day, time.hour, time.minute);
}

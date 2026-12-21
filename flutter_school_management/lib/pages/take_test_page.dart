import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../format.dart';
import '../widgets.dart';
import 'question_paper.dart';

class TakeTestPage extends ConsumerStatefulWidget {
  const TakeTestPage({super.key, required this.id});
  final String id;

  @override
  ConsumerState<TakeTestPage> createState() => _TakeTestPageState();
}

class _TakeTestPageState extends ConsumerState<TakeTestPage> {
  Map<String, dynamic>? preview;
  Map<String, dynamic>? session;
  final answers = <String, String>{};
  final texts = <String, TextEditingController>{};
  Timer? ticker;
  Timer? saver;
  DateTime? expires;
  bool loading = true;
  bool submitting = false;
  String? error;

  @override
  void initState() {
    super.initState();
    loadPreview();
  }

  @override
  void dispose() {
    ticker?.cancel();
    saver?.cancel();
    for (final controller in texts.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> loadPreview() async {
    try {
      final loaded = await ref.read(apiProvider).test(widget.id);
      if (!mounted) return;
      setState(() {
        preview = loaded;
        loading = false;
      });
      final status = loaded['myStatus']?.toString();
      if (status != 'SUBMITTED' && status != 'EVALUATED') await begin();
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        loading = false;
      });
    }
  }

  Future<void> begin() async {
    setState(() => loading = true);
    try {
      final started = await ref.read(apiProvider).startTest(widget.id);
      final prefs = await SharedPreferences.getInstance();
      final local = prefs.getString('test_answers_${started['studentTestId']}');
      if (!mounted) return;
      answers.clear();
      for (final row in (started['answers'] as List? ?? [])) {
        final item = Map<String, dynamic>.from(row as Map);
        final value = item['answer']?.toString();
        if (value != null && value.isNotEmpty) answers[item['questionId'].toString()] = value;
      }
      if (local != null) {
        final saved = Map<String, dynamic>.from(jsonDecode(local) as Map);
        saved.forEach((key, value) {
          answers.putIfAbsent(key, () => value.toString());
        });
      }
      for (final question in questionsOf(started)) {
        if (question['answerType'] == 'TEXTAREA') {
          texts.putIfAbsent(question['id'].toString(), () => TextEditingController(text: answers[question['id'].toString()] ?? ''));
        }
      }
      expires = DateTime.tryParse(started['expiresAt']?.toString() ?? '')?.toLocal();
      ticker?.cancel();
      ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || expires == null) return;
        setState(() {});
        if (!expires!.isAfter(DateTime.now())) submit(force: true);
      });
      setState(() {
        session = started;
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

  List<Map<String, dynamic>> questionsOf(Map<String, dynamic> body) {
    final test = body['test'] is Map ? body['test'] as Map : body;
    return (test['questions'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  void scheduleSave() {
    saver?.cancel();
    saver = Timer(const Duration(milliseconds: 800), saveNow);
  }

  Future<void> saveNow() async {
    final id = session?['studentTestId']?.toString();
    if (id == null) return;
    final payload = [
      for (final entry in answers.entries) {'questionId': entry.key, 'answer': entry.value},
    ];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('test_answers_$id', jsonEncode(answers));
    try {
      await ref.read(apiProvider).saveTestAnswers(widget.id, payload);
    } catch (err) {
      if (mounted && errorText(err).contains('Time is up')) submit(force: true);
    }
  }

  String remaining() {
    if (expires == null) return '';
    final left = expires!.difference(DateTime.now());
    if (left.isNegative) return '00:00';
    final minutes = left.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = left.inSeconds.remainder(60).toString().padLeft(2, '0');
    final hours = left.inHours;
    return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
  }

  Future<void> submit({bool force = false}) async {
    if (submitting) return;
    if (!force) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Submit test'),
          content: const Text('Are you sure you want to submit the test? You will not be able to modify your answers after submission.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep working')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Submit')),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() => submitting = true);
    saver?.cancel();
    ticker?.cancel();
    try {
      await saveNow();
      final result = await ref.read(apiProvider).submitTest(widget.id);
      if (!mounted) return;
      context.pushReplacement('/tests/${widget.id}/results', extra: result);
    } catch (err) {
      if (!mounted) return;
      setState(() => submitting = false);
      showMessage(context, errorText(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (error != null) return Scaffold(appBar: fairylandAppBar(context, title: 'Test'), body: EmptyView(title: error!));
    if (session == null) {
      final test = preview ?? {};
      return Scaffold(
        appBar: fairylandAppBar(context, title: test['name']?.toString() ?? 'Test'),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if ((test['description']?.toString() ?? '').isNotEmpty) Text(test['description'].toString()),
            const SizedBox(height: 12),
            Text(test['className']?.toString() ?? ''),
            Text('${test['questionCount']} questions'),
            const SizedBox(height: 16),
            QuestionPaper(questions: (test['questions'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList()),
            Text('Total marks ${test['totalMarks']}'),
            Text('Duration ${test['durationMinutes']} minutes'),
            Text('${formatWhen(test['startAt'])} to ${formatWhen(test['endAt'])}'),
            const SizedBox(height: 16),
            FilledButton(onPressed: begin, child: const Text('Start test')),
          ],
        ),
      );
    }
    final questions = questionsOf(session!);
    return Scaffold(
      appBar: fairylandAppBar(
        context,
        title: session!['test']?['name']?.toString() ?? 'Test',
        actions: [Center(child: Padding(padding: const EdgeInsets.only(right: 16), child: Text('Time remaining $remaining()')))],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (var index = 0; index < questions.length; index++) ...[
            Text('${index + 1}. ${questions[index]['text'] ?? ''}', style: Theme.of(context).textTheme.titleMedium),
            Text('${questions[index]['marks']} marks · ${_label(questions[index]['answerType']?.toString())}'),
            const SizedBox(height: 8),
            _answer(questions[index]),
            const SizedBox(height: 20),
          ],
          FilledButton(onPressed: submitting ? null : () => submit(), child: Text(submitting ? 'Submitting...' : 'Submit test')),
        ],
      ),
    );
  }

  String _label(String? type) {
    switch (type) {
      case 'CHECKBOX':
        return 'Choose every correct option';
      case 'TEXTAREA':
        return 'Write your answer';
      case 'DROPDOWN':
        return 'Choose one';
      default:
        return 'Choose one';
    }
  }

  Widget _answer(Map<String, dynamic> question) {
    final id = question['id'].toString();
    final options = (question['options'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final type = question['answerType']?.toString();
    if (type == 'TEXTAREA') {
      return AppTextField(
        label: 'Your answer',
        controller: texts[id],
        maxLines: 6,
        minLines: 2,
        prefixIconData: Icons.edit_note_outlined,
        onChanged: (value) {
          answers[id] = value;
          scheduleSave();
        },
      );
    }
    if (type == 'CHECKBOX') {
      final selected = (answers[id] ?? '').split('\n').where((item) => item.isNotEmpty).toSet();
      return Column(
        children: [
          for (final option in options)
            CheckboxListTile(
              value: selected.contains(option['id'].toString()),
              title: Text(option['value']?.toString() ?? ''),
              onChanged: (checked) {
                final next = {...selected};
                if (checked == true) {
                  next.add(option['id'].toString());
                } else {
                  next.remove(option['id'].toString());
                }
                setState(() => answers[id] = next.join('\n'));
                scheduleSave();
              },
            ),
        ],
      );
    }
    if (type == 'DROPDOWN') {
      return AppDropdownField<String>(
        label: 'Select your answer',
        value: options.any((option) => option['id'].toString() == answers[id]) ? answers[id] : null,
        prefixIconData: Icons.arrow_drop_down_circle_outlined,
        items: [for (final option in options) DropdownMenuItem(value: option['id'].toString(), child: Text(option['value']?.toString() ?? ''))],
        onChanged: (value) {
          setState(() => answers[id] = value ?? '');
          scheduleSave();
        },
      );
    }
    return RadioGroup<String>(
      groupValue: answers[id],
      onChanged: (value) {
        setState(() => answers[id] = value ?? '');
        scheduleSave();
      },
      child: Column(
        children: [
          for (final option in options)
            RadioListTile<String>(
              value: option['id'].toString(),
              title: Text(option['value']?.toString() ?? ''),
            ),
        ],
      ),
    );
  }
}

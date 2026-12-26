import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../widgets.dart';

class TakeQuizPage extends ConsumerStatefulWidget {
  const TakeQuizPage({super.key, required this.id});
  final String id;

  @override
  ConsumerState<TakeQuizPage> createState() => _TakeQuizPageState();
}

class _TakeQuizPageState extends ConsumerState<TakeQuizPage> {
  Map<String, dynamic>? quiz;
  final answers = <String, String>{};
  String? error;
  bool loading = true;
  bool submitting = false;
  Timer? ticker;
  DateTime? expires;

  @override
  void initState() {
    super.initState();
    start();
  }

  @override
  void dispose() {
    ticker?.cancel();
    super.dispose();
  }

  void _armTimer(Map<String, dynamic> loaded) {
    ticker?.cancel();
    if (loaded['attemptStatus'] == 'SUBMITTED') {
      expires = null;
      return;
    }
    final minutes = (loaded['timeLimitMinutes'] as num?)?.toInt() ?? 15;
    expires = DateTime.now().add(Duration(minutes: minutes));
    ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || expires == null) return;
      setState(() {});
      if (!expires!.isAfter(DateTime.now())) {
        submit(force: true);
      }
    });
  }

  String get _clock {
    if (expires == null) return '';
    final left = expires!.difference(DateTime.now());
    if (left.isNegative) return '0:00';
    final minutes = left.inMinutes;
    final seconds = left.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Future<void> start() async {
    final api = ref.read(apiProvider);
    try {
      final loaded = await api.startQuiz(widget.id);
      if (!mounted) return;
      _armTimer(loaded);
      setState(() {
        quiz = loaded;
        loading = false;
      });
    } catch (err) {
      try {
        final loaded = await api.quiz(widget.id);
        if (!mounted) return;
        setState(() {
          quiz = loaded;
          loading = false;
          error = loaded['attemptStatus'] == 'SUBMITTED' || (loaded['questions'] as List? ?? []).isNotEmpty
              ? null
              : errorText(err);
        });
      } catch (_) {
        if (!mounted) return;
        setState(() {
          error = errorText(err);
          loading = false;
        });
      }
    }
  }

  Future<void> submit({bool force = false}) async {
    if (submitting) return;
    final questions = (quiz?['questions'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    if (!force && answers.length < questions.length) {
      showMessage(context, 'Answer every question, then submit.');
      return;
    }
    final payload = [
      for (final question in questions)
        if (answers[question['id'].toString()] != null)
          {'questionId': question['id'].toString(), 'optionId': answers[question['id'].toString()]!},
    ];
    setState(() => submitting = true);
    try {
      final result = await ref.read(apiProvider).submitQuiz(widget.id, payload);
      ticker?.cancel();
      if (!mounted) return;
      showMessage(context, 'Score ${result['score']} / ${result['total']}');
      setState(() {
        quiz = result;
        submitting = false;
        expires = null;
      });
    } catch (err) {
      if (mounted) {
        setState(() => submitting = false);
        showMessage(context, errorText(err));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (error != null) return Scaffold(appBar: fairylandAppBar(context, title: 'Quiz'), body: EmptyView(title: error!));
    final questions = (quiz?['questions'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final submitted = quiz?['attemptStatus'] == 'SUBMITTED';
    return Scaffold(
      appBar: fairylandAppBar(
        context,
        title: quiz?['title']?.toString() ?? 'Quiz',
        actions: [
          if (!submitted && expires != null)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Text(_clock, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            [
              quiz?['subjectTitle'] ?? quiz?['courseTitle'] ?? '',
              '${quiz?['timeLimitMinutes']} minutes',
              '${formatWhen(quiz?['openAt'])} to ${formatWhen(quiz?['closeAt'])}',
            ].where((part) => part.toString().trim().isNotEmpty).join(' · '),
          ),
          if (submitted)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text('Score ${quiz?['score']} / ${quiz?['total']}', style: Theme.of(context).textTheme.titleLarge),
            ),
          if (questions.isEmpty && !submitted)
            const Padding(
              padding: EdgeInsets.only(top: 24),
              child: Text('This quiz has no questions yet.'),
            ),
          for (var i = 0; i < questions.length; i++) ...[
            const SizedBox(height: 16),
            Text('${i + 1}. ${questions[i]['prompt'] ?? ''}', style: Theme.of(context).textTheme.titleMedium),
            for (final option in (questions[i]['options'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)))
              RadioListTile<String>(
                value: option['id'].toString(),
                groupValue: answers[questions[i]['id'].toString()],
                onChanged: submitted ? null : (value) => setState(() => answers[questions[i]['id'].toString()] = value!),
                title: Text(option['text']?.toString() ?? ''),
              ),
          ],
          if (!submitted && questions.isNotEmpty) ...[
            const SizedBox(height: 16),
            FilledButton(
              onPressed: submitting ? null : () => submit(),
              child: Text(submitting ? 'Submitting...' : 'Submit quiz'),
            ),
          ],
        ],
      ),
    );
  }
}

class QuizFormPage extends ConsumerStatefulWidget {
  const QuizFormPage({super.key, required this.subjectId});
  final String subjectId;

  @override
  ConsumerState<QuizFormPage> createState() => _QuizFormPageState();
}

class _QuizFormPageState extends ConsumerState<QuizFormPage> {
  final title = TextEditingController();
  final minutes = TextEditingController(text: '20');
  DateTime open = DateTime.now();
  DateTime close = DateTime.now().add(const Duration(days: 7));
  final questions = <_DraftQuestion>[_DraftQuestion()];

  Future<void> save() async {
    try {
      await ref.read(apiProvider).createQuiz({
        'subjectId': widget.subjectId,
        'title': title.text.trim(),
        'timeLimitMinutes': int.parse(minutes.text.trim()),
        'openAt': open.toUtc().toIso8601String(),
        'closeAt': close.toUtc().toIso8601String(),
        'questions': [
          for (final question in questions)
            {
              'prompt': question.prompt.text.trim(),
              'options': [
                for (var i = 0; i < question.options.length; i++)
                  {'text': question.options[i].text.trim(), 'correct': i == question.correct},
              ],
            },
        ],
      });
      if (mounted) context.pop();
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: fairylandAppBar(context, title: 'New quiz'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppTextField(label: 'Title', controller: title, prefixIconData: Icons.quiz_outlined),
          const AppFormFieldGap(),
          AppTextField(label: 'Minutes', controller: minutes, keyboardType: TextInputType.number, prefixIconData: Icons.timer_outlined),
          ListTile(title: const Text('Opens'), subtitle: Text(formatWhen(open.toUtc().toIso8601String())), onTap: () async {
            final picked = await _pick(context, open);
            if (picked != null) setState(() => open = picked);
          }),
          ListTile(title: const Text('Closes'), subtitle: Text(formatWhen(close.toUtc().toIso8601String())), onTap: () async {
            final picked = await _pick(context, close);
            if (picked != null) setState(() => close = picked);
          }),
          for (var q = 0; q < questions.length; q++) ...[
            const SectionLabel('Question'),
            AppTextField(label: 'Prompt', controller: questions[q].prompt, prefixIconData: Icons.help_outline),
            for (var o = 0; o < questions[q].options.length; o++)
              RadioListTile<int>(
                value: o,
                groupValue: questions[q].correct,
                onChanged: (value) => setState(() => questions[q].correct = value ?? 0),
                title: AppTextField(label: 'Option ${o + 1}', controller: questions[q].options[o], compact: true),
              ),
            TextButton(onPressed: () => setState(() => questions[q].options.add(TextEditingController())), child: const Text('Add option')),
          ],
          TextButton(onPressed: () => setState(() => questions.add(_DraftQuestion())), child: const Text('Add question')),
          const SizedBox(height: 12),
          FilledButton(onPressed: save, child: const Text('Publish quiz')),
        ],
      ),
    );
  }
}

class _DraftQuestion {
  final prompt = TextEditingController();
  final options = [TextEditingController(), TextEditingController()];
  int correct = 0;
}

class QuizResultsPage extends ConsumerWidget {
  const QuizResultsPage({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: fairylandAppBar(context, title: 'Quiz results'),
      body: FutureBuilder(
        future: ref.read(apiProvider).quizResults(id),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return snapshot.hasError ? EmptyView(title: errorText(snapshot.error!)) : const Center(child: CircularProgressIndicator());
          }
          final rows = snapshot.data!;
          if (rows.isEmpty) return const EmptyView(title: 'No submissions yet');
          return ListView(
            children: [
              for (final row in rows)
                ListTile(
                  title: Text(row['studentName']?.toString() ?? 'Student'),
                  subtitle: Text(formatWhen(row['submittedAt'])),
                  trailing: Text('${row['score']} / ${row['total']}'),
                ),
            ],
          );
        },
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

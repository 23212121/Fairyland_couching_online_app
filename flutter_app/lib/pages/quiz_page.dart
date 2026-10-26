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

  @override
  void initState() {
    super.initState();
    start();
  }

  Future<void> start() async {
    try {
      final loaded = await ref.read(apiProvider).startQuiz(widget.id);
      if (!mounted) return;
      setState(() {
        quiz = loaded;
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

  Future<void> submit() async {
    final questions = (quiz?['questions'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final payload = [
      for (final question in questions)
        if (answers[question['id'].toString()] != null)
          {'questionId': question['id'].toString(), 'optionId': answers[question['id'].toString()]!},
    ];
    try {
      final result = await ref.read(apiProvider).submitQuiz(widget.id, payload);
      if (!mounted) return;
      showMessage(context, 'Score ${result['score']} / ${result['total']}');
      setState(() => quiz = result);
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (error != null) return Scaffold(appBar: fairylandAppBar(context, title: 'Quiz'), body: EmptyView(title: error!));
    final questions = (quiz?['questions'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final submitted = quiz?['attemptStatus'] == 'SUBMITTED';
    return Scaffold(
      appBar: fairylandAppBar(context, title: quiz?['title']?.toString() ?? 'Quiz'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('${quiz?['timeLimitMinutes']} minutes · ${formatWhen(quiz?['openAt'])} to ${formatWhen(quiz?['closeAt'])}'),
          if (submitted) Text('Score ${quiz?['score']} / ${quiz?['total']}', style: Theme.of(context).textTheme.titleLarge),
          for (final question in questions) ...[
            const SizedBox(height: 16),
            Text(question['prompt']?.toString() ?? ''),
            for (final option in (question['options'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)))
              RadioListTile<String>(
                value: option['id'].toString(),
                groupValue: answers[question['id'].toString()],
                onChanged: submitted ? null : (value) => setState(() => answers[question['id'].toString()] = value!),
                title: Text(option['text']?.toString() ?? ''),
              ),
          ],
          if (!submitted) ...[
            const SizedBox(height: 16),
            FilledButton(onPressed: submit, child: const Text('Submit quiz')),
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

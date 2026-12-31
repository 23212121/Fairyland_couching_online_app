import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../widgets.dart';

class TestResultsPage extends ConsumerStatefulWidget {
  const TestResultsPage({super.key, required this.id, this.initial});
  final String id;
  final Map<String, dynamic>? initial;

  @override
  ConsumerState<TestResultsPage> createState() => _TestResultsPageState();
}

class _TestResultsPageState extends ConsumerState<TestResultsPage> {
  Map<String, dynamic>? data;
  Map<String, dynamic>? testInfo;
  bool loading = true;
  String? error;

  bool get staff {
    final role = ref.read(sessionProvider).role;
    return isAdmin(role) || role == 'TEACHER';
  }

  @override
  void initState() {
    super.initState();
    data = widget.initial;
    load();
  }

  Future<void> load() async {
    try {
      final api = ref.read(apiProvider);
      final loaded = staff ? await api.testAnalytics(widget.id) : (widget.initial ?? await api.testResult(widget.id));
      Map<String, dynamic>? info;
      if (staff) info = await api.test(widget.id);
      if (!mounted) return;
      setState(() {
        data = loaded;
        testInfo = info;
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
    if (loading && data == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (error != null && data == null) return Scaffold(appBar: fairylandAppBar(context, title: 'Results'), body: EmptyView(title: error!));
    if (staff) return _analytics(context);
    return _student(context, data!);
  }

  Widget _analytics(BuildContext context) {
    final students = (data?['students'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    return Scaffold(
      appBar: fairylandAppBar(context, title: 'Track result'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(testInfo?['name']?.toString() ?? 'Test', style: Theme.of(context).textTheme.titleLarge),
          Text(testInfo?['className']?.toString() ?? ''),
          const SizedBox(height: 12),
          Text('Attempted ${data?['attempted'] ?? 0} · Not attempted ${data?['notAttempted'] ?? 0}'),
          Text('Highest ${data?['highest'] ?? '-'} · Lowest ${data?['lowest'] ?? '-'} · Average ${data?['average'] ?? 0}'),
          Text('Pass ${data?['passPercent'] ?? 0}%'),
          const SectionLabel('Students'),
          if (students.isEmpty) const Text('No students for this class yet'),
          for (final student in students) ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(student['studentName']?.toString() ?? 'Student'),
              subtitle: Text('${_statusLabel(student['status']?.toString())} · Marks ${student['obtainedMarks'] ?? 0} / ${student['totalMarks']} · ${student['percentage']}%\n${student['result']} · Correct ${student['correct']} · Wrong ${student['wrong']} · Unanswered ${student['unanswered']}'),
              isThreeLine: true,
            ),
            for (final answer in (student['answers'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)))
              if (answer['evaluationStatus'] == 'PENDING') _GradeBox(testId: widget.id, answer: answer, onSaved: load),
          ],
        ],
      ),
    );
  }

  String _statusLabel(String? status) {
    switch (status) {
      case 'NOT_STARTED':
        return 'Not started';
      case 'IN_PROGRESS':
        return 'In progress';
      case 'SUBMITTED':
        return 'Submitted';
      case 'EVALUATED':
        return 'Evaluated';
      default:
        return status ?? 'Not started';
    }
  }

  Widget _student(BuildContext context, Map<String, dynamic> result) {
    final questions = (result['questions'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final saved = (result['answers'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    return Scaffold(
      appBar: fairylandAppBar(context, title: 'Your result'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(result['result']?.toString() ?? '', style: Theme.of(context).textTheme.headlineSmall),
          Text('Marks ${result['obtainedMarks'] ?? 0} / ${result['totalMarks']}'),
          Text('Percentage ${result['percentage']}%'),
          Text('Correct ${result['correct']} · Wrong ${result['wrong']} · Unanswered ${result['unanswered']}'),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 720) {
                return Column(
                  children: [
                    for (final question in questions)
                      Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(question['text']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w800)),
                              const SizedBox(height: 8),
                              Text('Your answer: ${_yourAnswer(saved, question)}'),
                              Text('Right answer: ${_rightAnswer(question)}'),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              }
              return AppTableScroll(
                child: DataTable(
                  columns: const [
                    DataColumn(label: Text('Question')),
                    DataColumn(label: Text('Your answer')),
                    DataColumn(label: Text('Right answer')),
                  ],
                  rows: [
                    for (final question in questions)
                      DataRow(cells: [
                        DataCell(SizedBox(width: 220, child: Text(question['text']?.toString() ?? ''))),
                        DataCell(Text(_yourAnswer(saved, question))),
                        DataCell(Text(_rightAnswer(question))),
                      ]),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  String _yourAnswer(List<Map<String, dynamic>> saved, Map<String, dynamic> question) {
    final match = saved.where((item) => item['questionId'].toString() == question['id'].toString());
    if (match.isEmpty || (match.first['answer']?.toString().isEmpty ?? true)) return '-';
    return _optionText(question, match.first['answer'].toString());
  }

  String _rightAnswer(Map<String, dynamic> question) {
    final written = question['modelAnswer']?.toString() ?? '';
    if (written.isNotEmpty) return written;
    final options = (question['options'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).where((option) => option['correct'] == true);
    final values = options.map((option) => option['value']?.toString() ?? '').where((value) => value.isNotEmpty).join(', ');
    return values.isEmpty ? '-' : values;
  }

  String _optionText(Map<String, dynamic> question, String raw) {
    if (question['answerType'] == 'TEXTAREA') return raw;
    final selected = raw.split('\n').where((item) => item.isNotEmpty).toSet();
    final options = (question['options'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map));
    final values = options.where((option) => selected.contains(option['id'].toString())).map((option) => option['value']?.toString() ?? '').where((value) => value.isNotEmpty);
    final text = values.join(', ');
    return text.isEmpty ? raw : text;
  }
}

class _GradeBox extends ConsumerStatefulWidget {
  const _GradeBox({required this.testId, required this.answer, required this.onSaved});
  final String testId;
  final Map<String, dynamic> answer;
  final Future<void> Function() onSaved;

  @override
  ConsumerState<_GradeBox> createState() => _GradeBoxState();
}

class _GradeBoxState extends ConsumerState<_GradeBox> {
  late final marks = TextEditingController();
  late final comment = TextEditingController();
  bool saving = false;

  @override
  void dispose() {
    marks.dispose();
    comment.dispose();
    super.dispose();
  }

  Future<void> save() async {
    final value = num.tryParse(marks.text.trim());
    if (value == null) {
      showMessage(context, 'Enter the marks');
      return;
    }
    setState(() => saving = true);
    try {
      await ref.read(apiProvider).gradeAnswer(widget.testId, widget.answer['answerId'].toString(), value, comment.text.trim());
      await widget.onSaved();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Written answer waiting for marks'),
            Text(widget.answer['answer']?.toString() ?? ''),
            AppTextField(label: 'Marks awarded', controller: marks, keyboardType: TextInputType.number, prefixIconData: Icons.grade_outlined),
            const AppFormFieldGap(height: 12),
            AppTextField(label: 'Comment', controller: comment, prefixIconData: Icons.comment_outlined),
            Align(alignment: Alignment.centerRight, child: TextButton(onPressed: saving ? null : save, child: const Text('Save marks'))),
          ],
        ),
      ),
    );
  }
}

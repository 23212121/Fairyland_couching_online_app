import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../widgets.dart';
import 'question_paper.dart';

class _Celebration extends StatefulWidget {
  const _Celebration({required this.matched});
  final int matched;

  @override
  State<_Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<_Celebration> with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ScaleTransition(
            scale: Tween<double>(begin: 0.8, end: 1.15).animate(CurvedAnimation(parent: controller, curve: Curves.easeInOut)),
            child: const Text('🎉', style: TextStyle(fontSize: 72)),
          ),
          const SizedBox(height: 12),
          Text(widget.matched == 1 ? 'Your answer matches the right answer' : '${widget.matched} answers match the right answer', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
      actions: [
        FilledButton(onPressed: () => Navigator.pop(context), child: const Text('See result')),
      ],
    );
  }
}

class GiveTestPage extends ConsumerStatefulWidget {
  const GiveTestPage({super.key});

  @override
  ConsumerState<GiveTestPage> createState() => _GiveTestPageState();
}

class _GiveTestPageState extends ConsumerState<GiveTestPage> {
  List<Map<String, dynamic>> rows = [];
  List<Map<String, dynamic>> classes = [];
  final papers = <String, Map<String, dynamic>>{};
  final answers = <String, String>{};
  final texts = <String, TextEditingController>{};
  bool loading = true;
  String? error;
  String? submittingId;

  bool get staff {
    final role = ref.read(sessionProvider).role;
    return isAdmin(role) || role == 'TEACHER';
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    for (final controller in texts.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = rows.isEmpty;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      final loaded = await api.tests();
      final menus = menuTree(await api.coachingStudyMenus());
      final opened = <String, Map<String, dynamic>>{};
      await Future.wait(loaded.map((row) async {
        final id = row['id'].toString();
        try {
          opened[id] = await api.test(id);
        } catch (_) {
          opened[id] = row;
        }
      }));
      if (!mounted) return;
      for (final paper in opened.values) {
        for (final question in (paper['questions'] as List? ?? [])) {
          final item = Map<String, dynamic>.from(question as Map);
          if (item['answerType'] == 'TEXTAREA') {
            texts.putIfAbsent(item['id'].toString(), () => TextEditingController(text: answers[item['id'].toString()] ?? ''));
          }
        }
      }
      setState(() {
        rows = loaded;
        classes = menus;
        papers
          ..clear()
          ..addAll(opened);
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

  Future<void> give(Map<String, dynamic> row) async {
    var menuId = row['menuId']?.toString();
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text('Give ${row['name'] ?? 'test'}'),
          content: AppDropdownField<String>(
            label: 'Standard that receives this test',
            isExpanded: true,
            value: classes.any((item) => item['id'].toString() == menuId) ? menuId : null,
            prefixIconData: Icons.school_outlined,
            items: [
              for (final item in classes)
                DropdownMenuItem(
                  value: item['id'].toString(),
                  child: Padding(
                    padding: EdgeInsets.only(left: ((item['depth'] as num?)?.toInt() ?? 0) * 16),
                    child: Text(item['name']?.toString() ?? 'Class', overflow: TextOverflow.ellipsis),
                  ),
                ),
            ],
            onChanged: (value) => setLocal(() => menuId = value),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: menuId == null ? null : () => Navigator.pop(context, true), child: const Text('Give')),
          ],
        ),
      ),
    );
    if (saved != true || menuId == null || !mounted) return;
    final selected = classes.where((item) => item['id'].toString() == menuId);
    final className = selected.isEmpty ? '' : (selected.first['pathLabel']?.toString() ?? selected.first['name']?.toString() ?? '');
    try {
      await ref.read(apiProvider).giveTest(row['id'].toString(), menuId!, className);
      if (mounted) showMessage(context, 'Given to $className');
      await load();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Map<String, List<Map<String, dynamic>>> _byClass() {
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final row in rows) {
      final name = row['className']?.toString();
      grouped.putIfAbsent(name == null || name.isEmpty ? 'No class yet' : name, () => []).add(row);
    }
    return grouped;
  }

  Future<void> submitAnswers(Map<String, dynamic> row, List<Map<String, dynamic>> questions) async {
    final id = row['id'].toString();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Submit answers'),
        content: Text('Submit your answers for ${row['name'] ?? 'this test'}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep working')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Submit')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => submittingId = id);
    try {
      final api = ref.read(apiProvider);
      await api.startTest(id);
      await api.saveTestAnswers(id, [
        for (final question in questions) {'questionId': question['id'].toString(), 'answer': answers[question['id'].toString()] ?? ''},
      ]);
      final result = await api.submitTest(id);
      if (!mounted) return;
      final matched = (result['correct'] as num?)?.toInt() ?? 0;
      if (matched > 0) {
        await showDialog<void>(
          context: context,
          builder: (context) => _Celebration(matched: matched),
        );
      }
      if (!mounted) return;
      context.push('/tests/$id/results', extra: result);
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    } finally {
      if (mounted) setState(() => submittingId = null);
    }
  }

  List<Map<String, dynamic>> _ordered(List<Map<String, dynamic>> questions) {
    final ordered = [...questions]..sort((a, b) => ((a['order'] as num?) ?? 0).compareTo((b['order'] as num?) ?? 0));
    return ordered;
  }

  Widget _answer(Map<String, dynamic> question) {
    final id = question['id'].toString();
    final options = (question['options'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final type = question['answerType']?.toString();
    if (type == 'TEXTAREA') {
      return AppTextField(
        label: 'Your answer',
        controller: texts[id],
        maxLines: 4,
        minLines: 2,
        prefixIconData: Icons.edit_note_outlined,
        onChanged: (value) => answers[id] = value,
      );
    }
    if (type == 'CHECKBOX') {
      final selected = (answers[id] ?? '').split('\n').where((item) => item.isNotEmpty).toSet();
      return Column(
        children: [
          for (final option in options)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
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
        onChanged: (value) => setState(() => answers[id] = value ?? ''),
      );
    }
    return RadioGroup<String>(
      groupValue: answers[id],
      onChanged: (value) => setState(() => answers[id] = value ?? ''),
      child: Column(
        children: [
          for (final option in options)
            RadioListTile<String>(
              contentPadding: EdgeInsets.zero,
              value: option['id'].toString(),
              title: Text(option['value']?.toString() ?? ''),
            ),
        ],
      ),
    );
  }

  Widget _testCard(Map<String, dynamic> row) {
    final paper = papers[row['id'].toString()];
    final questions = (paper?['questions'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final answered = row['myStatus'] == 'SUBMITTED' || row['myStatus'] == 'EVALUATED';
    final canSubmit = row['status'] == 'PUBLISHED' && !answered;
    if (!staff) {
      final id = row['id'].toString();
      return Card(
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        child: ListTile(
          title: Text(row['name']?.toString() ?? 'Test'),
          subtitle: Text('${row['courseTitle'] ?? row['className'] ?? ''} · ${row['questionCount']} questions · ${row['totalMarks']} marks'),
          trailing: TextButton(
            onPressed: () => context.push(answered ? '/tests/$id/results' : '/tests/$id'),
            child: Text(answered ? 'Result' : (row['myStatus'] == 'IN_PROGRESS' ? 'Resume' : 'Start test')),
          ),
          onTap: () => context.push(answered ? '/tests/$id/results' : '/tests/$id'),
        ),
      );
    }
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(row['name']?.toString() ?? 'Test'),
              subtitle: Text('${row['questionCount']} questions · ${row['totalMarks']} marks · ${row['status']}'),
            ),
            if (staff)
              Row(
                children: [
                  if (row['status'] != 'CLOSED') TextButton(onPressed: () => give(row), child: const Text('Give')),
                  TextButton(onPressed: () => context.push('/tests/${row['id']}/results'), child: const Text('Track')),
                ],
              ),
            if (_ordered(questions).isEmpty)
              const Text('No questions in this test yet.')
            else if (!canSubmit)
              QuestionPaper(questions: questions, showCorrect: staff || answered)
            else
              for (var index = 0; index < _ordered(questions).length; index++) ...[
                Text('${index + 1}. ${_ordered(questions)[index]['text'] ?? ''}', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                _answer(_ordered(questions)[index]),
                const SizedBox(height: 16),
              ],
            if (answered)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(onPressed: () => context.push('/tests/${row['id']}/results'), child: const Text('Result')),
              ),
            if (canSubmit)
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                  onPressed: submittingId == null ? () => submitAnswers(row, _ordered(questions)) : null,
                  child: Text(submittingId == row['id'].toString() ? 'Submitting...' : 'Submit'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: fairylandAppBar(context, title: 'Give test'),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: error!)
              : rows.isEmpty
                  ? EmptyView(
                      title: staff ? 'No tests to give' : 'No test for your class',
                      detail: staff
                          ? 'Create a test first, then give it to a class from here.'
                          : 'When a teacher publishes a test for your class, open it here or from Tests.',
                    )
                  : staff
                      ? ListView(
                          padding: const EdgeInsets.only(bottom: 24),
                          children: [
                            for (final entry in _byClass().entries) ...[
                              Padding(
                                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                                child: Text(entry.key, style: Theme.of(context).textTheme.titleMedium),
                              ),
                              for (final row in entry.value) _testCard(row),
                            ],
                          ],
                        )
                      : ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            CoachRecordTable(
                              rows: rows,
                              minWidth: 900,
                              empty: 'No tests match these filters',
                              valueFor: (row, field) {
                                switch (field) {
                                  case 'name':
                                    return row['name']?.toString() ?? '';
                                  case 'course':
                                    return row['courseTitle']?.toString() ?? row['className']?.toString() ?? '';
                                  case 'questions':
                                    return '${row['questionCount'] ?? 0}';
                                  case 'marks':
                                    return '${row['totalMarks'] ?? 0}';
                                  case 'status':
                                    return row['myStatus']?.toString() ?? row['status']?.toString() ?? '';
                                  default:
                                    return '';
                                }
                              },
                              columns: const [
                                CoachTableColumn(label: 'Test', field: 'name', flex: 3),
                                CoachTableColumn(label: 'Course', field: 'course', flex: 3),
                                CoachTableColumn(label: 'Questions', field: 'questions', flex: 1),
                                CoachTableColumn(label: 'Marks', field: 'marks', flex: 1),
                                CoachTableColumn(label: 'Status', field: 'status', flex: 2),
                              ],
                              actions: (row) {
                                final answered = row['myStatus'] == 'SUBMITTED' || row['myStatus'] == 'EVALUATED';
                                final id = row['id'].toString();
                                return TextButton(
                                  onPressed: () => context.push(answered ? '/tests/$id/results' : '/tests/$id'),
                                  child: Text(answered ? 'Result' : (row['myStatus'] == 'IN_PROGRESS' ? 'Resume' : 'Start test')),
                                );
                              },
                            ),
                          ],
                        ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../widgets.dart';

class TestFormPage extends ConsumerStatefulWidget {
  const TestFormPage({super.key, this.testId});
  final String? testId;

  @override
  ConsumerState<TestFormPage> createState() => _TestFormPageState();
}

class _QuestionDraft {
  _QuestionDraft() : id = UniqueKey();
  final Key id;
  final text = TextEditingController();
  final marks = TextEditingController(text: '1');
  final optionsText = TextEditingController();
  final model = TextEditingController();
  String type = 'RADIO';

  void dispose() {
    text.dispose();
    marks.dispose();
    optionsText.dispose();
    model.dispose();
  }
}

class _TestFormPageState extends ConsumerState<TestFormPage> {
  final name = TextEditingController();
  final description = TextEditingController();
  final passingMarks = TextEditingController();
  final passingPercent = TextEditingController();
  final duration = TextEditingController(text: '30');
  final negativeMarks = TextEditingController(text: '0.5');
  final attempts = TextEditingController(text: '1');
  List<Map<String, dynamic>> courses = [];
  List<Map<String, dynamic>> subjects = [];
  List<Map<String, dynamic>> classes = [];
  String? courseId;
  String? subjectId;
  String? menuId;
  DateTime start = DateTime.now().add(const Duration(hours: 1));
  DateTime end = DateTime.now().add(const Duration(days: 7));
  bool negative = false;
  bool shuffleQuestions = false;
  bool shuffleAnswers = false;
  bool showAnswers = false;
  final questions = <_QuestionDraft>[_QuestionDraft()];
  bool loading = true;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    name.dispose();
    description.dispose();
    passingMarks.dispose();
    passingPercent.dispose();
    duration.dispose();
    negativeMarks.dispose();
    attempts.dispose();
    for (final question in questions) {
      question.dispose();
    }
    super.dispose();
  }

  Future<void> load() async {
    try {
      final api = ref.read(apiProvider);
      final role = ref.read(sessionProvider).role;
      final loadedCourses = isAdmin(role) ? await api.courses() : await api.myCourses();
      final loadedClasses = await api.menuOptions();
      Map<String, dynamic>? existing;
      if (widget.testId != null) existing = await api.test(widget.testId!);
      if (!mounted) return;
      setState(() {
        courses = loadedCourses;
        classes = loadedClasses;
        courseId = existing?['courseId']?.toString() ?? (loadedCourses.isEmpty ? null : loadedCourses.first['id'].toString());
        menuId = existing?['menuId']?.toString();
      });
      if (courseId != null) await loadSubjects(courseId!);
      if (existing != null) fill(existing);
      if (mounted) setState(() => loading = false);
    } catch (err) {
      if (!mounted) return;
      setState(() => loading = false);
      showMessage(context, errorText(err));
    }
  }

  Future<void> loadSubjects(String id) async {
    final course = await ref.read(apiProvider).course(id);
    final loaded = (course['subjects'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    if (!mounted) return;
    setState(() {
      subjects = loaded;
      subjectId = loaded.any((item) => item['id'].toString() == subjectId) ? subjectId : (loaded.isEmpty ? null : loaded.first['id'].toString());
    });
  }

  void fill(Map<String, dynamic> test) {
    name.text = test['name']?.toString() ?? '';
    description.text = test['description']?.toString() ?? '';
    passingMarks.text = test['passingMarks']?.toString() ?? '';
    passingPercent.text = test['passingPercent']?.toString() ?? '';
    duration.text = test['durationMinutes']?.toString() ?? '30';
    negative = test['negativeMarking'] == true;
    negativeMarks.text = test['negativeMarks']?.toString() ?? '0.5';
    attempts.text = test['maxAttempts']?.toString() ?? '1';
    shuffleQuestions = test['shuffleQuestions'] == true;
    shuffleAnswers = test['shuffleAnswers'] == true;
    showAnswers = test['showCorrectAnswers'] == true;
    start = DateTime.tryParse(test['startAt']?.toString() ?? '')?.toLocal() ?? start;
    end = DateTime.tryParse(test['endAt']?.toString() ?? '')?.toLocal() ?? end;
    subjectId = test['subjectId']?.toString();
    menuId = test['menuId']?.toString();
    for (final question in questions) {
      question.dispose();
    }
    questions.clear();
    for (final raw in (test['questions'] as List? ?? [])) {
      final item = Map<String, dynamic>.from(raw as Map);
      final draft = _QuestionDraft();
      draft.text.text = item['text']?.toString() ?? '';
      draft.marks.text = item['marks']?.toString() ?? '1';
      draft.type = item['answerType']?.toString() ?? 'RADIO';
      final options = (item['options'] as List? ?? []).map((option) => Map<String, dynamic>.from(option as Map)).toList();
      draft.optionsText.text = options.map((option) => option['value']).join('\n');
      final correct = options.where((option) => option['correct'] == true).map((option) => option['value'].toString()).toList();
      draft.model.text = item['modelAnswer']?.toString().isNotEmpty == true ? item['modelAnswer'].toString() : correct.join(', ');
      questions.add(draft);
    }
    if (questions.isEmpty) questions.add(_QuestionDraft());
  }

  List<String> optionsOf(_QuestionDraft question) {
    final seen = <String>{};
    final values = <String>[];
    for (final part in question.optionsText.text.split(RegExp(r'[,\n]'))) {
      final value = part.trim();
      if (value.isEmpty) continue;
      if (!seen.add(value.toLowerCase())) {
        throw StateError('Each option must be different');
      }
      values.add(value);
    }
    return values;
  }

  String _className() {
    for (final item in classes) {
      if (item['id'].toString() == menuId) return item['pathLabel']?.toString() ?? item['name']?.toString() ?? '';
    }
    return '';
  }

  List<Map<String, dynamic>> _menuTree() {
    final byParent = <String, List<Map<String, dynamic>>>{};
    for (final item in classes) {
      final parent = item['parentId']?.toString() ?? '';
      byParent.putIfAbsent(parent, () => []).add(item);
    }
    for (final rows in byParent.values) {
      rows.sort((a, b) => (a['name'] ?? '').toString().toLowerCase().compareTo((b['name'] ?? '').toString().toLowerCase()));
    }
    final ordered = <Map<String, dynamic>>[];
    void walk(String parentId) {
      for (final item in byParent[parentId] ?? const []) {
        ordered.add(item);
        walk(item['id'].toString());
      }
    }
    walk('');
    return ordered;
  }

  Map<String, dynamic> payload(bool publish) {
    return {
      'subjectId': subjectId,
      'menuId': menuId,
      'className': _className(),
      'name': name.text.trim(),
      'description': description.text.trim(),
      if (passingMarks.text.trim().isNotEmpty) 'passingMarks': num.parse(passingMarks.text.trim()),
      if (passingPercent.text.trim().isNotEmpty) 'passingPercent': num.parse(passingPercent.text.trim()),
      'durationMinutes': int.parse(duration.text.trim()),
      'negativeMarking': negative,
      'negativeMarks': negative ? num.parse(negativeMarks.text.trim()) : 0,
      'maxAttempts': int.parse(attempts.text.trim()),
      'shuffleQuestions': shuffleQuestions,
      'shuffleAnswers': shuffleAnswers,
      'showCorrectAnswers': showAnswers,
      'startAt': start.toUtc().toIso8601String(),
      'endAt': end.toUtc().toIso8601String(),
      'publish': publish,
      'questions': [
        for (final question in questions.where((item) => item.text.text.trim().isNotEmpty))
          {
            'text': question.text.text.trim(),
            'answerType': question.type,
            'marks': num.parse(question.marks.text.trim()),
            'evaluationMode': 'AUTO',
            if (question.model.text.trim().isNotEmpty) 'modelAnswer': question.model.text.trim(),
            'options': [
              for (final value in question.type == 'TEXTAREA' ? <String>[] : optionsOf(question))
                {
                  'value': value,
                  'correct': false,
                },
            ],
          },
      ],
    };
  }

  Future<void> save(bool publish) async {
    if (subjectId == null || menuId == null) {
      showMessage(context, 'Choose the standard or class, and a subject');
      return;
    }
    setState(() => saving = true);
    try {
      await ref.read(apiProvider).saveTest(payload(publish), id: widget.testId);
      if (!mounted) return;
      if (publish) {
        context.go('/tests/give');
      } else {
        context.pop(true);
      }
    } catch (err) {
      if (!mounted) return;
      setState(() => saving = false);
      showMessage(context, err is StateError ? err.message : errorText(err));
    }
  }

  num totalMarks() {
    num total = 0;
    for (final question in questions) {
      total += num.tryParse(question.marks.text.trim()) ?? 0;
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return Scaffold(
      appBar: AppBar(title: Text(widget.testId == null ? 'Create test' : 'Edit test')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_menuTree().isEmpty)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('No standard yet'),
              subtitle: const Text('Create a class in Study menus. That class is the one that can see this test.'),
              trailing: TextButton(onPressed: () => context.push('/menus/new'), child: const Text('Add class')),
            )
          else
            DropdownButtonFormField<String>(
              key: ValueKey('class-$menuId-${_menuTree().length}'),
              isExpanded: true,
              initialValue: _menuTree().any((item) => item['id'].toString() == menuId) ? menuId : null,
              decoration: const InputDecoration(
                labelText: 'Standard that can see this test',
                helperText: 'Choose a class from the study-menu hierarchy. Students of that class open it from Start test.',
              ),
              selectedItemBuilder: (context) => [
                for (final item in _menuTree())
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(item['pathLabel']?.toString() ?? item['name']?.toString() ?? 'Class', overflow: TextOverflow.ellipsis),
                  ),
              ],
              items: [
                for (final item in _menuTree())
                  DropdownMenuItem(
                    value: item['id'].toString(),
                    child: Padding(
                      padding: EdgeInsets.only(left: ((item['depth'] as num?)?.toInt() ?? 0) * 16),
                      child: Text(item['name']?.toString() ?? 'Class', overflow: TextOverflow.ellipsis),
                    ),
                  ),
              ],
              onChanged: saving ? null : (value) => setState(() => menuId = value),
            ),
          const SizedBox(height: 12),
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Test name')),
          const SizedBox(height: 12),
          TextField(controller: description, maxLines: 3, decoration: const InputDecoration(labelText: 'Description')),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: ValueKey('course-$courseId'),
            initialValue: courseId,
            decoration: const InputDecoration(labelText: 'Course'),
            items: [for (final course in courses) DropdownMenuItem(value: course['id'].toString(), child: Text(course['title']?.toString() ?? 'Course'))],
            onChanged: saving ? null : (value) {
              setState(() {
                courseId = value;
                subjectId = null;
              });
              if (value != null) loadSubjects(value);
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: ValueKey('subject-$courseId-$subjectId'),
            initialValue: subjects.any((item) => item['id'].toString() == subjectId) ? subjectId : null,
            decoration: const InputDecoration(labelText: 'Subject'),
            items: [for (final subject in subjects) DropdownMenuItem(value: subject['id'].toString(), child: Text(subject['title']?.toString() ?? 'Subject'))],
            onChanged: saving ? null : (value) => setState(() => subjectId = value),
          ),
          const SizedBox(height: 12),
          TextField(controller: duration, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Duration in minutes')),
          const SizedBox(height: 12),
          TextField(controller: attempts, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Attempts allowed')),
          const SizedBox(height: 12),
          TextField(controller: passingMarks, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Passing marks')),
          const SizedBox(height: 12),
          TextField(controller: passingPercent, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Passing percentage')),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Negative marking'), value: negative, onChanged: saving ? null : (value) => setState(() => negative = value)),
          if (negative) TextField(controller: negativeMarks, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Negative marks for a wrong answer')),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Shuffle questions'), value: shuffleQuestions, onChanged: saving ? null : (value) => setState(() => shuffleQuestions = value)),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Shuffle answers'), value: shuffleAnswers, onChanged: saving ? null : (value) => setState(() => shuffleAnswers = value)),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Show correct answers to students'), value: showAnswers, onChanged: saving ? null : (value) => setState(() => showAnswers = value)),
          ListTile(contentPadding: EdgeInsets.zero, title: const Text('Starts'), subtitle: Text(formatWhen(start.toUtc().toIso8601String())), onTap: () async {
            final picked = await _pick(context, start);
            if (picked != null) setState(() => start = picked);
          }),
          ListTile(contentPadding: EdgeInsets.zero, title: const Text('Ends'), subtitle: Text(formatWhen(end.toUtc().toIso8601String())), onTap: () async {
            final picked = await _pick(context, end);
            if (picked != null) setState(() => end = picked);
          }),
          Text('Total marks ${totalMarks()}', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              dataRowMinHeight: 88,
              dataRowMaxHeight: 150,
              columns: const [
                DataColumn(label: Text('Question')),
                DataColumn(label: Text('Options')),
                DataColumn(label: Text('Right answer')),
                DataColumn(label: Text('Marks')),
                DataColumn(label: Text('')),
              ],
              rows: [
                for (var index = 0; index < questions.length; index++) _questionRow(index),
              ],
            ),
          ),
          TextButton.icon(onPressed: saving ? null : () => setState(() => questions.add(_QuestionDraft())), icon: const Icon(Icons.add), label: const Text('Add question')),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: saving ? null : () => save(false), child: const Text('Save draft')),
          const SizedBox(height: 8),
          FilledButton(onPressed: saving ? null : () => save(true), child: Text(saving ? 'Saving...' : 'Give test')),
        ],
      ),
    );
  }

  DataRow _questionRow(int index) {
    final question = questions[index];
    return DataRow(
      cells: [
        DataCell(SizedBox(
          width: 240,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: question.text, decoration: InputDecoration(labelText: 'Question ${index + 1}')),
              DropdownButtonFormField<String>(
                key: ValueKey('${question.id}-type'),
                initialValue: question.type,
                decoration: const InputDecoration(labelText: 'Answer type'),
                items: const [
                  DropdownMenuItem(value: 'RADIO', child: Text('Radio button')),
                  DropdownMenuItem(value: 'CHECKBOX', child: Text('Checkbox')),
                  DropdownMenuItem(value: 'DROPDOWN', child: Text('Dropdown')),
                  DropdownMenuItem(value: 'TEXTAREA', child: Text('Written answer')),
                ],
                onChanged: (value) => setState(() => question.type = value ?? 'RADIO'),
              ),
            ],
          ),
        )),
        DataCell(SizedBox(
          width: 220,
          child: question.type == 'TEXTAREA'
              ? const Text('Student writes the answer')
              : TextField(
                  controller: question.optionsText,
                  maxLines: 3,
                  decoration: const InputDecoration(hintText: 'One option per line'),
                ),
        )),
        DataCell(SizedBox(
          width: 180,
          child: TextField(
            controller: question.model,
            decoration: InputDecoration(hintText: question.type == 'CHECKBOX' ? 'Java, Python' : 'Right answer'),
          ),
        )),
        DataCell(SizedBox(
          width: 70,
          child: TextField(controller: question.marks, keyboardType: TextInputType.number, onChanged: (_) => setState(() {})),
        )),
        DataCell(TextButton(
          onPressed: questions.length == 1 ? null : () => setState(() => questions.removeAt(index).dispose()),
          child: const Text('Delete'),
        )),
      ],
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

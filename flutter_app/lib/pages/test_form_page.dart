import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../widgets.dart';
import 'assessment/question_draft.dart';

class TestFormPage extends ConsumerStatefulWidget {
  const TestFormPage({super.key, this.testId});
  final String? testId;

  @override
  ConsumerState<TestFormPage> createState() => _TestFormPageState();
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
  final questions = <QuestionDraft>[];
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
      questions.add(QuestionDraft.fromApiMap(Map<String, dynamic>.from(raw as Map)));
    }
  }

  Future<void> _openQuestionEditor({QuestionDraft? existing, int? replaceIndex}) async {
    while (mounted) {
      final initial = existing != null ? QuestionDraft.fromApiMap(existing.toQuestionPayload()) : null;
      final result = await context.push<QuestionEditorResult>(
        '/tests/questions/create',
        extra: initial,
      );
      if (result == null || !mounted) return;
      setState(() {
        if (replaceIndex != null && replaceIndex >= 0 && replaceIndex < questions.length) {
          final old = questions[replaceIndex];
          questions[replaceIndex] = result.draft;
          if (!identical(old, result.draft)) old.dispose();
        } else {
          questions.add(result.draft);
        }
      });
      if (result.action != QuestionSaveAction.saveAndAnother) return;
      existing = null;
      replaceIndex = null;
    }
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
        for (final question in questions.where((item) => item.text.text.trim().isNotEmpty)) question.toQuestionPayload(),
      ],
    };
  }

  Future<void> save(bool publish) async {
    if (subjectId == null || menuId == null) {
      showMessage(context, 'Choose the standard or class, and a subject');
      return;
    }
    if (publish) {
      for (var i = 0; i < questions.length; i++) {
        final errs = questions[i].validate(forPublish: true);
        if (errs.isNotEmpty) {
          showMessage(context, 'Question ${i + 1}: ${errs.first}');
          return;
        }
      }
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
    if (loading) {
      return const Scaffold(backgroundColor: AppColors.scaffold, body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: fairylandAppBar(context, title: widget.testId == null ? 'Create test' : 'Edit test'),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 720;
          final pad = EdgeInsets.fromLTRB(16, 16, 16, 24 + MediaQuery.paddingOf(context).bottom);
          return ListView(
            padding: pad,
            children: [
              _sectionTitle(context, 'Class & subject'),
              const AppFormFieldGap(height: 12),
          if (_menuTree().isEmpty)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('No standard yet'),
              subtitle: const Text('Create a class in Study menus. That class is the one that can see this test.'),
              trailing: TextButton(onPressed: () => context.push('/menus/new'), child: const Text('Add class')),
            )
          else
            AppDropdownField<String>(
              label: 'Standard that can see this test',
              helperText: 'Choose a class from the study-menu hierarchy. Students of that class open it from Start test.',
              isExpanded: true,
              value: _menuTree().any((item) => item['id'].toString() == menuId) ? menuId : null,
              prefixIconData: Icons.school_outlined,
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
              const AppFormFieldGap(height: 24),
              _sectionTitle(context, 'Test details'),
              const AppFormFieldGap(height: 12),
              AppTextField(label: 'Test name', controller: name, isRequired: true, prefixIconData: Icons.edit_note_outlined),
              const AppFormFieldGap(),
              AppTextField(label: 'Description', controller: description, maxLines: 3, minLines: 2, prefixIconData: Icons.notes_outlined),
              const AppFormFieldGap(),
              if (wide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: AppDropdownField<String>(
                        label: 'Course',
                        value: courseId,
                        prefixIconData: Icons.menu_book_outlined,
                        items: [for (final course in courses) DropdownMenuItem(value: course['id'].toString(), child: Text(course['title']?.toString() ?? 'Course'))],
                        onChanged: saving
                            ? null
                            : (value) {
                                setState(() {
                                  courseId = value;
                                  subjectId = null;
                                });
                                if (value != null) loadSubjects(value);
                              },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AppDropdownField<String>(
                        label: 'Subject',
                        value: subjects.any((item) => item['id'].toString() == subjectId) ? subjectId : null,
                        prefixIconData: Icons.subject_outlined,
                        items: [for (final subject in subjects) DropdownMenuItem(value: subject['id'].toString(), child: Text(subject['title']?.toString() ?? 'Subject'))],
                        onChanged: saving ? null : (value) => setState(() => subjectId = value),
                      ),
                    ),
                  ],
                )
              else ...[
                AppDropdownField<String>(
                  label: 'Course',
                  value: courseId,
                  prefixIconData: Icons.menu_book_outlined,
                  items: [for (final course in courses) DropdownMenuItem(value: course['id'].toString(), child: Text(course['title']?.toString() ?? 'Course'))],
                  onChanged: saving
                      ? null
                      : (value) {
                          setState(() {
                            courseId = value;
                            subjectId = null;
                          });
                          if (value != null) loadSubjects(value);
                        },
                ),
                const AppFormFieldGap(),
                AppDropdownField<String>(
                  label: 'Subject',
                  value: subjects.any((item) => item['id'].toString() == subjectId) ? subjectId : null,
                  prefixIconData: Icons.subject_outlined,
                  items: [for (final subject in subjects) DropdownMenuItem(value: subject['id'].toString(), child: Text(subject['title']?.toString() ?? 'Subject'))],
                  onChanged: saving ? null : (value) => setState(() => subjectId = value),
                ),
              ],
              const AppFormFieldGap(height: 24),
              _sectionTitle(context, 'Rules & schedule'),
              const AppFormFieldGap(height: 12),
              if (wide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: AppTextField(label: 'Duration in minutes', controller: duration, keyboardType: TextInputType.number, prefixIconData: Icons.timer_outlined)),
                    const SizedBox(width: 12),
                    Expanded(child: AppTextField(label: 'Attempts allowed', controller: attempts, keyboardType: TextInputType.number, prefixIconData: Icons.replay_outlined)),
                  ],
                )
              else ...[
                AppTextField(label: 'Duration in minutes', controller: duration, keyboardType: TextInputType.number, prefixIconData: Icons.timer_outlined),
                const AppFormFieldGap(),
                AppTextField(label: 'Attempts allowed', controller: attempts, keyboardType: TextInputType.number, prefixIconData: Icons.replay_outlined),
              ],
              const AppFormFieldGap(),
              if (wide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: AppTextField(label: 'Passing marks', controller: passingMarks, keyboardType: TextInputType.number, prefixIconData: Icons.grade_outlined)),
                    const SizedBox(width: 12),
                    Expanded(child: AppTextField(label: 'Passing percentage', controller: passingPercent, keyboardType: TextInputType.number, prefixIconData: Icons.percent_outlined)),
                  ],
                )
              else ...[
                AppTextField(label: 'Passing marks', controller: passingMarks, keyboardType: TextInputType.number, prefixIconData: Icons.grade_outlined),
                const AppFormFieldGap(),
                AppTextField(label: 'Passing percentage', controller: passingPercent, keyboardType: TextInputType.number, prefixIconData: Icons.percent_outlined),
              ],
              const AppFormFieldGap(height: 8),
              _switchTile('Negative marking', negative, (value) => setState(() => negative = value)),
              if (negative) ...[
                const AppFormFieldGap(),
                AppTextField(label: 'Negative marks for a wrong answer', controller: negativeMarks, keyboardType: TextInputType.number, prefixIconData: Icons.remove_circle_outline),
              ],
              const AppFormFieldGap(height: 8),
              _switchTile('Shuffle questions', shuffleQuestions, (value) => setState(() => shuffleQuestions = value)),
              const AppFormFieldGap(height: 4),
              _switchTile('Shuffle answers', shuffleAnswers, (value) => setState(() => shuffleAnswers = value)),
              const AppFormFieldGap(height: 4),
              _switchTile('Show correct answers to students', showAnswers, (value) => setState(() => showAnswers = value)),
              const AppFormFieldGap(),
              _dateTile(context, 'Starts', start, (picked) => setState(() => start = picked)),
              const AppFormFieldGap(height: 8),
              _dateTile(context, 'Ends', end, (picked) => setState(() => end = picked)),
              const AppFormFieldGap(height: 24),
              _sectionTitle(context, 'Questions · total marks ${totalMarks()}'),
              const AppFormFieldGap(height: 12),
              if (questions.isEmpty)
                const EmptyView(title: 'No questions yet', detail: 'Open the question builder to add MCQ, true/false, short answer, and more.')
              else
                for (var index = 0; index < questions.length; index++) _questionListTile(index),
              const AppFormFieldGap(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  onPressed: saving ? null : () => _openQuestionEditor(),
                  icon: const Icon(Icons.add),
                  label: const Text('Create question'),
                ),
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: _testFormFooter(context),
    );
  }

  Widget _testFormFooter(BuildContext context) {
    return Material(
      elevation: 6,
      color: Colors.white,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.paddingOf(context).bottom),
        child: Wrap(
          spacing: 10,
          runSpacing: 8,
          alignment: WrapAlignment.end,
          children: [
            OutlinedButton(onPressed: saving ? null : () => context.pop(), child: const Text('Cancel')),
            OutlinedButton(onPressed: saving ? null : () => save(false), child: Text(saving ? 'Saving…' : 'Save as Draft')),
            FilledButton(onPressed: saving ? null : () => save(true), child: Text(saving ? 'Saving…' : 'Save & Publish Test')),
          ],
        ),
      ),
    );
  }

  Widget _questionListTile(int index) {
    final q = questions[index];
    final preview = q.text.text.trim().isEmpty ? 'Untitled question' : q.text.text.trim().split('\n').first;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        title: Text(preview, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text('${QuestionDraft.typeLabel(q.uiType)} · ${q.marks.text.trim()} marks'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(tooltip: 'Edit', onPressed: saving ? null : () => _openQuestionEditor(existing: q, replaceIndex: index), icon: const Icon(Icons.edit_outlined)),
            IconButton(
              tooltip: 'Remove',
              onPressed: saving
                  ? null
                  : () => setState(() {
                        questions.removeAt(index).dispose();
                      }),
              icon: const Icon(Icons.delete_outline, color: Color(0xFFB42318)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String text) {
    return Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink));
  }

  Widget _switchTile(String title, bool value, ValueChanged<bool> onChanged) {
    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      title: Text(title),
      value: value,
      onChanged: saving ? null : onChanged,
    );
  }

  Widget _dateTile(BuildContext context, String title, DateTime when, ValueChanged<DateTime> onPick) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      title: Text(title),
      subtitle: Padding(padding: const EdgeInsets.only(top: 4), child: Text(formatWhen(when.toUtc().toIso8601String()))),
      trailing: const Icon(Icons.calendar_today_outlined, size: 20),
      onTap: () async {
        final picked = await _pick(context, when);
        if (picked != null) onPick(picked);
      },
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

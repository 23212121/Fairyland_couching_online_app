import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../widgets.dart';
import 'assessment/inline_question_builder.dart';
import 'assessment/question_draft.dart';

class TestFormPage extends ConsumerStatefulWidget {
  const TestFormPage({super.key, this.testId});
  final String? testId;

  @override
  ConsumerState<TestFormPage> createState() => _TestFormPageState();
}

class _TestFormPageState extends ConsumerState<TestFormPage> {
  static const _pageBg = Color(0xFFF4F6F9);
  static const _cardBorder = Color(0xFFE2E8F0);
  static const _navy = Color(0xFF1A2B48);

  final name = TextEditingController(text: 'Mathematics Unit Test');
  final description = TextEditingController();
  final chapterTopic = TextEditingController();
  final studentInstructions = TextEditingController(text: 'Read each question carefully before submitting your answers.');
  final passingMarks = TextEditingController(text: '20');
  final totalMarksTarget = TextEditingController(text: '50');
  final duration = TextEditingController(text: '60');
  final attempts = TextEditingController(text: '1');

  List<Map<String, dynamic>> courses = [];
  List<Map<String, dynamic>> subjects = [];
  List<Map<String, dynamic>> classes = [];
  String? courseId;
  String? subjectId;
  String? parentMenuId;
  String? menuId;
  String testType = 'Unit Test';
  String _draftDifficulty = 'Medium';
  String _resultVisibility = 'after_review';

  DateTime start = DateTime.now().add(const Duration(days: 5)).copyWith(hour: 10, minute: 0);
  DateTime end = DateTime.now().add(const Duration(days: 5)).copyWith(hour: 11, minute: 0);

  bool shuffleQuestions = true;
  bool shuffleAnswers = false;

  final questions = <QuestionDraft>[];
  late QuestionDraft _draftQuestion;

  bool loading = true;
  bool saving = false;
  String? _publishedStatus;

  @override
  void initState() {
    super.initState();
    _draftQuestion = QuestionDraft();
    load();
  }

  @override
  void dispose() {
    name.dispose();
    description.dispose();
    chapterTopic.dispose();
    studentInstructions.dispose();
    passingMarks.dispose();
    totalMarksTarget.dispose();
    duration.dispose();
    attempts.dispose();
    _draftQuestion.dispose();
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
        _publishedStatus = existing?['status']?.toString();
      });
      _syncParentFromMenuId();
      if (courseId != null) await loadSubjects(courseId!);
      if (existing != null) fill(existing);
      if (mounted) setState(() => loading = false);
    } catch (err) {
      if (!mounted) return;
      setState(() => loading = false);
      showMessage(context, errorText(err));
    }
  }

  void _syncParentFromMenuId() {
    if (menuId == null) return;
    final item = _menuById(menuId);
    if (item == null) return;
    final parent = item['parentId']?.toString();
    if (parent != null && parent.isNotEmpty) {
      parentMenuId = parent;
    } else {
      parentMenuId = menuId;
      final children = _sectionsFor(parentMenuId);
      if (children.length == 1) menuId = children.first['id'].toString();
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
    passingMarks.text = test['passingMarks']?.toString() ?? '20';
    totalMarksTarget.text = test['totalMarks']?.toString() ?? totalMarksTarget.text;
    duration.text = test['durationMinutes']?.toString() ?? '60';
    attempts.text = test['maxAttempts']?.toString() ?? '1';
    shuffleQuestions = test['shuffleQuestions'] == true;
    shuffleAnswers = test['shuffleAnswers'] == true;
    final showAnswers = test['showCorrectAnswers'] == true;
    _resultVisibility = showAnswers ? 'after_review' : 'manual';
    start = DateTime.tryParse(test['startAt']?.toString() ?? '')?.toLocal() ?? start;
    end = DateTime.tryParse(test['endAt']?.toString() ?? '')?.toLocal() ?? end;
    subjectId = test['subjectId']?.toString();
    menuId = test['menuId']?.toString();
    _syncParentFromMenuId();
    for (final question in questions) {
      question.dispose();
    }
    questions.clear();
    for (final raw in (test['questions'] as List? ?? [])) {
      questions.add(QuestionDraft.fromApiMap(Map<String, dynamic>.from(raw as Map)));
    }
    if (questions.isNotEmpty) {
      final sum = totalMarks();
      if (totalMarksTarget.text == '50' && sum > 0) totalMarksTarget.text = sum.toString();
    }
  }

  Map<String, dynamic>? _menuById(String? id) {
    if (id == null) return null;
    for (final item in classes) {
      if (item['id'].toString() == id) return item;
    }
    return null;
  }

  String _className() {
    final item = _menuById(menuId) ?? _menuById(parentMenuId);
    if (item == null) return '';
    return item['pathLabel']?.toString() ?? item['name']?.toString() ?? '';
  }

  String _sectionLabel() {
    final item = _menuById(menuId);
    if (item == null) return '—';
    final parent = item['parentId']?.toString();
    if (parent != null && parent.isNotEmpty) return item['name']?.toString() ?? '—';
    return 'All sections';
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

  List<Map<String, dynamic>> _classOptions() {
    final tree = _menuTree();
    final roots = tree.where((i) {
      final depth = (i['depth'] as num?)?.toInt() ?? 0;
      final parent = i['parentId']?.toString() ?? '';
      return depth == 0 || parent.isEmpty;
    }).toList();
    return roots.isEmpty ? tree : roots;
  }

  List<Map<String, dynamic>> _sectionsFor(String? classId) {
    if (classId == null) return const [];
    return _menuTree().where((i) => i['parentId']?.toString() == classId).toList();
  }

  String _composeDescription() {
    final parts = <String>[];
    parts.add('Test type: $testType');
    if (chapterTopic.text.trim().isNotEmpty) parts.add('Chapter / topic: ${chapterTopic.text.trim()}');
    if (description.text.trim().isNotEmpty) parts.add(description.text.trim());
    if (studentInstructions.text.trim().isNotEmpty) {
      parts.add('Student instructions:\n${studentInstructions.text.trim()}');
    }
    return parts.join('\n\n');
  }

  bool get _showCorrectAnswers => _resultVisibility == 'immediate' || _resultVisibility == 'after_review';

  Map<String, dynamic> payload(bool publish) {
    final resolvedMenu = menuId ?? parentMenuId;
    return {
      'subjectId': subjectId,
      'menuId': resolvedMenu,
      'className': _className(),
      'name': name.text.trim(),
      'description': _composeDescription(),
      if (passingMarks.text.trim().isNotEmpty) 'passingMarks': num.parse(passingMarks.text.trim()),
      'durationMinutes': int.parse(duration.text.trim()),
      'negativeMarking': false,
      'negativeMarks': 0,
      'maxAttempts': int.parse(attempts.text.trim()),
      'shuffleQuestions': shuffleQuestions,
      'shuffleAnswers': shuffleAnswers,
      'showCorrectAnswers': _showCorrectAnswers,
      'startAt': start.toUtc().toIso8601String(),
      'endAt': end.toUtc().toIso8601String(),
      'publish': publish,
      'questions': [
        for (final question in questions.where((item) => item.text.text.trim().isNotEmpty)) question.toQuestionPayload(),
      ],
    };
  }

  num totalMarks() {
    num total = 0;
    for (final question in questions) {
      total += num.tryParse(question.marks.text.trim()) ?? 0;
    }
    return total;
  }

  num? get _targetTotal => num.tryParse(totalMarksTarget.text.trim());

  bool get _marksBalanced {
    final target = _targetTotal;
    if (target == null) return true;
    return totalMarks() == target;
  }

  String? _publishBlocker() {
    final target = _targetTotal;
    if (target != null && totalMarks() != target) {
      return 'Question marks must equal the configured total marks before publishing.';
    }
    if (questions.isEmpty) return 'Add at least one question before publishing.';
    return null;
  }

  Future<void> save(bool publish) async {
    final resolvedMenu = menuId ?? parentMenuId;
    if (subjectId == null || resolvedMenu == null) {
      showMessage(context, 'Choose class, section, and subject.');
      return;
    }
    if (name.text.trim().isEmpty) {
      showMessage(context, 'Enter a test title.');
      return;
    }
    if (publish) {
      final blocker = _publishBlocker();
      if (blocker != null) {
        showMessage(context, blocker);
        return;
      }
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

  void _addQuestionFromDraft() {
    final errs = _draftQuestion.validate(forPublish: true);
    if (errs.isNotEmpty) {
      showMessage(context, errs.first);
      return;
    }
    final note = 'Difficulty: $_draftDifficulty';
    if (_draftQuestion.explanation.text.trim().isEmpty) {
      _draftQuestion.explanation.text = note;
    } else if (!_draftQuestion.explanation.text.contains('Difficulty:')) {
      _draftQuestion.explanation.text = '$note\n${_draftQuestion.explanation.text}';
    }
    questions.add(QuestionDraft.fromApiMap(_draftQuestion.toQuestionPayload()));
    _draftQuestion.dispose();
    _draftQuestion = QuestionDraft();
    setState(() {});
  }

  void _editQuestion(int index) {
    final existing = questions.removeAt(index);
    _draftQuestion.dispose();
    _draftQuestion = QuestionDraft.fromApiMap(existing.toQuestionPayload());
    existing.dispose();
    setState(() {});
  }

  void _removeQuestion(int index) {
    setState(() => questions.removeAt(index).dispose());
  }

  Future<void> _pickDateTime({required bool isStart}) async {
    final current = isStart ? start : end;
    final date = await showDatePicker(context: context, firstDate: DateTime(2024), lastDate: DateTime(2100), initialDate: current);
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(current));
    if (time == null) return;
    setState(() {
      final next = DateTime(date.year, date.month, date.day, time.hour, time.minute);
      if (isStart) {
        start = next;
        if (!end.isAfter(start)) end = start.add(const Duration(hours: 1));
      } else {
        end = next;
      }
    });
  }

  void _preview() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Test preview'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(name.text.trim(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 8),
              Text(_composeDescription()),
              const SizedBox(height: 12),
              Text('Duration: ${duration.text} min · Questions: ${questions.length} · Marks: ${totalMarks()}/${totalMarksTarget.text}'),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
      ),
    );
  }

  String get _statusLabel {
    if (_publishedStatus == 'PUBLISHED') return 'Published';
    if (_publishedStatus == 'CLOSED') return 'Closed';
    return 'Draft';
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(backgroundColor: _pageBg, body: Center(child: CircularProgressIndicator()));
    }

    var subjectTitle = 'Subject';
    for (final s in subjects) {
      if (s['id'].toString() == subjectId) {
        subjectTitle = s['title']?.toString() ?? subjectTitle;
        break;
      }
    }
    final classLabel = _menuById(parentMenuId)?['name']?.toString() ?? _className();
    final publishBlocker = _publishBlocker();

    return Scaffold(
      backgroundColor: _pageBg,
      body: Column(
        children: [
          _builderHeader(context),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final maxW = constraints.maxWidth > 920 ? 920.0 : constraints.maxWidth;
                return Align(
                  alignment: Alignment.topCenter,
                  child: Scrollbar(
                    child: ListView(
                      padding: EdgeInsets.fromLTRB(16, 16, 16, 24 + MediaQuery.paddingOf(context).bottom),
                      children: [
                        Center(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: maxW),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _statsRow(),
                                const SizedBox(height: 16),
                                _card(
                                  title: 'Test Information',
                                  subtitle: 'Configure the basic details before adding questions.',
                                  child: _testInformationFields(),
                                ),
                                const SizedBox(height: 16),
                                _card(
                                  title: 'Schedule & Marks',
                                  child: _scheduleMarksFields(),
                                ),
                                const SizedBox(height: 16),
                                _card(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      if (questions.isNotEmpty) ...[
                                        Text('Added questions (${questions.length})', style: TextStyle(fontWeight: FontWeight.w600, color: Colors.grey.shade800)),
                                        const SizedBox(height: 8),
                                        for (var i = 0; i < questions.length; i++) _addedQuestionTile(i),
                                        const Divider(height: 28),
                                      ],
                                      InlineQuestionBuilder(
                                        draft: _draftQuestion,
                                        addedCount: questions.length,
                                        disabled: saving,
                                        difficulty: _draftDifficulty,
                                        onDifficultyChanged: (v) => setState(() => _draftDifficulty = v),
                                        onAdd: _addQuestionFromDraft,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),
                                _card(
                                  title: 'Student Test Settings',
                                  child: _studentSettings(),
                                ),
                                const SizedBox(height: 16),
                                _card(
                                  title: 'Test Summary',
                                  child: _testSummary(
                                    subjectTitle: subjectTitle,
                                    classLabel: classLabel,
                                    publishBlocker: publishBlocker,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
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

  Widget _builderHeader(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 0,
      child: Container(
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _cardBorder))),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: SafeArea(
          bottom: false,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconButton(onPressed: saving ? null : () => context.pop(), icon: const Icon(Icons.arrow_back)),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: const Color(0xFF2563EB).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.assignment_outlined, color: Color(0xFF2563EB)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.testId == null ? 'Test Builder' : 'Edit test',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: _navy),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Create, configure and prepare student assessments.',
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0F2FE),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(_statusLabel, style: const TextStyle(color: Color(0xFF0369A1), fontWeight: FontWeight.w600, fontSize: 12)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statsRow() {
    return LayoutBuilder(
      builder: (context, c) {
        final stack = c.maxWidth < 640;
        final tiles = [
          _statTile(Icons.format_list_numbered, const Color(0xFF2563EB), '${questions.length}', 'Questions added'),
          _statTile(Icons.military_tech_outlined, const Color(0xFF7C3AED), '${totalMarks()}', 'Question marks'),
          _statTile(Icons.schedule_outlined, const Color(0xFF0D9488), '${duration.text.trim().isEmpty ? '—' : duration.text} min', 'Duration'),
        ];
        if (stack) {
          return Column(children: [for (final t in tiles) Padding(padding: const EdgeInsets.only(bottom: 10), child: t)]);
        }
        return Row(
          children: [for (var i = 0; i < tiles.length; i++) Expanded(child: Padding(padding: EdgeInsets.only(right: i < 2 ? 10 : 0), child: tiles[i]))],
        );
      },
    );
  }

  Widget _statTile(IconData icon, Color color, String value, String label) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: _cardBorder)),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: color)),
                Text(label, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _card({String? title, String? subtitle, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: _navy)),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(subtitle, style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
          ],
          if (title != null) const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _testInformationFields() {
    return LayoutBuilder(
      builder: (context, c) {
        final wide = c.maxWidth >= 640;
        Widget row2children(List<Widget> kids) {
          if (!wide) return Column(children: [for (var i = 0; i < kids.length; i++) Padding(padding: EdgeInsets.only(bottom: i < kids.length - 1 ? 12 : 0), child: kids[i])]);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [for (var i = 0; i < kids.length; i++) Expanded(child: Padding(padding: EdgeInsets.only(right: i < kids.length - 1 ? 12 : 0), child: kids[i]))],
          );
        }

        final classOptions = _classOptions();
        final sectionOptions = _sectionsFor(parentMenuId);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTextField(label: 'Test title', controller: name, isRequired: true, prefixIconData: Icons.edit_note_outlined),
            const AppFormFieldGap(),
            row2children([
              AppDropdownField<String>(
                label: 'Test type',
                value: testType,
                isRequired: true,
                items: const [
                  DropdownMenuItem(value: 'Unit Test', child: Text('Unit Test')),
                  DropdownMenuItem(value: 'Mid Term', child: Text('Mid Term')),
                  DropdownMenuItem(value: 'Final Exam', child: Text('Final Exam')),
                  DropdownMenuItem(value: 'Practice Quiz', child: Text('Practice Quiz')),
                ],
                onChanged: saving ? null : (v) => setState(() => testType = v ?? testType),
              ),
              AppDropdownField<String>(
                label: 'Subject',
                value: subjects.any((item) => item['id'].toString() == subjectId) ? subjectId : null,
                isRequired: true,
                prefixIconData: Icons.subject_outlined,
                items: [for (final subject in subjects) DropdownMenuItem(value: subject['id'].toString(), child: Text(subject['title']?.toString() ?? 'Subject'))],
                onChanged: saving ? null : (value) => setState(() => subjectId = value),
              ),
            ]),
            const AppFormFieldGap(),
            if (classOptions.isEmpty)
              const EmptyView(title: 'No class yet', detail: 'Create a class under Study menus so students can see this test.')
            else
              row2children([
                AppDropdownField<String>(
                  label: 'Class',
                  value: classOptions.any((item) => item['id'].toString() == parentMenuId) ? parentMenuId : null,
                  isRequired: true,
                  prefixIconData: Icons.class_outlined,
                  items: [
                    for (final item in classOptions)
                      DropdownMenuItem(value: item['id'].toString(), child: Text(item['pathLabel']?.toString() ?? item['name']?.toString() ?? 'Class')),
                  ],
                  onChanged: saving
                      ? null
                      : (value) => setState(() {
                            parentMenuId = value;
                            final secs = _sectionsFor(value);
                            menuId = secs.isEmpty ? value : secs.first['id'].toString();
                          }),
                ),
                if (sectionOptions.isEmpty)
                  const InputDecorator(
                    decoration: InputDecoration(labelText: 'Section', border: OutlineInputBorder()),
                    child: Text('—'),
                  )
                else
                  AppDropdownField<String>(
                    label: 'Section',
                    value: sectionOptions.any((item) => item['id'].toString() == menuId) ? menuId : null,
                    isRequired: true,
                    items: [for (final item in sectionOptions) DropdownMenuItem(value: item['id'].toString(), child: Text(item['name']?.toString() ?? 'Section'))],
                    onChanged: saving ? null : (value) => setState(() => menuId = value),
                  ),
              ]),
            const AppFormFieldGap(),
            AppTextField(
              label: 'Chapter / topic',
              controller: chapterTopic,
              hintText: 'e.g. Algebra, Linear Equations',
              helperText: 'Optional — helps students understand which syllabus is covered.',
              prefixIconData: Icons.menu_book_outlined,
            ),
            const AppFormFieldGap(),
            AppTextField(
              label: 'Test description',
              controller: description,
              maxLines: 4,
              minLines: 3,
              hintText: 'Enter the purpose or description of this test…',
              prefixIconData: Icons.notes_outlined,
            ),
            if (!wide) ...[
              const AppFormFieldGap(),
              AppDropdownField<String>(
                label: 'Course',
                value: courseId,
                prefixIconData: Icons.school_outlined,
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
            ],
          ],
        );
      },
    );
  }

  String _fmtDate(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${(d.year % 100).toString().padLeft(2, '0')}';

  String _fmtTime(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  Widget _scheduleMarksFields() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, c) {
            final wide = c.maxWidth >= 640;
            final row1 = [
              AppTextField(label: 'Duration (minutes)', controller: duration, isRequired: true, keyboardType: TextInputType.number, prefixIconData: Icons.timer_outlined, onChanged: (_) => setState(() {})),
              AppTextField(label: 'Total marks', controller: totalMarksTarget, isRequired: true, keyboardType: TextInputType.number, prefixIconData: Icons.grade_outlined, onChanged: (_) => setState(() {})),
              AppTextField(label: 'Passing marks', controller: passingMarks, keyboardType: TextInputType.number, prefixIconData: Icons.flag_outlined),
            ];
            final attemptsField = AppDropdownField<String>(
              label: 'Allowed attempts',
              value: attempts.text.trim().isEmpty ? '1' : attempts.text.trim(),
              isRequired: true,
              items: const [
                DropdownMenuItem(value: '1', child: Text('1 attempt')),
                DropdownMenuItem(value: '2', child: Text('2 attempts')),
                DropdownMenuItem(value: '3', child: Text('3 attempts')),
                DropdownMenuItem(value: '99', child: Text('Unlimited')),
              ],
              onChanged: saving ? null : (v) => setState(() => attempts.text = v ?? '1'),
            );
            if (!wide) {
              return Column(
                children: [
                  for (final w in row1) ...[w, const AppFormFieldGap()],
                  attemptsField,
                ],
              );
            }
            return Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [for (var i = 0; i < row1.length; i++) Expanded(child: Padding(padding: EdgeInsets.only(right: i < 2 ? 12 : 0), child: row1[i]))],
                ),
                const AppFormFieldGap(),
                Row(children: [Expanded(child: attemptsField)]),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        const Text('Test availability', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, c) {
            final wide = c.maxWidth >= 640;
            Widget dateTile(String label, DateTime when, VoidCallback onTap) {
              return InkWell(
                onTap: saving ? null : onTap,
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: label,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
                  ),
                  child: Text(_fmtDate(when)),
                ),
              );
            }

            Widget timeTile(String label, DateTime when, VoidCallback onTap) {
              return InkWell(
                onTap: saving ? null : onTap,
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: label,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    suffixIcon: const Icon(Icons.access_time, size: 18),
                  ),
                  child: Text(_fmtTime(when)),
                ),
              );
            }

            final startRow = [
              Expanded(child: dateTile('Start date *', start, () => _pickDateTime(isStart: true))),
              const SizedBox(width: 12),
              Expanded(child: timeTile('Start time *', start, () => _pickDateTime(isStart: true))),
            ];
            final endRow = [
              Expanded(child: dateTile('End date *', end, () => _pickDateTime(isStart: false))),
              const SizedBox(width: 12),
              Expanded(child: timeTile('End time *', end, () => _pickDateTime(isStart: false))),
            ];
            if (!wide) {
              return Column(
                children: [
                  dateTile('Start date *', start, () => _pickDateTime(isStart: true)),
                  const SizedBox(height: 10),
                  timeTile('Start time *', start, () => _pickDateTime(isStart: true)),
                  const SizedBox(height: 10),
                  dateTile('End date *', end, () => _pickDateTime(isStart: false)),
                  const SizedBox(height: 10),
                  timeTile('End time *', end, () => _pickDateTime(isStart: false)),
                ],
              );
            }
            return Column(children: [Row(children: startRow), const SizedBox(height: 10), Row(children: endRow)]);
          },
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(12)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${_fmtDate(start)} · ${_fmtTime(start)} to ${_fmtDate(end)} · ${_fmtTime(end)}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              const SizedBox(height: 4),
              Text('Students should only be able to start the test within the permitted availability window.', style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _addedQuestionTile(int index) {
    final q = questions[index];
    final preview = q.text.text.trim().isEmpty ? 'Untitled question' : q.text.text.trim().split('\n').first;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: const BorderSide(color: _cardBorder)),
      child: ListTile(
        title: Text(preview, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text('${QuestionDraft.typeLabel(q.uiType)} · ${q.marks.text.trim()} marks'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(tooltip: 'Edit in builder', onPressed: saving ? null : () => _editQuestion(index), icon: const Icon(Icons.edit_outlined)),
            IconButton(tooltip: 'Remove', onPressed: saving ? null : () => _removeQuestion(index), icon: const Icon(Icons.delete_outline, color: Color(0xFFB42318))),
          ],
        ),
      ),
    );
  }

  Widget _studentSettings() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Shuffle question order'),
          value: shuffleQuestions,
          onChanged: saving ? null : (v) => setState(() => shuffleQuestions = v ?? false),
          controlAffinity: ListTileControlAffinity.leading,
        ),
        const Text('Result visibility', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        RadioListTile<String>(
          title: const Text('Show results immediately'),
          value: 'immediate',
          groupValue: _resultVisibility,
          onChanged: saving ? null : (v) => setState(() => _resultVisibility = v!),
        ),
        RadioListTile<String>(
          title: const Text('Show results after submission / teacher review'),
          value: 'after_review',
          groupValue: _resultVisibility,
          onChanged: saving ? null : (v) => setState(() => _resultVisibility = v!),
        ),
        RadioListTile<String>(
          title: const Text('Release results manually'),
          value: 'manual',
          groupValue: _resultVisibility,
          onChanged: saving ? null : (v) => setState(() => _resultVisibility = v!),
        ),
        const SizedBox(height: 8),
        AppTextField(
          label: 'Instructions for students',
          controller: studentInstructions,
          maxLines: 3,
          minLines: 2,
          prefixIconData: Icons.info_outline,
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Shuffle answer options'),
          value: shuffleAnswers,
          onChanged: saving ? null : (v) => setState(() => shuffleAnswers = v ?? false),
          controlAffinity: ListTileControlAffinity.leading,
        ),
      ],
    );
  }

  Widget _testSummary({required String subjectTitle, required String classLabel, required String? publishBlocker}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _summaryLine('Test', name.text.trim().isEmpty ? '—' : name.text.trim()),
        _summaryLine('Target class', '$classLabel • ${_sectionLabel()}'),
        _summaryLine('Subject / type', '$subjectTitle / $testType'),
        _summaryLine('Question marks', '${totalMarks()} / ${totalMarksTarget.text.trim().isEmpty ? '—' : totalMarksTarget.text}'),
        _summaryLine('Passing marks', passingMarks.text.trim().isEmpty ? '—' : passingMarks.text.trim()),
        if (publishBlocker != null) ...[
          const SizedBox(height: 10),
          Text(publishBlocker, style: const TextStyle(color: Color(0xFFB42318), fontSize: 13)),
        ] else if (!_marksBalanced) ...[
          const SizedBox(height: 10),
          const Text('Question marks must equal the configured total marks before publishing.', style: TextStyle(color: Color(0xFFB42318), fontSize: 13)),
        ],
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, c) {
            final stack = c.maxWidth < 520;
            final preview = OutlinedButton.icon(onPressed: saving ? null : _preview, icon: const Icon(Icons.visibility_outlined), label: const Text('Preview'));
            final draft = OutlinedButton.icon(onPressed: saving ? null : () => save(false), icon: const Icon(Icons.save_outlined), label: Text(saving ? 'Saving…' : 'Save draft'));
            final publish = FilledButton.icon(
              onPressed: saving ? null : () => save(true),
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF111827), padding: const EdgeInsets.symmetric(vertical: 14)),
              icon: const Icon(Icons.send_outlined),
              label: Text(saving ? 'Publishing…' : 'Validate & publish'),
            );
            if (stack) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [Expanded(child: preview), const SizedBox(width: 10), Expanded(child: draft)]),
                  const SizedBox(height: 10),
                  publish,
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [Expanded(child: preview), const SizedBox(width: 10), Expanded(child: draft)]),
                const SizedBox(height: 12),
                publish,
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _summaryLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 130, child: Text(label, style: TextStyle(color: Colors.grey.shade600, fontSize: 13))),
          Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
        ],
      ),
    );
  }
}

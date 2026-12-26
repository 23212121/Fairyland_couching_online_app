import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../api.dart';
import '../../../widgets.dart';
import '../../../widgets/chapter_list_editor.dart';
import 'classes_pages.dart';
import 'subject_chapters_studio_page.dart';

class ClassesSubjectsPage extends ConsumerStatefulWidget {
  const ClassesSubjectsPage({super.key});

  @override
  ConsumerState<ClassesSubjectsPage> createState() => _ClassesSubjectsPageState();
}

class _ClassesSubjectsPageState extends ConsumerState<ClassesSubjectsPage> with ClassCatalogLoader {
  String? classId;
  String? typeFilter;
  final searchCtrl = TextEditingController();
  List<Map<String, dynamic>> subjectRows = [];
  List<Map<String, dynamic>> extraRows = [];
  List<Map<String, dynamic>> studentUsers = [];
  bool loadingRows = false;
  String? rowsError;

  String? extraSubjectId;
  String? extraClassId;
  String? extraTeacherId;
  String extraPurpose = 'REVISION';
  DateTime extraDate = DateTime.now();
  final extraStartCtrl = TextEditingController(text: '15:00');
  final extraEndCtrl = TextEditingController(text: '16:00');
  bool extraSelectAll = true;
  bool extraNotifyStudents = true;
  bool extraNotifyParents = true;
  final extraSelectedStudents = <String>{};
  bool extraSaving = false;

  @override
  void initState() {
    super.initState();
    loadCatalogBase().then((_) {
      if (!mounted) return;
      final next = GoRouterState.of(context).uri.queryParameters['classId'];
      final known = catalogClasses.any((c) => c['id']?.toString() == next);
      setState(() {
        classId = known ? next : null;
        extraClassId = classId;
      });
      loadSubjects();
      if (catalogAdmin) {
        ref.read(apiProvider).users(role: 'STUDENT').then((users) {
          if (mounted) setState(() => studentUsers = users);
        }).catchError((_) {});
      }
    });
  }

  @override
  void dispose() {
    searchCtrl.dispose();
    extraStartCtrl.dispose();
    extraEndCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!catalogLoading) _syncFromRoute();
  }

  void _syncFromRoute() {
    if (!consumeRouteChange()) return;
    final next = GoRouterState.of(context).uri.queryParameters['classId'];
    if (next == classId) return;
    setState(() {
      classId = next;
      extraClassId ??= next;
    });
    loadSubjects();
  }

  Map<String, dynamic>? get _selectedClass {
    if (classId == null) return null;
    for (final c in catalogClasses) {
      if (c['id']?.toString() == classId) return c;
    }
    return null;
  }

  String get _academicYear {
    return _selectedClass?['academicYear']?.toString() ??
        (catalogClasses.isNotEmpty ? catalogClasses.first['academicYear']?.toString() ?? '2026-27' : '2026-27');
  }

  List<Map<String, dynamic>> get _filteredSubjects {
    final q = searchCtrl.text.trim().toLowerCase();
    return subjectRows.where((s) {
      if (classId != null && s['classId']?.toString() != classId) return false;
      if (typeFilter != null && (s['subjectType']?.toString().toUpperCase() ?? 'REGULAR') != typeFilter) return false;
      if (q.isEmpty) return true;
      final name = s['subjectName']?.toString().toLowerCase() ?? '';
      final code = s['subjectCode']?.toString().toLowerCase() ?? '';
      final teacher = s['teacherName']?.toString().toLowerCase() ?? '';
      return name.contains(q) || code.contains(q) || teacher.contains(q);
    }).toList();
  }

  int get _regularCount => subjectRows.where((s) => (s['subjectType']?.toString().toUpperCase() ?? 'REGULAR') != 'EXTRA').length;
  int get _extraSubjectCount => subjectRows.where((s) => s['subjectType']?.toString().toUpperCase() == 'EXTRA').length;

  Future<void> loadSubjects() async {
    setState(() {
      loadingRows = true;
      rowsError = null;
    });
    try {
      final api = ref.read(apiProvider);
      var rows = <Map<String, dynamic>>[];
      try {
        rows = await api.classCatalogAllSubjects();
      } catch (_) {
        for (final c in catalogClasses) {
          final id = c['id']?.toString();
          if (id == null) continue;
          try {
            rows.addAll(await api.classCatalogSubjects(id));
          } catch (_) {}
        }
      }
      var extras = <Map<String, dynamic>>[];
      try {
        extras = await api.extraClasses(classId: classId);
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        subjectRows = rows;
        extraRows = extras;
        loadingRows = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        loadingRows = false;
        rowsError = errorText(err);
      });
    }
  }

  Future<void> _addSubject() async {
    if (catalogClasses.isEmpty) {
      showMessage(context, 'Create a class first.');
      return;
    }
    final saved = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _SubjectEditorDialog(
        classes: catalogClasses,
        teachers: teachers,
        initialClassId: classId,
      ),
    );
    if (saved == null) return;
    final cid = saved['classId']?.toString();
    if (cid == null) return;
    try {
      await ref.read(apiProvider).createClassCatalogSubject(cid, saved);
      await loadSubjects();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> _editSubject(Map<String, dynamic> row) async {
    final saved = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _SubjectEditorDialog(
        classes: catalogClasses,
        teachers: teachers,
        existing: row,
        initialClassId: row['classId']?.toString(),
      ),
    );
    if (saved == null) return;
    try {
      await ref.read(apiProvider).updateClassCatalogSubject(row['id'].toString(), saved);
      await loadSubjects();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> _deleteSubject(Map<String, dynamic> row) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete subject'),
        content: Text('Remove ${row['subjectName']} from ${row['className']}? This does not change the timetable.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(apiProvider).deleteClassCatalogSubject(row['id'].toString());
      await loadSubjects();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> _addChapter(Map<String, dynamic> row) async {
    final ctrl = TextEditingController();
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Add chapter to ${row['subjectName'] ?? 'subject'}'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Chapter name',
            hintText: 'e.g. Quadratic Equations',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (value) => Navigator.pop(ctx, value.trim()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Add')),
        ],
      ),
    );
    ctrl.dispose();
    if (title == null || title.isEmpty) return;
    try {
      await ref.read(apiProvider).addClassCatalogSubjectChapter(row['id'].toString(), title);
      await loadSubjects();
      if (mounted) showMessage(context, 'Chapter added');
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> _prepareExtraClass() async {
    final cid = extraClassId;
    final tid = extraTeacherId;
    if (cid == null || tid == null) {
      showMessage(context, 'Choose a class and teacher.');
      return;
    }
    setState(() => extraSaving = true);
    try {
      await ref.read(apiProvider).scheduleExtraClass({
        'classId': cid,
        'subjectId': extraSubjectId,
        'teacherId': tid,
        'purpose': extraPurpose,
        'sessionDate': _isoDate(extraDate),
        'startTime': extraStartCtrl.text.trim(),
        'endTime': extraEndCtrl.text.trim(),
        'selectAllStudents': extraSelectAll,
        'studentUserIds': extraSelectAll ? <String>[] : extraSelectedStudents.toList(),
        'notifyStudents': extraNotifyStudents,
        'notifyParents': extraNotifyParents,
      });
      if (!mounted) return;
      showMessage(context, extraNotifyStudents || extraNotifyParents
          ? 'Extra class scheduled. Students and parents will be notified.'
          : 'Extra class scheduled.');
      extraSelectedStudents.clear();
      extraSelectAll = true;
      await loadSubjects();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    } finally {
      if (mounted) setState(() => extraSaving = false);
    }
  }

  String _isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    if (catalogLoading && catalogClasses.isEmpty) {
      return const ColoredBox(
        color: Colors.white,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    try {
      return _buildPage(context);
    } catch (err) {
      return ColoredBox(
        color: Colors.white,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                EmptyView(title: 'Subjects could not be shown', detail: '$err'),
                const SizedBox(height: 16),
                FilledButton(onPressed: loadSubjects, child: const Text('Retry')),
              ],
            ),
          ),
        ),
      );
    }
  }

  Widget _buildPage(BuildContext context) {
    if (catalogAdmin) {
      return SubjectChaptersStudioPage(
        programs: catalogClasses,
        teachers: teachers,
        initialProgramId: classId,
      );
    }
    final rows = _filteredSubjects;
    return ColoredBox(
      color: Colors.white,
      child: ListView(
        primary: false,
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          _header(),
          const SizedBox(height: 16),
          _kpis(),
          const SizedBox(height: 16),
          AppTextField(
            controller: searchCtrl,
            hintText: 'Search subject name or code…',
            prefixIconData: Icons.search,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, c) {
              final stacked = c.maxWidth < 640;
              final classIds = {for (final item in catalogClasses) item['id']?.toString()};
              final classValue = classIds.contains(classId) ? classId : null;
              final classField = AppDropdownField<String?>(
                value: classValue,
                hint: const Text('All Classes'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('All Classes')),
                  for (final item in catalogClasses)
                    if (item['id'] != null)
                      DropdownMenuItem(value: item['id'].toString(), child: Text(item['name']?.toString() ?? 'Class')),
                ],
                onChanged: (v) {
                  setState(() {
                    classId = v;
                    extraClassId ??= v;
                  });
                  loadSubjects();
                },
              );
              final typeField = AppDropdownField<String?>(
                value: typeFilter,
                hint: const Text('All Types'),
                items: const [
                  DropdownMenuItem(value: null, child: Text('All Types')),
                  DropdownMenuItem(value: 'REGULAR', child: Text('Regular')),
                  DropdownMenuItem(value: 'EXTRA', child: Text('Extra subjects')),
                ],
                onChanged: (v) => setState(() => typeFilter = v),
              );
              if (stacked) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [classField, const SizedBox(height: 10), typeField],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: classField),
                  const SizedBox(width: 12),
                  Expanded(child: typeField),
                ],
              );
            },
          ),
          if (rowsError != null) ...[
            const SizedBox(height: 16),
            EmptyView(title: 'Could not load subjects', detail: rowsError!),
            const SizedBox(height: 8),
            Align(alignment: Alignment.centerLeft, child: FilledButton(onPressed: loadSubjects, child: const Text('Retry'))),
          ] else if (loadingRows)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
          else if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: EmptyView(
                title: catalogAdmin ? 'No subjects' : 'No subjects assigned',
                detail: catalogAdmin
                    ? 'Add a subject to define weekly workload. Timetable slots stay separate.'
                    : 'An administrator must assign you a subject or class teacher role first.',
              ),
            )
          else
            for (final s in rows) ...[
              const SizedBox(height: 12),
              _subjectCard(s),
            ],
          if (catalogAdmin) ...[
            const SizedBox(height: 28),
            _extraClassForm(),
          ],
          const SizedBox(height: 16),
          const Text('Extra class sessions', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 8),
          if (extraRows.isEmpty)
            const Text('No extra classes scheduled yet.', style: TextStyle(color: Color(0xFF64748B)))
          else
            for (final row in extraRows) ...[
              const SizedBox(height: 10),
              _extraClassCard(row),
            ],
        ],
      ),
    );
  }

  Widget _header() {
    return LayoutBuilder(
      builder: (context, c) {
        final title = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Subject Management',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                    letterSpacing: -0.5,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              catalogAdmin
                  ? 'Academic year $_academicYear · Periods per week are workload, not timetable slots'
                  : 'Subjects assigned to you for $_academicYear. Add chapters inside a subject. Other teachers’ subjects are hidden.',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
            ),
          ],
        );
        final addBtn = catalogAdmin
            ? FilledButton.icon(
                onPressed: _addSubject,
                style: classesHeaderButtonStyle(),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add Subject'),
              )
            : null;
        return classesHeaderBar(context: context, constraints: c, title: title, action: addBtn);
      },
    );
  }

  Widget _kpis() {
    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth > 700 ? 3 : 1;
        const gap = 24.0;
        final maxW = c.maxWidth.isFinite && c.maxWidth > 0 ? c.maxWidth : 320.0;
        final width = cols == 1 ? maxW : (maxW - gap * (cols - 1)) / cols;
        final cards = [
          _kpi('Subjects', '${subjectRows.length}'),
          _kpi('Regular', '$_regularCount'),
          _kpi('Extra subjects', '$_extraSubjectCount'),
        ];
        return Wrap(
          spacing: gap,
          runSpacing: 12,
          children: [for (final card in cards) SizedBox(width: width, child: card)],
        );
      },
    );
  }

  Widget _kpi(String label, String value) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
      ],
    );
  }

  Widget _subjectCard(Map<String, dynamic> s) {
    final regular = (s['subjectType']?.toString().toUpperCase() ?? 'REGULAR') != 'EXTRA';
    final periods = (s['weeklyPeriods'] as num?)?.toInt() ?? 0;
    final duration = (s['durationMinutes'] as num?)?.toInt() ?? 40;
    final weekly = (s['weeklyMinutes'] as num?)?.toInt() ?? periods * duration;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.menu_book_outlined, color: Colors.grey.shade700),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s['subjectName']?.toString() ?? 'Subject', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    const SizedBox(height: 2),
                    Text(
                      '${s['publicId'] ?? s['subjectCode'] ?? s['id']?.toString().substring(0, 8) ?? '—'} · ${s['className'] ?? 'Class'}',
                      style: TextStyle(color: Colors.grey.shade500, fontSize: 12, letterSpacing: 0.3),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: regular ? const Color(0xFFEFF6FF) : const Color(0xFFF3E8FF),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  regular ? 'Regular' : 'Extra',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: regular ? const Color(0xFF2563EB) : const Color(0xFF7C3AED)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, c) {
              final teacher = _meta('Assigned teacher', s['teacherName']?.toString() ?? 'Not assigned');
                  final hours = _meta('Hours per week', '$periods periods · $duration min · $weekly min total');
              if (c.maxWidth < 420) {
                return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [teacher, const SizedBox(height: 12), hours]);
              }
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: teacher), Expanded(child: hours)]);
            },
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: Text('Chapters', style: TextStyle(color: Colors.grey.shade600, fontSize: 12, fontWeight: FontWeight.w600)),
          ),
          const SizedBox(height: 6),
          if (s['chapters'] is List && (s['chapters'] as List).isNotEmpty)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final ch in s['chapters'] as List)
                  if (ch is Map)
                    Chip(
                      label: Text(ch['title']?.toString() ?? 'Chapter'),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
              ],
            )
          else
            Text('No chapters yet', style: TextStyle(color: Colors.grey.shade500, fontSize: 13)),
          if (!catalogAdmin) ...[
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () => _addChapter(s),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Add chapter'),
              ),
            ),
          ],
          if (catalogAdmin) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _editSubject(s),
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Edit'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _deleteSubject(s),
                  style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFDC2626), side: const BorderSide(color: Color(0xFFFECACA))),
                  icon: const Icon(Icons.delete_outline, size: 16),
                  label: const Text('Delete'),
                ),
              ),
            ],
          ),
          ],
        ],
      ),
    );
  }

  Widget _meta(String label, String value) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: Color(0xFF0F172A))),
      ],
    );
  }

  Widget _extraClassForm() {
    final classSubjects = [
      for (final s in subjectRows)
        if (extraClassId == null || s['classId']?.toString() == extraClassId) s,
    ];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: const Color(0xFFF3E8FF), borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.event_available_outlined, color: Color(0xFF7C3AED), size: 20),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Schedule an Extra Class', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    SizedBox(height: 2),
                    Text('Revision, remedial teaching, doubt clearing or exam preparation.', style: TextStyle(color: Color(0xFF64748B), fontSize: 13)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          AppDropdownField<String?>(
            label: 'Subject',
            value: classSubjects.any((s) => s['id']?.toString() == extraSubjectId) ? extraSubjectId : null,
            hint: const Text('Select subject'),
            items: [
              for (final s in classSubjects)
                if (s['id'] != null)
                  DropdownMenuItem(value: s['id'].toString(), child: Text(s['subjectName']?.toString() ?? 'Subject')),
            ],
            onChanged: (v) {
              setState(() {
                extraSubjectId = v;
                Map<String, dynamic>? match;
                for (final s in classSubjects) {
                  if (s['id']?.toString() == v) match = s;
                }
                extraClassId = match?['classId']?.toString() ?? extraClassId;
                extraTeacherId = match?['defaultTeacherId']?.toString() ?? extraTeacherId;
              });
            },
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, c) {
              final classField = AppDropdownField<String?>(
                label: 'Class',
                value: catalogClasses.any((c) => c['id']?.toString() == extraClassId) ? extraClassId : null,
                hint: const Text('Select class'),
                items: [
                  for (final item in catalogClasses)
                    if (item['id'] != null)
                      DropdownMenuItem(value: item['id'].toString(), child: Text(item['name']?.toString() ?? 'Class')),
                ],
                onChanged: (v) => setState(() => extraClassId = v),
              );
              final teacherField = AppDropdownField<String?>(
                label: 'Teacher',
                value: teachers.any((t) => t['id']?.toString() == extraTeacherId) ? extraTeacherId : null,
                hint: const Text('Select teacher'),
                items: [
                  for (final t in teachers)
                    if (t['id'] != null)
                      DropdownMenuItem(value: t['id'].toString(), child: Text(t['fullName']?.toString() ?? 'Teacher')),
                ],
                onChanged: (v) => setState(() => extraTeacherId = v),
              );
              if (c.maxWidth < 640) {
                return Column(mainAxisSize: MainAxisSize.min, children: [classField, const SizedBox(height: 12), teacherField]);
              }
              return Row(children: [Expanded(child: classField), const SizedBox(width: 12), Expanded(child: teacherField)]);
            },
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, c) {
              final dateField = InputDecorator(
                decoration: const InputDecoration(labelText: 'Date', border: OutlineInputBorder()),
                child: InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: extraDate,
                      firstDate: DateTime.now().subtract(const Duration(days: 1)),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) setState(() => extraDate = picked);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_today_outlined, size: 18),
                        const SizedBox(width: 8),
                        Text('${extraDate.day.toString().padLeft(2, '0')}/${extraDate.month.toString().padLeft(2, '0')}/${extraDate.year.toString().substring(2)}'),
                      ],
                    ),
                  ),
                ),
              );
              final purposeField = AppDropdownField<String>(
                label: 'Purpose',
                value: extraPurpose,
                items: const [
                  DropdownMenuItem(value: 'REVISION', child: Text('Revision')),
                  DropdownMenuItem(value: 'REMEDIAL', child: Text('Remedial')),
                  DropdownMenuItem(value: 'DOUBT', child: Text('Doubt clearing')),
                  DropdownMenuItem(value: 'EXAM_PREP', child: Text('Exam preparation')),
                ],
                onChanged: (v) => setState(() => extraPurpose = v ?? 'REVISION'),
              );
              if (c.maxWidth < 640) {
                return Column(mainAxisSize: MainAxisSize.min, children: [dateField, const SizedBox(height: 12), purposeField]);
              }
              return Row(children: [Expanded(child: dateField), const SizedBox(width: 12), Expanded(child: purposeField)]);
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: AppTextField(label: 'Start time', controller: extraStartCtrl, hintText: '15:00')),
              const SizedBox(width: 12),
              Expanded(child: AppTextField(label: 'End time', controller: extraEndCtrl, hintText: '16:00')),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('All enrolled students'),
            subtitle: const Text('Turn off to pick specific students'),
            value: extraSelectAll,
            onChanged: (v) => setState(() => extraSelectAll = v),
          ),
          if (!extraSelectAll)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in studentUsers)
                  FilterChip(
                    label: Text(s['fullName']?.toString() ?? 'Student'),
                    selected: extraSelectedStudents.contains(s['id']?.toString()),
                    onSelected: (on) {
                      setState(() {
                        final id = s['id']?.toString();
                        if (id == null) return;
                        if (on) {
                          extraSelectedStudents.add(id);
                        } else {
                          extraSelectedStudents.remove(id);
                        }
                      });
                    },
                  ),
              ],
            ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Notify students'),
            value: extraNotifyStudents,
            onChanged: (v) => setState(() => extraNotifyStudents = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Notify parents'),
            value: extraNotifyParents,
            onChanged: (v) => setState(() => extraNotifyParents = v),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: extraSaving ? null : _prepareExtraClass,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF111827),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            child: Text(extraSaving ? 'Checking availability…' : 'Prepare Extra Class'),
          ),
        ],
      ),
    );
  }

  Widget _extraClassCard(Map<String, dynamic> row) {
    final status = row['status']?.toString() ?? 'SCHEDULED';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${row['subjectName'] ?? 'Extra class'} · ${row['className'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('${row['sessionDate']}  ${row['startTime']}–${row['endTime']}  ·  ${row['teacherName']}  ·  ${row['purpose']}'),
          Text('Status $status · ${row['studentCount'] ?? 0} students', style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
          if (catalogAdmin) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(onPressed: () => _markAttendance(row), child: const Text('Attendance')),
              if (status == 'SCHEDULED') ...[
                OutlinedButton(onPressed: () => _setExtraStatus(row, 'COMPLETED'), child: const Text('Complete')),
                OutlinedButton(onPressed: () => _setExtraStatus(row, 'CANCELLED'), child: const Text('Cancel')),
                OutlinedButton(onPressed: () => _reschedule(row), child: const Text('Reschedule')),
              ],
            ],
          ),
          ],
        ],
      ),
    );
  }

  Future<void> _setExtraStatus(Map<String, dynamic> row, String status) async {
    try {
      await ref.read(apiProvider).extraClassStatus(row['id'].toString(), status);
      await loadSubjects();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> _reschedule(Map<String, dynamic> row) async {
    final start = TextEditingController(text: row['startTime']?.toString() ?? '15:00');
    final end = TextEditingController(text: row['endTime']?.toString() ?? '16:00');
    var date = DateTime.tryParse(row['sessionDate']?.toString() ?? '') ?? DateTime.now();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Reschedule extra class'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton(
                onPressed: () async {
                  final picked = await showDatePicker(context: ctx, initialDate: date, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 365)));
                  if (picked != null) setLocal(() => date = picked);
                },
                child: Text(_isoDate(date)),
              ),
              AppTextField(label: 'Start', controller: start),
              const AppFormFieldGap(),
              AppTextField(label: 'End', controller: end),
            ],
          ),
          actions: classesDialogActions(
            context: ctx,
            onCancel: () => Navigator.pop(ctx, false),
            confirmLabel: 'Save',
            onConfirm: () => Navigator.pop(ctx, true),
          ),
        ),
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(apiProvider).rescheduleExtraClass(row['id'].toString(), {
        'sessionDate': _isoDate(date),
        'startTime': start.text.trim(),
        'endTime': end.text.trim(),
      });
      await loadSubjects();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> _markAttendance(Map<String, dynamic> row) async {
    final students = List<Map<String, dynamic>>.from(row['students'] as List? ?? []);
    final present = {
      for (final s in students) s['studentUserId']?.toString() ?? '': s['present'] == true,
    };
    present.remove('');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Extra class attendance'),
          content: SizedBox(
            width: 420,
            child: students.isEmpty
                ? const Text('No students selected for this extra class.')
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final s in students)
                        CheckboxListTile(
                          value: present[s['studentUserId']?.toString()] ?? false,
                          title: Text(s['studentName']?.toString() ?? 'Student'),
                          onChanged: (v) => setLocal(() => present[s['studentUserId'].toString()] = v ?? false),
                        ),
                    ],
                  ),
          ),
          actions: classesDialogActions(
            context: ctx,
            onCancel: () => Navigator.pop(ctx, false),
            confirmLabel: 'Save',
            onConfirm: () => Navigator.pop(ctx, true),
          ),
        ),
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(apiProvider).extraClassAttendance(
            row['id'].toString(),
            [
              for (final e in present.entries) {'studentUserId': e.key, 'present': e.value},
            ],
          );
      await loadSubjects();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }
}

class _SubjectEditorDialog extends ConsumerStatefulWidget {
  const _SubjectEditorDialog({required this.classes, required this.teachers, this.existing, this.initialClassId});

  final List<Map<String, dynamic>> classes;
  final List<Map<String, dynamic>> teachers;
  final Map<String, dynamic>? existing;
  final String? initialClassId;

  @override
  ConsumerState<_SubjectEditorDialog> createState() => _SubjectEditorDialogState();
}

class _SubjectEditorDialogState extends ConsumerState<_SubjectEditorDialog> {
  late final TextEditingController nameCtrl;
  late final TextEditingController codeCtrl;
  late final TextEditingController periodsCtrl;
  late final TextEditingController durationCtrl;
  late final TextEditingController maxCtrl;
  late final TextEditingController passCtrl;
  late String? classId;
  late String? teacherId;
  late String type;
  late bool compulsory;
  List<Map<String, dynamic>> classSections = [];
  final Set<String> selectedSectionIds = {};
  bool loadingSections = false;
  List<String> chapterNames = [];
  bool loadingChapters = false;

  String _batchLabel(Map<String, dynamic> s) =>
      s['displayName']?.toString().trim().isNotEmpty == true
          ? s['displayName'].toString()
          : s['name']?.toString() ?? 'Batch';

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    nameCtrl = TextEditingController(text: e?['subjectName']?.toString() ?? '');
    codeCtrl = TextEditingController(text: e?['subjectCode']?.toString() ?? '');
    periodsCtrl = TextEditingController(text: '${e?['weeklyPeriods'] ?? 6}');
    durationCtrl = TextEditingController(text: '${e?['durationMinutes'] ?? 40}');
    maxCtrl = TextEditingController(text: '${e?['maxMarks'] ?? 100}');
    passCtrl = TextEditingController(text: '${e?['passMarks'] ?? 33}');
    classId = e?['classId']?.toString() ?? widget.initialClassId;
    teacherId = e?['defaultTeacherId']?.toString();
    type = (e?['subjectType']?.toString() ?? 'REGULAR').toUpperCase();
    compulsory = e?['compulsory'] != false;
    _seedChaptersFrom(e);
    _loadSections();
    if (widget.existing != null && chapterNames.isEmpty) {
      _loadExistingChapters();
    }
  }

  void _seedChaptersFrom(Map<String, dynamic>? row) {
    final ch = row?['chapters'];
    if (ch is! List) return;
    for (final entry in ch) {
      if (entry is Map) {
        final title = entry['title']?.toString();
        if (title != null && title.trim().isNotEmpty) chapterNames.add(title.trim());
      }
    }
  }

  Future<void> _loadExistingChapters() async {
    final id = widget.existing?['id']?.toString();
    if (id == null) return;
    setState(() => loadingChapters = true);
    try {
      final rows = await ref.read(apiProvider).classCatalogSubjectChapters(id);
      if (!mounted) return;
      setState(() {
        chapterNames = [
          for (final row in rows)
            if (row['title'] != null) row['title'].toString().trim(),
        ];
        loadingChapters = false;
      });
    } catch (_) {
      if (mounted) setState(() => loadingChapters = false);
    }
  }

  Future<void> _loadSections() async {
    final cid = classId;
    if (cid == null) {
      setState(() {
        classSections = [];
        loadingSections = false;
      });
      return;
    }
    setState(() => loadingSections = true);
    try {
      final rows = await ref.read(apiProvider).classCatalogSections(cid);
      if (!mounted) return;
      setState(() {
        classSections = rows;
        loadingSections = false;
        selectedSectionIds.removeWhere((id) => !rows.any((s) => s['id']?.toString() == id));
      });
    } catch (_) {
      if (mounted) setState(() => loadingSections = false);
    }
  }

  @override
  void dispose() {
    nameCtrl.dispose();
    codeCtrl.dispose();
    periodsCtrl.dispose();
    durationCtrl.dispose();
    maxCtrl.dispose();
    passCtrl.dispose();
    super.dispose();
  }

  int get _weeklyMinutes {
    final periods = int.tryParse(periodsCtrl.text.trim()) ?? 0;
    final duration = int.tryParse(durationCtrl.text.trim()) ?? 0;
    return periods * duration;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'Add subject' : 'Edit subject'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Periods per week are expected workload. Actual days and clock times are set in the timetable.',
                style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
              ),
              const SizedBox(height: 12),
              AppTextField(label: 'Subject', controller: nameCtrl, isRequired: true),
              const AppFormFieldGap(),
              if (widget.existing != null) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Subject ID: ${widget.existing!['publicId'] ?? widget.existing!['subjectId'] ?? widget.existing!['id']}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                const AppFormFieldGap(),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Code: ${codeCtrl.text.isEmpty ? '—' : codeCtrl.text}'),
                ),
                const AppFormFieldGap(),
              ] else ...[
                const Text(
                  'Subject ID (SUB-000001) and short code are generated automatically when you save.',
                  style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                ),
                const AppFormFieldGap(),
              ],
              AppDropdownField<String?>(
                label: 'Program / class',
                value: classId,
                hint: const Text('Choose program'),
                isRequired: widget.classes.isNotEmpty,
                items: [
                  for (final c in widget.classes) DropdownMenuItem(value: c['id'].toString(), child: Text(c['name']?.toString() ?? 'Class')),
                ],
                onChanged: (v) {
                  setState(() {
                    classId = v;
                    selectedSectionIds.clear();
                  });
                  _loadSections();
                },
              ),
              const AppFormFieldGap(),
              Align(
                alignment: Alignment.centerLeft,
                child: Text('Batches', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              ),
              const SizedBox(height: 4),
              const Text(
                'Select which batches offer this subject. The teacher below is linked to those batches.',
                style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
              ),
              const SizedBox(height: 8),
              if (classId == null)
                const Text('Choose a program first to see batches.', style: TextStyle(fontSize: 13, fontStyle: FontStyle.italic))
              else if (loadingSections)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Row(children: [SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)), SizedBox(width: 12), Text('Loading batches…')]),
                )
              else if (classSections.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: TextButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      context.go('/coaching/batches');
                    },
                    icon: const Icon(Icons.groups_outlined),
                    label: const Text('No batches — create one first'),
                  ),
                )
              else ...[
                DropdownButtonFormField<String?>(
                  decoration: const InputDecoration(
                    labelText: 'Add batch',
                    border: OutlineInputBorder(),
                    helperText: 'Pick batches one by one, or use chips below',
                  ),
                  value: null,
                  items: [
                    for (final s in classSections)
                      if (!selectedSectionIds.contains(s['id']?.toString()))
                        DropdownMenuItem(value: s['id']?.toString(), child: Text(_batchLabel(s))),
                  ],
                  onChanged: (id) {
                    if (id == null) return;
                    setState(() => selectedSectionIds.add(id));
                  },
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final s in classSections)
                      FilterChip(
                        label: Text(_batchLabel(s)),
                        selected: selectedSectionIds.contains(s['id']?.toString()),
                        onSelected: (on) {
                          setState(() {
                            final id = s['id']?.toString();
                            if (id == null) return;
                            if (on) {
                              selectedSectionIds.add(id);
                            } else {
                              selectedSectionIds.remove(id);
                            }
                          });
                        },
                      ),
                  ],
                ),
                if (selectedSectionIds.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${selectedSectionIds.length} batch${selectedSectionIds.length == 1 ? '' : 'es'} selected',
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                      ),
                    ),
                  ),
              ],
              const AppFormFieldGap(),
              AppDropdownField<String?>(
                label: 'Teacher for selected batches',
                value: teacherId,
                hint: const Text('Choose teacher'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Choose teacher')),
                  for (final t in widget.teachers) DropdownMenuItem(value: t['id'].toString(), child: Text(t['fullName']?.toString() ?? 'Teacher')),
                ],
                onChanged: (v) => setState(() => teacherId = v),
              ),
              const AppFormFieldGap(),
              AppDropdownField<String>(
                label: 'Type',
                value: type,
                items: const [
                  DropdownMenuItem(value: 'REGULAR', child: Text('Regular')),
                  DropdownMenuItem(value: 'EXTRA', child: Text('Extra subject')),
                ],
                onChanged: (v) => setState(() => type = v ?? 'REGULAR'),
              ),
              const AppFormFieldGap(),
              AppTextField(label: 'Periods per week', controller: periodsCtrl, keyboardType: TextInputType.number, onChanged: (_) => setState(() {})),
              const AppFormFieldGap(),
              AppTextField(label: 'Duration per period (minutes)', controller: durationCtrl, keyboardType: TextInputType.number, onChanged: (_) => setState(() {})),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: Text('Total weekly teaching time  $_weeklyMinutes minutes', style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
              const AppFormFieldGap(),
              AppTextField(label: 'Max marks', controller: maxCtrl, keyboardType: TextInputType.number),
              const AppFormFieldGap(),
              AppTextField(label: 'Pass marks', controller: passCtrl, keyboardType: TextInputType.number),
              SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Compulsory'), value: compulsory, onChanged: (v) => setState(() => compulsory = v)),
              const AppFormFieldGap(),
              if (loadingChapters)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: LinearProgressIndicator(),
                )
              else
                ChapterListEditor(
                  chapters: chapterNames,
                  onChanged: (next) => setState(() => chapterNames = next),
                ),
            ],
          ),
        ),
      ),
      actions: classesDialogActions(
        context: context,
        onCancel: () => Navigator.pop(context),
        onConfirm: () {
          if (nameCtrl.text.trim().isEmpty) return;
          if (classId == null) {
            showMessage(context, 'Choose a program for this subject.');
            return;
          }
          if (selectedSectionIds.isEmpty) {
            showMessage(context, 'Select at least one batch for this subject.');
            return;
          }
          if (teacherId == null) {
            showMessage(context, 'Choose a teacher for the selected batches.');
            return;
          }
          Navigator.pop(context, {
            'classId': classId,
            'subjectName': nameCtrl.text.trim(),
            if (widget.existing != null) 'subjectCode': codeCtrl.text.trim(),
            'subjectType': type,
            'weeklyPeriods': int.tryParse(periodsCtrl.text.trim()) ?? 6,
            'durationMinutes': int.tryParse(durationCtrl.text.trim()) ?? 40,
            'defaultTeacherId': teacherId,
            'maxMarks': int.tryParse(maxCtrl.text.trim()) ?? 100,
            'passMarks': int.tryParse(passCtrl.text.trim()) ?? 33,
            'compulsory': compulsory,
            'sectionIds': selectedSectionIds.toList(),
            'chapters': chapterNames,
          });
        },
      ),
    );
  }
}

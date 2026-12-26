import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../api.dart';
import '../../../widgets.dart';
import '../../../widgets/chapter_list_editor.dart';
import 'classes_pages.dart';

class SubjectChapterTableRow {
  SubjectChapterTableRow({
    this.subjectId,
    this.chapterId,
    required this.subjectName,
    required this.chapterName,
    this.isNew = false,
  });

  String? subjectId;
  String? chapterId;
  String subjectName;
  String chapterName;
  final bool isNew;
  String? savedSubjectName;
  String? savedChapterName;

  bool get dirty =>
      isNew ||
      subjectName.trim() != (savedSubjectName ?? '').trim() ||
      chapterName.trim() != (savedChapterName ?? '').trim();

  void markSaved() {
    savedSubjectName = subjectName;
    savedChapterName = chapterName;
  }
}

/// Program list (left) + editable subject/chapter table (right).
class SubjectChaptersStudioPage extends ConsumerStatefulWidget {
  const SubjectChaptersStudioPage({
    super.key,
    required this.programs,
    required this.teachers,
    required this.initialProgramId,
  });

  final List<Map<String, dynamic>> programs;
  final List<Map<String, dynamic>> teachers;
  final String? initialProgramId;

  @override
  ConsumerState<SubjectChaptersStudioPage> createState() => _SubjectChaptersStudioPageState();
}

class _SubjectChaptersStudioPageState extends ConsumerState<SubjectChaptersStudioPage> {
  String? programId;
  List<SubjectChapterTableRow> rows = [];
  List<Map<String, dynamic>> sections = [];
  bool loading = true;
  String? error;
  String? defaultTeacherId;
  int? savingRowIndex;

  @override
  void initState() {
    super.initState();
    programId = _resolveProgramId(widget.initialProgramId);
    defaultTeacherId = widget.teachers.isNotEmpty ? widget.teachers.first['id']?.toString() : null;
    _loadTable();
  }

  @override
  void didUpdateWidget(covariant SubjectChaptersStudioPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialProgramId != widget.initialProgramId) {
      programId = _resolveProgramId(widget.initialProgramId);
      _loadTable();
    }
  }

  String? _resolveProgramId(String? fromRoute) {
    if (fromRoute != null && widget.programs.any((p) => p['id']?.toString() == fromRoute)) {
      return fromRoute;
    }
    if (widget.programs.length == 1) return widget.programs.first['id']?.toString();
    return fromRoute;
  }

  Map<String, dynamic>? get _program {
    for (final p in widget.programs) {
      if (p['id']?.toString() == programId) return p;
    }
    return null;
  }

  Future<void> _loadSections() async {
    final id = programId;
    if (id == null) {
      sections = [];
      return;
    }
    try {
      sections = await ref.read(apiProvider).classCatalogSections(id);
    } catch (_) {
      sections = [];
    }
  }

  Future<void> _loadTable() async {
    final id = programId;
    setState(() {
      loading = true;
      error = null;
    });
    await _loadSections();
    if (id == null) {
      setState(() {
        rows = [];
        loading = false;
      });
      return;
    }
    try {
      final api = ref.read(apiProvider);
      final subjects = await api.classCatalogSubjects(id);
      final built = <SubjectChapterTableRow>[];
      for (final s in subjects) {
        final sid = s['id']?.toString();
        final name = s['subjectName']?.toString() ?? '';
        final chs = s['chapters'];
        if (chs is List && chs.isNotEmpty) {
          for (final ch in chs) {
            if (ch is! Map) continue;
            final row = SubjectChapterTableRow(
              subjectId: sid,
              chapterId: ch['id']?.toString(),
              subjectName: name,
              chapterName: ch['title']?.toString() ?? '',
            );
            row.markSaved();
            built.add(row);
          }
        } else {
          final row = SubjectChapterTableRow(subjectId: sid, subjectName: name, chapterName: '');
          row.markSaved();
          built.add(row);
        }
      }
      if (!mounted) return;
      setState(() {
        rows = built;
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

  void _selectProgram(String id) {
    if (id == programId) return;
    setState(() => programId = id);
    context.go('/coaching/subjects?classId=$id');
    _loadTable();
  }

  void _addBlankRow() {
    setState(() {
      rows.add(SubjectChapterTableRow(subjectName: '', chapterName: '', isNew: true));
    });
  }

  Future<void> _openSubjectPlus() async {
    if (programId == null) {
      showMessage(context, 'Choose a program on the left first.');
      return;
    }
  final saved = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _QuickSubjectDialog(
        teachers: widget.teachers,
        sections: sections,
        programName: _program?['name']?.toString() ?? 'Program',
      ),
    );
    if (saved == null) return;
    try {
      await ref.read(apiProvider).createClassCatalogSubject(programId!, saved);
      await _loadTable();
      if (mounted) showMessage(context, 'Subject saved');
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> _saveRow(int index) async {
    final row = rows[index];
    final subj = row.subjectName.trim();
    final chap = row.chapterName.trim();
    if (subj.isEmpty) {
      showMessage(context, 'Enter a subject name');
      return;
    }
    setState(() => savingRowIndex = index);
    try {
      final api = ref.read(apiProvider);
      if (row.subjectId == null) {
        if (defaultTeacherId == null || sections.isEmpty) {
          showMessage(context, 'Add a batch and teacher for this program first.');
          return;
        }
        final created = await api.createClassCatalogSubject(programId!, {
          'subjectName': subj,
          'weeklyPeriods': 6,
          'durationMinutes': 40,
          'maxMarks': 100,
          'passMarks': 33,
          'compulsory': true,
          'defaultTeacherId': defaultTeacherId,
          'sectionIds': [for (final s in sections) s['id'].toString()],
          'chapters': chap.isEmpty ? <String>[] : [chap],
        });
        row.subjectId = created['id']?.toString();
        final chs = created['chapters'];
        if (chs is List && chs.isNotEmpty && chs.first is Map) {
          row.chapterId = (chs.first as Map)['id']?.toString();
        }
      } else {
        if (subj != (row.savedSubjectName ?? '').trim()) {
          await api.patchClassCatalogSubjectTitle(row.subjectId!, subj);
        }
        if (chap.isEmpty && row.chapterId != null) {
          await api.deleteClassCatalogSubjectChapter(row.chapterId!);
          row.chapterId = null;
        } else if (row.chapterId == null && chap.isNotEmpty) {
          final ch = await api.addClassCatalogSubjectChapter(row.subjectId!, chap);
          row.chapterId = ch['id']?.toString();
        } else if (row.chapterId != null && chap != (row.savedChapterName ?? '').trim()) {
          await api.updateClassCatalogSubjectChapter(row.chapterId!, chap);
        }
      }
      row.markSaved();
      if (mounted) {
        setState(() {
          rows[index] = row;
          savingRowIndex = null;
        });
        showMessage(context, 'Saved');
      }
    } catch (err) {
      if (mounted) {
        setState(() => savingRowIndex = null);
        showMessage(context, errorText(err));
      }
    }
  }

  Future<void> _deleteRow(int index) async {
    final row = rows[index];
    if (row.isNew) {
      setState(() => rows.removeAt(index));
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete row'),
        content: Text(
          row.chapterId != null
              ? 'Remove chapter "${row.chapterName}"?'
              : 'Remove subject "${row.subjectName}" and all its chapters?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final api = ref.read(apiProvider);
      if (row.chapterId != null) {
        await api.deleteClassCatalogSubjectChapter(row.chapterId!);
      } else if (row.subjectId != null) {
        await api.deleteClassCatalogSubject(row.subjectId!);
      }
      await _loadTable();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFFF8FAFC),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _programRail(),
          Expanded(child: _mainPanel()),
        ],
      ),
    );
  }

  Widget _programRail() {
    return Material(
      color: Colors.white,
      child: Container(
        width: 240,
        decoration: const BoxDecoration(
          border: Border(right: BorderSide(color: Color(0xFFE2E8F0))),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
              child: Text(
                'Programs',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Choose a program to edit subjects and chapters.',
                style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView(
                children: [
                  for (final p in widget.programs)
                    _ProgramTile(
                      name: p['name']?.toString() ?? 'Program',
                      year: p['academicYear']?.toString(),
                      selected: p['id']?.toString() == programId,
                      onTap: () => _selectProgram(p['id'].toString()),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _mainPanel() {
    final program = _program;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      program?['name']?.toString() ?? 'Subjects & chapters',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Edit names inline, then tap Save on each row. Used on Upload video.',
                      style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: programId == null ? null : _openSubjectPlus,
                style: classesHeaderButtonStyle(),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Subject +'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (programId == null)
            const Expanded(child: Center(child: Text('Select a program on the left')))
          else if (loading)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else if (error != null)
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    EmptyView(title: error!),
                    FilledButton(onPressed: _loadTable, child: const Text('Retry')),
                  ],
                ),
              ),
            )
          else
            Expanded(child: _tableCard()),
        ],
      ),
    );
  }

  Widget _tableCard() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Color(0xFFE2E8F0))),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              color: Color(0xFFF1F5F9),
              borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
            ),
            child: const Row(
              children: [
                Expanded(flex: 2, child: Text('Subject', style: TextStyle(fontWeight: FontWeight.w700))),
                Expanded(flex: 2, child: Text('Chapter', style: TextStyle(fontWeight: FontWeight.w700))),
                SizedBox(width: 88, child: Text('Actions', style: TextStyle(fontWeight: FontWeight.w700))),
              ],
            ),
          ),
          Expanded(
            child: rows.isEmpty
                ? const Center(child: Text('No subjects yet. Tap Subject + or add a row below.'))
                : ListView.builder(
                    itemCount: rows.length,
                    itemBuilder: (context, i) => _EditableTableRow(
                      key: ValueKey('${rows[i].subjectId}-${rows[i].chapterId}-$i-${rows[i].isNew}'),
                      row: rows[i],
                      saving: savingRowIndex == i,
                      onChanged: (subj, chap) {
                        setState(() {
                          rows[i].subjectName = subj;
                          rows[i].chapterName = chap;
                        });
                      },
                      onSave: () => _saveRow(i),
                      onDelete: () => _deleteRow(i),
                    ),
                  ),
          ),
          const Divider(height: 1),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _addBlankRow,
              icon: const Icon(Icons.add),
              label: const Text('Add row'),
            ),
          ),
        ],
      ),
    );
  }

}

class _EditableTableRow extends StatefulWidget {
  const _EditableTableRow({
    super.key,
    required this.row,
    required this.saving,
    required this.onChanged,
    required this.onSave,
    required this.onDelete,
  });

  final SubjectChapterTableRow row;
  final bool saving;
  final void Function(String subject, String chapter) onChanged;
  final VoidCallback onSave;
  final VoidCallback onDelete;

  @override
  State<_EditableTableRow> createState() => _EditableTableRowState();
}

class _EditableTableRowState extends State<_EditableTableRow> {
  late final TextEditingController subjectCtrl;
  late final TextEditingController chapterCtrl;

  @override
  void initState() {
    super.initState();
    subjectCtrl = TextEditingController(text: widget.row.subjectName);
    chapterCtrl = TextEditingController(text: widget.row.chapterName);
    subjectCtrl.addListener(_emit);
    chapterCtrl.addListener(_emit);
  }

  @override
  void didUpdateWidget(covariant _EditableTableRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.row.dirty && oldWidget.row.savedSubjectName != widget.row.savedSubjectName) {
      subjectCtrl.text = widget.row.subjectName;
    }
    if (!widget.row.dirty && oldWidget.row.savedChapterName != widget.row.savedChapterName) {
      chapterCtrl.text = widget.row.chapterName;
    }
  }

  void _emit() {
    widget.onChanged(subjectCtrl.text, chapterCtrl.text);
  }

  @override
  void dispose() {
    subjectCtrl.dispose();
    chapterCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final row = widget.row;
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
        color: row.dirty ? const Color(0xFFFFF7ED) : null,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: TextField(
              decoration: const InputDecoration(isDense: true, hintText: 'Subject name', border: OutlineInputBorder()),
              controller: subjectCtrl,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: TextField(
              decoration: const InputDecoration(isDense: true, hintText: 'Chapter name', border: OutlineInputBorder()),
              controller: chapterCtrl,
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 88,
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Save row',
                  onPressed: widget.saving ? null : widget.onSave,
                  icon: widget.saving
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : Icon(Icons.save_outlined, color: row.dirty ? Theme.of(context).colorScheme.primary : Colors.grey),
                ),
                IconButton(
                  tooltip: 'Delete',
                  onPressed: widget.saving ? null : widget.onDelete,
                  icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgramTile extends StatelessWidget {
  const _ProgramTile({
    required this.name,
    required this.selected,
    required this.onTap,
    this.year,
  });

  final String name;
  final String? year;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      selected: selected,
      selectedTileColor: const Color(0xFFEEF2FF),
      leading: Icon(Icons.folder_outlined, color: selected ? const Color(0xFF4F46E5) : null),
      title: Text(name, style: TextStyle(fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
      subtitle: year == null ? null : Text(year!, style: const TextStyle(fontSize: 12)),
      onTap: onTap,
    );
  }
}

class _QuickSubjectDialog extends StatefulWidget {
  const _QuickSubjectDialog({required this.teachers, required this.sections, required this.programName});

  final List<Map<String, dynamic>> teachers;
  final List<Map<String, dynamic>> sections;
  final String programName;

  @override
  State<_QuickSubjectDialog> createState() => _QuickSubjectDialogState();
}

class _QuickSubjectDialogState extends State<_QuickSubjectDialog> {
  final nameCtrl = TextEditingController();
  List<String> chapterNames = [];
  String? teacherId;
  final Set<String> sectionIds = {};

  @override
  void initState() {
    super.initState();
    teacherId = widget.teachers.isNotEmpty ? widget.teachers.first['id']?.toString() : null;
    for (final s in widget.sections) {
      final id = s['id']?.toString();
      if (id != null) sectionIds.add(id);
    }
  }

  @override
  void dispose() {
    nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('New subject · ${widget.programName}'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTextField(label: 'Subject name', controller: nameCtrl, isRequired: true, hintText: 'e.g. History'),
              const AppFormFieldGap(),
              ChapterListEditor(
                chapters: chapterNames,
                onChanged: (v) => setState(() => chapterNames = v),
              ),
              const AppFormFieldGap(),
              AppDropdownField<String?>(
                label: 'Teacher',
                value: teacherId,
                items: [
                  for (final t in widget.teachers)
                    DropdownMenuItem(value: t['id']?.toString(), child: Text(t['fullName']?.toString() ?? 'Teacher')),
                ],
                onChanged: (v) => setState(() => teacherId = v),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            if (nameCtrl.text.trim().isEmpty || teacherId == null || sectionIds.isEmpty) {
              showMessage(context, 'Subject name, teacher, and at least one batch are required.');
              return;
            }
            Navigator.pop(context, {
              'subjectName': nameCtrl.text.trim(),
              'weeklyPeriods': 6,
              'durationMinutes': 40,
              'maxMarks': 100,
              'passMarks': 33,
              'compulsory': true,
              'defaultTeacherId': teacherId,
              'sectionIds': sectionIds.toList(),
              'chapters': chapterNames,
            });
          },
          child: const Text('Create'),
        ),
      ],
    );
  }
}
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../api.dart';
import '../../../widgets.dart';
import '../school_theme.dart';
import 'classes_pages.dart';

/// Institute batches (backed by class sections): students, subjects, schedule.
class CoachingBatchesPage extends ConsumerStatefulWidget {
  const CoachingBatchesPage({super.key, this.coachingContext = false});

  /// True when opened from coaching home/sidebar (`/coaching/batches`).
  final bool coachingContext;

  @override
  ConsumerState<CoachingBatchesPage> createState() => _CoachingBatchesPageState();
}

class _CoachingBatchesPageState extends ConsumerState<CoachingBatchesPage> with ClassCatalogLoader {
  List<Map<String, dynamic>> batches = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() {
      loading = batches.isEmpty;
      error = null;
    });
    try {
      await loadCatalogBase();
      final rows = await ref.read(apiProvider).myClassCatalogBatches();
      if (!mounted) return;
      setState(() {
        batches = rows;
        loading = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = errorText(err);
      });
    }
  }

  String _batchLabel(Map<String, dynamic> b) {
    final display = b['displayName']?.toString();
    if (display != null && display.isNotEmpty) return display;
    return b['name']?.toString() ?? 'Batch';
  }

  Future<void> _createBatch() async {
    if (catalogClasses.isEmpty) {
      showMessage(context, 'Create a program/class first (e.g. NEET 2026).');
      context.push('/school/manage/classes/manage');
      return;
    }
    final saved = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _BatchEditorDialog(classes: catalogClasses, teachers: teachers),
    );
    if (saved == null) return;
    final classId = saved.remove('classId')?.toString();
    if (classId == null) return;
    try {
      await ref.read(apiProvider).createClassCatalogSection(classId, saved);
      await _reload();
      if (mounted) showMessage(context, 'Batch created.');
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SchoolTheme.pageBg,
      appBar: AppBar(
        leading: widget.coachingContext
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go('/home');
                  }
                },
              )
            : null,
        title: Text(widget.coachingContext ? 'Coaching batches' : 'Batch management'),
        actions: [
          if (catalogAdmin)
            TextButton.icon(
              onPressed: _createBatch,
              icon: const Icon(Icons.add),
              label: const Text('Create batch'),
            ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _reload,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  const Text(
                    'Batches group students, subjects, teachers, videos, tests and live classes. '
                    'A student can join more than one batch.',
                    style: TextStyle(color: Color(0xFF64748B)),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 12),
                    Text(error!, style: const TextStyle(color: SchoolTheme.absentRed)),
                  ],
                  const SizedBox(height: 16),
                  if (batches.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          children: [
                            Icon(Icons.groups_outlined, size: 48, color: SchoolTheme.teal),
                            const SizedBox(height: 12),
                            const Text('No batches yet', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
                            const SizedBox(height: 8),
                            const Text('Create NEET Morning, Evening or Weekend batches and enroll students.'),
                            if (catalogAdmin) ...[
                              const SizedBox(height: 16),
                              FilledButton(onPressed: _createBatch, child: const Text('Create batch')),
                            ],
                          ],
                        ),
                      ),
                    ),
                  for (final b in batches) _batchCard(context, b),
                ],
              ),
            ),
    );
  }

  Widget _batchCard(BuildContext context, Map<String, dynamic> b) {
    final schedule = [
      if ((b['scheduleSummary']?.toString() ?? '').isNotEmpty) b['scheduleSummary'],
      if ((b['scheduleDays']?.toString() ?? '').isNotEmpty) b['scheduleDays'],
    ].join(' · ');
    final subjects = (b['subjects'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        leading: CircleAvatar(
          backgroundColor: SchoolTheme.teal.withValues(alpha: 0.12),
          child: Icon(Icons.school_outlined, color: SchoolTheme.teal),
        ),
        title: Text(_batchLabel(b), style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(
          [
            b['className'],
            b['academicYear'],
            if (schedule.isNotEmpty) schedule,
            '${b['studentCount'] ?? 0} students · ${b['subjectCount'] ?? 0} subjects',
          ].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
        ),
        children: [
          if ((b['description']?.toString() ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Align(alignment: Alignment.centerLeft, child: Text(b['description'].toString())),
            ),
          if (subjects.isNotEmpty)
            ...subjects.map(
              (s) => ListTile(
                dense: true,
                leading: const Icon(Icons.menu_book_outlined, size: 20),
                title: Text(s['subjectName']?.toString() ?? 'Subject'),
                subtitle: Text(s['teacherName']?.toString() ?? ''),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Wrap(
              spacing: 8,
              children: [
                if (catalogAdmin)
                  TextButton(
                    onPressed: () => context.go(
                      '/school/manage/classes/sections?classId=${b['classId']}&sectionId=${b['id']}',
                    ),
                    child: const Text('Students & teachers'),
                  ),
                TextButton(
                  onPressed: () => context.go('/school/manage/classes/subjects?classId=${b['classId']}'),
                  child: const Text('Subjects'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BatchEditorDialog extends StatefulWidget {
  const _BatchEditorDialog({required this.classes, required this.teachers});

  final List<Map<String, dynamic>> classes;
  final List<Map<String, dynamic>> teachers;

  @override
  State<_BatchEditorDialog> createState() => _BatchEditorDialogState();
}

class _BatchEditorDialogState extends State<_BatchEditorDialog> {
  final codeCtrl = TextEditingController();
  final nameCtrl = TextEditingController();
  final scheduleCtrl = TextEditingController();
  final daysCtrl = TextEditingController();
  final descCtrl = TextEditingController();
  final capCtrl = TextEditingController(text: '40');
  String? classId;
  String? teacherId;

  @override
  void initState() {
    super.initState();
    classId = widget.classes.isNotEmpty ? widget.classes.first['id']?.toString() : null;
  }

  @override
  void dispose() {
    codeCtrl.dispose();
    nameCtrl.dispose();
    scheduleCtrl.dispose();
    daysCtrl.dispose();
    descCtrl.dispose();
    capCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Create batch'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppDropdownField<String>(
                label: 'Program / class',
                value: classId,
                items: [
                  for (final c in widget.classes)
                    DropdownMenuItem(value: c['id'].toString(), child: Text(c['name']?.toString() ?? 'Class')),
                ],
                onChanged: (v) => setState(() => classId = v),
              ),
              const AppFormFieldGap(),
              AppTextField(label: 'Batch code', controller: codeCtrl, hintText: 'MORNING', isRequired: true),
              const AppFormFieldGap(),
              AppTextField(label: 'Batch title', controller: nameCtrl, hintText: 'NEET Morning Batch', isRequired: true),
              const AppFormFieldGap(),
              AppTextField(label: 'Class time', controller: scheduleCtrl, hintText: '7:00 AM – 10:00 AM'),
              const AppFormFieldGap(),
              AppTextField(label: 'Days', controller: daysCtrl, hintText: 'Mon–Fri'),
              const AppFormFieldGap(),
              AppTextField(label: 'Max students', controller: capCtrl, keyboardType: TextInputType.number),
              const AppFormFieldGap(),
              AppDropdownField<String?>(
                label: 'Batch coordinator (optional)',
                value: teacherId,
                hint: const Text('None'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('None')),
                  for (final t in widget.teachers)
                    DropdownMenuItem(value: t['id'].toString(), child: Text(t['fullName']?.toString() ?? 'Teacher')),
                ],
                onChanged: (v) => setState(() => teacherId = v),
              ),
              const AppFormFieldGap(),
              AppTextField(label: 'Notes', controller: descCtrl, maxLines: 2),
            ],
          ),
        ),
      ),
      actions: classesDialogActions(
        context: context,
        onCancel: () => Navigator.pop(context),
        onConfirm: () {
          if (classId == null || codeCtrl.text.trim().isEmpty || nameCtrl.text.trim().isEmpty) return;
          Navigator.pop(context, {
            'classId': classId,
            'name': codeCtrl.text.trim().length > 64 ? codeCtrl.text.trim().substring(0, 64) : codeCtrl.text.trim(),
            'displayName': nameCtrl.text.trim(),
            'scheduleSummary': scheduleCtrl.text.trim(),
            'scheduleDays': daysCtrl.text.trim(),
            'description': descCtrl.text.trim(),
            'maxCapacity': int.tryParse(capCtrl.text.trim()) ?? 40,
            'classTeacherId': teacherId,
            'status': 'ACTIVE',
          });
        },
      ),
    );
  }
}
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../api.dart';
import '../../../format.dart';
import '../../../widgets.dart';
import '../school_theme.dart';
import 'batch_assign_dialog.dart';
import 'classes_pages.dart';

const _weekdayOptions = <String, String>{
  'Mon': 'Monday',
  'Tue': 'Tuesday',
  'Wed': 'Wednesday',
  'Thu': 'Thursday',
  'Fri': 'Friday',
  'Sat': 'Saturday',
  'Sun': 'Sunday',
};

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
  List<Map<String, dynamic>> studentUsers = [];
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
      if (catalogAdmin) {
        loadStudentAccounts(ref.read(apiProvider), schoolWide: true).then((users) {
          if (mounted) setState(() => studentUsers = users);
        }).catchError((_) {});
      }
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
                    onPressed: () async {
                      final ok = await showBatchAssignDialog(
                        context: context,
                        ref: ref,
                        sectionId: b['id'].toString(),
                        batchLabel: _batchLabel(b),
                        teachers: teachers,
                        students: studentUsers,
                      );
                      if (ok) await _reload();
                    },
                    child: const Text('Assign teachers & students'),
                  ),
                if (catalogAdmin)
                  TextButton(
                    onPressed: () => context.go(
                      '/school/manage/classes/sections?classId=${b['classId']}&sectionId=${b['id']}',
                    ),
                    child: const Text('Section details'),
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
  final descCtrl = TextEditingController();
  final capCtrl = TextEditingController(text: '40');
  String? classId;
  String? teacherId;
  TimeOfDay? startTime;
  TimeOfDay? endTime;
  final Set<String> selectedDays = {};
  final Set<String> offDays = {};
  DateTime? batchStartDate;
  DateTime? batchEndDate;

  Set<String> get _activeClassDays {
    final order = _weekdayOptions.keys.toList();
    return order.where((d) => selectedDays.contains(d) && !offDays.contains(d)).toSet();
  }

  @override
  void dispose() {
    codeCtrl.dispose();
    nameCtrl.dispose();
    descCtrl.dispose();
    capCtrl.dispose();
    super.dispose();
  }

  String _timeLabel(TimeOfDay? t) {
    if (t == null) return 'Tap to set';
    return formatClockTime('${t.hour}:${t.minute.toString().padLeft(2, '0')}');
  }

  String _buildScheduleSummary() {
    if (startTime == null && endTime == null) return '';
    if (startTime != null && endTime != null) {
      return '${_timeLabel(startTime)} – ${_timeLabel(endTime)}';
    }
    return _timeLabel(startTime ?? endTime);
  }

  String _buildScheduleDays() {
    final active = _activeClassDays;
    if (active.isEmpty) return '';
    final order = _weekdayOptions.keys.toList();
    return order.where(active.contains).join(' · ');
  }

  String _buildDescription() {
    final parts = <String>[];
    if (batchStartDate != null && batchEndDate != null) {
      parts.add('Runs ${formatLongDate(batchStartDate!)} to ${formatLongDate(batchEndDate!)}');
    } else if (batchStartDate != null) {
      parts.add('From ${formatLongDate(batchStartDate!)}');
    } else if (batchEndDate != null) {
      parts.add('Until ${formatLongDate(batchEndDate!)}');
    }
    if (offDays.isNotEmpty) {
      final order = _weekdayOptions.keys.toList();
      parts.add('Weekly off: ${order.where(offDays.contains).join(' · ')}');
    }
    final notes = descCtrl.text.trim();
    if (notes.isNotEmpty) parts.add(notes);
    return parts.join('\n\n');
  }

  Future<void> _pickClassTime() async {
    final start = await showTimePicker(
      context: context,
      initialTime: startTime ?? const TimeOfDay(hour: 9, minute: 0),
      helpText: 'Class starts at',
      cancelText: 'Cancel',
      confirmText: 'Next',
    );
    if (start == null || !mounted) return;
    final end = await showTimePicker(
      context: context,
      initialTime: endTime ?? TimeOfDay(hour: (start.hour + 2) % 24, minute: start.minute),
      helpText: 'Class ends at',
      cancelText: 'Back',
      confirmText: 'Done',
    );
    if (!mounted) return;
    setState(() {
      startTime = start;
      if (end != null) endTime = end;
    });
  }

  Future<void> _pickTime({required bool start}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: (start ? startTime : endTime) ?? TimeOfDay.now(),
      helpText: start ? 'Batch start time' : 'Batch end time',
      cancelText: 'Cancel',
      confirmText: 'OK',
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (start) {
        startTime = picked;
      } else {
        endTime = picked;
      }
    });
  }

  Future<void> _pickDate({required bool start}) async {
    final initial = (start ? batchStartDate : batchEndDate) ?? DateTime.now();
    final first = DateTime(2020, 1, 1);
    final last = DateTime(2100, 12, 31);
    final picked = await showDatePicker(
      context: context,
      firstDate: start ? first : (batchStartDate ?? first),
      lastDate: last,
      initialDate: initial.isBefore(first) ? first : initial,
      helpText: start ? 'From date' : 'To date',
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (start) {
        batchStartDate = DateTime(picked.year, picked.month, picked.day);
        if (batchEndDate != null && batchEndDate!.isBefore(batchStartDate!)) {
          batchEndDate = null;
        }
      } else {
        batchEndDate = DateTime(picked.year, picked.month, picked.day);
        if (batchStartDate != null && batchEndDate!.isBefore(batchStartDate!)) {
          showMessage(context, 'End date cannot be before start date.');
          batchEndDate = null;
        }
      }
    });
  }

  void _toggleClassDay(String day, bool on) {
    setState(() {
      if (on) {
        offDays.remove(day);
        selectedDays.add(day);
      } else {
        selectedDays.remove(day);
      }
    });
  }

  void _toggleOffDay(String day, bool on) {
    setState(() {
      if (on) {
        selectedDays.remove(day);
        offDays.add(day);
      } else {
        offDays.remove(day);
      }
    });
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: SchoolTheme.navy)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final schedulePreview = [
      if (_buildScheduleSummary().isNotEmpty) _buildScheduleSummary(),
      if (_buildScheduleDays().isNotEmpty) _buildScheduleDays(),
      if (offDays.isNotEmpty) 'Off: ${offDays.join(', ')}',
    ].join(' · ');

    return AlertDialog(
      title: const Text('Create batch'),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppDropdownField<String?>(
                label: 'Program / class',
                value: classId,
                hint: const Text('Choose program'),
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
              const SizedBox(height: 16),
              _sectionTitle('Class time'),
              InkWell(
                onTap: _pickClassTime,
                borderRadius: BorderRadius.circular(8),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Class time',
                    hintText: 'Tap to open clock',
                    border: OutlineInputBorder(),
                    suffixIcon: Icon(Icons.access_time),
                  ),
                  child: Text(
                    startTime == null || endTime == null
                        ? 'Choose start and end time'
                        : _buildScheduleSummary(),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: startTime != null && endTime != null ? FontWeight.w600 : FontWeight.normal,
                      color: startTime == null ? const Color(0xFF94A3B8) : null,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  TextButton(onPressed: () => _pickTime(start: true), child: const Text('Change start only')),
                  TextButton(onPressed: () => _pickTime(start: false), child: const Text('Change end only')),
                ],
              ),
              const SizedBox(height: 10),
              _sectionTitle('Class days'),
              const Text(
                'Select which days this batch meets. Use shortcuts or tap each day.',
                style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final e in _weekdayOptions.entries)
                    FilterChip(
                      label: Text(e.key),
                      tooltip: e.value,
                      selected: _activeClassDays.contains(e.key),
                      onSelected: (on) => _toggleClassDay(e.key, on),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: () => setState(() {
                      offDays.removeWhere((d) => ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'].contains(d));
                      for (final d in ['Mon', 'Tue', 'Wed', 'Thu', 'Fri']) {
                        selectedDays.add(d);
                      }
                    }),
                    child: const Text('Mon–Fri'),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      offDays.clear();
                      selectedDays.addAll(_weekdayOptions.keys);
                    }),
                    child: const Text('All days'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _sectionTitle('Weekly off days'),
              const Text(
                'Mark days with no class (e.g. Sunday). These are excluded even if selected above.',
                style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final e in _weekdayOptions.entries)
                    FilterChip(
                      label: Text('${e.key} off'),
                      tooltip: 'No class on ${e.value}',
                      selected: offDays.contains(e.key),
                      selectedColor: SchoolTheme.absentRed.withValues(alpha: 0.2),
                      checkmarkColor: SchoolTheme.absentRed,
                      onSelected: (on) => _toggleOffDay(e.key, on),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              _sectionTitle('Batch period'),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => _pickDate(start: true),
                      borderRadius: BorderRadius.circular(8),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'From date',
                          border: OutlineInputBorder(),
                          suffixIcon: Icon(Icons.calendar_today_outlined, size: 20),
                        ),
                        child: Text(
                          batchStartDate == null ? 'Choose date' : formatLongDate(batchStartDate!),
                          style: TextStyle(
                            color: batchStartDate == null ? const Color(0xFF94A3B8) : null,
                            fontWeight: batchStartDate != null ? FontWeight.w600 : null,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: InkWell(
                      onTap: () => _pickDate(start: false),
                      borderRadius: BorderRadius.circular(8),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'To date',
                          border: OutlineInputBorder(),
                          suffixIcon: Icon(Icons.calendar_today_outlined, size: 20),
                        ),
                        child: Text(
                          batchEndDate == null ? 'Choose date' : formatLongDate(batchEndDate!),
                          style: TextStyle(
                            color: batchEndDate == null ? const Color(0xFF94A3B8) : null,
                            fontWeight: batchEndDate != null ? FontWeight.w600 : null,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (schedulePreview.isNotEmpty) ...[
                const SizedBox(height: 8),
                Card(
                  color: SchoolTheme.teal.withValues(alpha: 0.08),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Icon(Icons.preview_outlined, size: 20, color: SchoolTheme.teal),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            schedulePreview,
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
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
              AppTextField(label: 'Notes (optional)', controller: descCtrl, maxLines: 2, hintText: 'Room, exam target, etc.'),
            ],
          ),
        ),
      ),
      actions: classesDialogActions(
        context: context,
        onCancel: () => Navigator.pop(context),
        onConfirm: () {
          if (classId == null) {
            showMessage(context, 'Choose a program for this batch.');
            return;
          }
          if (codeCtrl.text.trim().isEmpty || nameCtrl.text.trim().isEmpty) return;
          if (_activeClassDays.isEmpty) {
            showMessage(context, 'Select at least one class day (not marked as off).');
            return;
          }
          if (startTime == null || endTime == null) {
            showMessage(context, 'Tap Class time and choose start and end on the clock.');
            return;
          }
          if (batchStartDate == null || batchEndDate == null) {
            showMessage(context, 'Choose From date and To date for this batch.');
            return;
          }
          Navigator.pop(context, {
            'classId': classId,
            'name': codeCtrl.text.trim().length > 64 ? codeCtrl.text.trim().substring(0, 64) : codeCtrl.text.trim(),
            'displayName': nameCtrl.text.trim(),
            'scheduleSummary': _buildScheduleSummary(),
            'scheduleDays': _buildScheduleDays(),
            'description': _buildDescription(),
            'maxCapacity': int.tryParse(capCtrl.text.trim()) ?? 40,
            'classTeacherId': teacherId,
            'status': 'ACTIVE',
          });
        },
      ),
    );
  }
}
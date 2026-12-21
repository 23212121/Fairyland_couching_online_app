import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../api.dart';
import '../../../format.dart';
import '../../../session.dart';
import '../../../widgets.dart';
import '../school_theme.dart';

class TeacherAssignmentPage extends ConsumerStatefulWidget {
  const TeacherAssignmentPage({super.key});

  @override
  ConsumerState<TeacherAssignmentPage> createState() => _TeacherAssignmentPageState();
}

class _TeacherAssignmentPageState extends ConsumerState<TeacherAssignmentPage> {
  List<Map<String, dynamic>> rows = [];
  List<Map<String, dynamic>> requests = [];
  List<Map<String, dynamic>> teachers = [];
  List<Map<String, dynamic>> catalogClasses = [];
  Map<String, dynamic> settings = {};
  bool loading = true;
  String? error;
  String query = '';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = rows.isEmpty;
      error = null;
    });
    final api = ref.read(apiProvider);
    var timetable = <String, dynamic>{};
    var pending = <Map<String, dynamic>>[];
    var staff = <Map<String, dynamic>>[];
    var classes = <Map<String, dynamic>>[];
    var cfg = <String, dynamic>{};
    String? loadError;
    try {
      timetable = await api.assignmentTimetable();
    } catch (err) {
      loadError = errorText(err);
    }
    try {
      pending = await api.assignmentRequests();
    } catch (_) {}
    try {
      staff = await api.classCatalogTeachers();
    } catch (_) {}
    try {
      classes = await api.classCatalogClasses();
    } catch (_) {}
    try {
      cfg = await api.assignmentSettings();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      rows = [
        for (final item in timetable['assignments'] as List? ?? [])
          if (item is Map) Map<String, dynamic>.from(item),
      ];
      requests = pending;
      teachers = staff;
      catalogClasses = classes;
      settings = cfg;
      error = loadError;
      loading = false;
    });
  }

  List<Map<String, dynamic>> get filtered {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return rows;
    return rows.where((row) {
      return '${row['teacherName']} ${row['subjectName']} ${row['className']} ${row['sectionName']}'.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _assign({Map<String, dynamic>? conflict}) async {
    if (teachers.isEmpty) {
      showMessage(context, 'No teachers found. Add a teacher account first.');
      return;
    }
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _AssignDialog(
        teachers: teachers,
        catalogClasses: catalogClasses,
        existing: rows,
        conflict: conflict,
      ),
    );
    if (saved == true) await load();
  }

  Future<void> _reschedule(Map<String, dynamic> row) async {
    var startTime = _clock(row['startTime']?.toString() ?? '09:00');
    var endTime = _clock(row['endTime']?.toString() ?? '10:00');
    if (startTime.isEmpty) startTime = '09:00';
    if (endTime.isEmpty) endTime = '10:00';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Reschedule class'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${row['teacherName']} · ${row['className']} · ${row['subjectName']}'),
              const SizedBox(height: 12),
              AppDropdownField<String>(
                label: 'Start',
                value: startTime,
                items: _clockItems(startTime),
                onChanged: (value) => setLocal(() => startTime = value ?? startTime),
              ),
              AppDropdownField<String>(
                label: 'End',
                value: endTime,
                items: _clockItems(endTime),
                onChanged: (value) => setLocal(() => endTime = value ?? endTime),
              ),
              const SizedBox(height: 8),
              const Text('The previous timing is kept in history. Students and the teacher are notified after you confirm.'),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Confirm update')),
          ],
        ),
      ),
    );
    if (confirmed != true) return;
    try {
      final result = await ref.read(apiProvider).rescheduleAssignment(row['id'].toString(), {
        'startTime': startTime,
        'endTime': endTime,
        'days': row['days'],
        'confirm': true,
      });
      if (!mounted) return;
      if (result['saved'] != true && result['conflict'] != null) {
        showMessage(context, result['message']?.toString() ?? 'New timing still conflicts');
        return;
      }
      showMessage(context, result['message']?.toString() ?? 'Updated');
      await load();
    } catch (err) {
      try {
        final api = ref.read(apiProvider);
        await api.deleteClassPeriod(row['id'].toString());
        await api.addClassPeriod(
          row['teacherId'].toString(),
          row['subjectName']?.toString() ?? 'Subject',
          row['className']?.toString() ?? 'Class',
          startTime,
          endTime,
          sectionName: row['sectionName']?.toString(),
          days: row['days']?.toString(),
          room: row['room']?.toString(),
        );
        if (!mounted) return;
        showMessage(context, 'Updated');
        await load();
      } catch (_) {
        if (mounted) showMessage(context, errorText(err));
      }
    }
  }

  Future<void> _remove(Map<String, dynamic> row) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove assignment'),
        content: Text('Remove ${row['subjectName']} for ${row['className']}? The previous schedule stays in history.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(apiProvider).removeAssignment(row['id'].toString());
      await load();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    if (!isAdmin(session.role)) {
      return const EmptyView(title: 'Admin only', detail: 'Teacher assignment is managed by administrators.');
    }
    if (loading && rows.isEmpty) return const Center(child: CircularProgressIndicator());
    return ColoredBox(
      color: const Color(0xFFF8FAFC),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Teacher assignment', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: SchoolTheme.navy)),
                    const Text('One teacher can take several classes if timings do not overlap.', style: TextStyle(color: Color(0xFF64748B))),
                  ],
                ),
              ),
              FilledButton.icon(onPressed: _assign, icon: const Icon(Icons.add), label: const Text('Assign class')),
            ],
          ),
          if (error != null) ...[const SizedBox(height: 8), Text(error!, style: const TextStyle(color: AppColors.error))],
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              _chip('Self-assign', settings['allowSelfAssign'] == true ? 'On' : 'Off'),
              _chip('Admin approval', settings['requireAdminApproval'] == true ? 'Required' : 'Instant'),
              _chip('Max classes', '${settings['maxClassesPerTeacher'] ?? 8}'),
              _chip('Max hours / day', '${settings['maxHoursPerDay'] ?? 6}'),
              TextButton(onPressed: _editSettings, child: const Text('Change rules')),
            ],
          ),
          if (requests.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('Pending teacher requests', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            for (final row in requests)
              Card(
                child: ListTile(
                  title: Text('${row['teacherName']} · ${row['subjectName']}'),
                  subtitle: Text('${row['className']} ${row['sectionName'] ?? ''} · ${row['startTime']}–${row['endTime']}'),
                  trailing: Wrap(
                    children: [
                      TextButton(onPressed: () => _review(row, 'REJECT'), child: const Text('Reject')),
                      FilledButton(onPressed: () => _review(row, 'APPROVE'), child: const Text('Approve')),
                    ],
                  ),
                ),
              ),
          ],
          const SizedBox(height: 16),
          AppTextField(
            hintText: 'Search teacher, subject or class',
            prefixIconData: Icons.search,
            onChanged: (value) => setState(() => query = value),
          ),
          const SizedBox(height: 12),
          if (filtered.isEmpty)
            const Card(
              child: ListTile(
                title: Text('No class assignments yet'),
                subtitle: Text('Use Assign class to place a teacher on a class, section and subject.'),
              ),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                columns: const [
                  DataColumn(label: Text('Teacher')),
                  DataColumn(label: Text('Subject')),
                  DataColumn(label: Text('Class')),
                  DataColumn(label: Text('Section')),
                  DataColumn(label: Text('Days')),
                  DataColumn(label: Text('Start')),
                  DataColumn(label: Text('End')),
                  DataColumn(label: Text('Duration')),
                  DataColumn(label: Text('Status')),
                  DataColumn(label: Text('Action')),
                ],
                rows: [
                  for (final row in filtered)
                    DataRow(
                      cells: [
                        DataCell(Text(row['teacherName']?.toString() ?? '')),
                        DataCell(Text(row['subjectName']?.toString() ?? '')),
                        DataCell(Text(row['className']?.toString() ?? '')),
                        DataCell(Text(row['sectionName']?.toString() ?? '—')),
                        DataCell(Text(row['days']?.toString() ?? '')),
                        DataCell(Text(row['startTime']?.toString() ?? '')),
                        DataCell(Text(row['endTime']?.toString() ?? '')),
                        DataCell(Text('${row['durationMinutes'] ?? 0} min')),
                        DataCell(Text(row['status']?.toString() ?? 'ACTIVE')),
                        DataCell(
                          PopupMenuButton<String>(
                            key: ValueKey('assignment-menu-${row['id']}'),
                            onSelected: (value) {
                              if (value == 'reschedule') _reschedule(row);
                              if (value == 'remove') _remove(row);
                            },
                            itemBuilder: (context) => const [
                              PopupMenuItem(value: 'reschedule', child: Text('Reschedule')),
                              PopupMenuItem(value: 'remove', child: Text('Remove')),
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _chip(String label, String value) {
    return Chip(label: Text('$label · $value'));
  }

  Future<void> _review(Map<String, dynamic> row, String decision) async {
    try {
      await ref.read(apiProvider).reviewAssignmentRequest(row['id'].toString(), decision);
      await load();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> _editSettings() async {
    var allow = settings['allowSelfAssign'] == true;
    var approval = settings['requireAdminApproval'] != false;
    final maxClasses = TextEditingController(text: '${settings['maxClassesPerTeacher'] ?? 8}');
    final maxHours = TextEditingController(text: '${settings['maxHoursPerDay'] ?? 6}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Assignment rules'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(title: const Text('Allow teacher self-assignment'), value: allow, onChanged: (v) => setLocal(() => allow = v)),
              SwitchListTile(title: const Text('Require admin approval'), value: approval, onChanged: (v) => setLocal(() => approval = v)),
              AppTextField(label: 'Maximum classes per teacher', controller: maxClasses, keyboardType: TextInputType.number),
              AppTextField(label: 'Maximum teaching hours per day', controller: maxHours, keyboardType: TextInputType.number),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(apiProvider).saveAssignmentSettings({
        'allowSelfAssign': allow,
        'requireAdminApproval': approval,
        'maxClassesPerTeacher': int.tryParse(maxClasses.text) ?? 8,
        'maxHoursPerDay': int.tryParse(maxHours.text) ?? 6,
      });
      await load();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }
}

class _AssignDialog extends ConsumerStatefulWidget {
  const _AssignDialog({
    required this.teachers,
    required this.catalogClasses,
    this.existing = const [],
    this.conflict,
  });

  final List<Map<String, dynamic>> teachers;
  final List<Map<String, dynamic>> catalogClasses;
  final List<Map<String, dynamic>> existing;
  final Map<String, dynamic>? conflict;

  @override
  ConsumerState<_AssignDialog> createState() => _AssignDialogState();
}

class _AssignDialogState extends ConsumerState<_AssignDialog> {
  String? teacherId;
  String? classId;
  String? sectionId;
  String? subjectId;
  List<Map<String, dynamic>> sections = [];
  List<Map<String, dynamic>> subjects = [];
  String startTime = '09:00';
  String endTime = '10:00';
  final room = TextEditingController();
  final days = <String>{'MON', 'TUE', 'WED', 'THU', 'FRI'};
  Map<String, dynamic>? conflict;
  bool saving = false;
  bool loadingCatalog = false;
  String? otherTeacherId;
  String rescheduleStartTime = '11:00';
  String rescheduleEndTime = '12:00';

  @override
  void initState() {
    super.initState();
    if (widget.teachers.isNotEmpty) teacherId = widget.teachers.first['id']?.toString();
    conflict = widget.conflict;
    _applyFreeSlot();
    if (widget.catalogClasses.isNotEmpty) {
      classId = widget.catalogClasses.first['id']?.toString();
      _loadClassDetail();
    }
  }

  void _applyFreeSlot() {
    final slot = _nextFreeSlot(teacherId, widget.existing);
    startTime = slot.$1;
    endTime = slot.$2;
  }

  @override
  void dispose() {
    room.dispose();
    super.dispose();
  }

  Future<void> _loadClassDetail() async {
    final id = classId;
    if (id == null) return;
    setState(() => loadingCatalog = true);
    List<Map<String, dynamic>> nextSections = [];
    List<Map<String, dynamic>> nextSubjects = [];
    try {
      nextSections = await ref.read(apiProvider).classCatalogSections(id);
      nextSubjects = await ref.read(apiProvider).classCatalogSubjects(id);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      sections = nextSections;
      subjects = nextSubjects;
      sectionId = sections.isNotEmpty ? sections.first['id']?.toString() : null;
      subjectId = subjects.isNotEmpty ? subjects.first['id']?.toString() : null;
      loadingCatalog = false;
    });
  }

  String? get _className {
    for (final row in widget.catalogClasses) {
      if (row['id']?.toString() == classId) return row['name']?.toString();
    }
    return null;
  }

  String? get _sectionName {
    for (final row in sections) {
      if (row['id']?.toString() == sectionId) return row['name']?.toString();
    }
    return null;
  }

  String? get _subjectName {
    for (final row in subjects) {
      if (row['id']?.toString() == subjectId) return row['subjectName']?.toString();
    }
    return null;
  }

  Future<void> _save({bool replace = false}) async {
    final tid = teacherId;
    final className = _className?.trim();
    final subjectName = _subjectName?.trim();
    if (tid == null) {
      showMessage(context, 'Choose a teacher');
      return;
    }
    if (className == null || className.isEmpty) {
      showMessage(context, 'Choose a class from the catalog');
      return;
    }
    if (subjectName == null || subjectName.isEmpty) {
      showMessage(context, 'Choose a subject for this class');
      return;
    }
    final startClock = _clock(startTime).isEmpty ? '09:00' : _clock(startTime);
    final endClock = _clock(endTime).isEmpty ? '10:00' : _clock(endTime);
    setState(() => saving = true);
    try {
      try {
        final check = await ref.read(apiProvider).checkClassCatalogTeacherSchedule(
              teacherId: tid,
              startTime: startClock,
              endTime: endClock,
            );
        if (check['conflict'] == true && conflict == null) {
          if (!mounted) return;
          setState(() => saving = false);
          showMessage(context, check['message']?.toString() ?? 'That time overlaps another class. Choose a free slot.');
          return;
        }
      } catch (_) {}
      final result = await ref.read(apiProvider).saveAssignment({
        'teacherId': tid,
        if (subjectId != null) 'subjectId': subjectId,
        'subjectName': subjectName,
        'className': className,
        'sectionName': _sectionName,
        'days': days.join(','),
        'startTime': startClock,
        'endTime': endClock,
        'room': room.text.trim(),
        if (replace && conflict?['existingId'] != null) 'replacePeriodId': conflict!['existingId'],
        if (replace) 'confirmReplace': true,
        if (otherTeacherId != null) 'otherTeacherId': otherTeacherId,
        if (replace) 'rescheduleStart': _clock(rescheduleStartTime),
        if (replace) 'rescheduleEnd': _clock(rescheduleEndTime),
      });
      if (!mounted) return;
      if (result['saved'] == true) {
        Navigator.pop(context, true);
        return;
      }
      setState(() {
        conflict = result['conflict'] is Map ? Map<String, dynamic>.from(result['conflict'] as Map) : null;
        saving = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() => saving = false);
      showMessage(context, errorText(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(conflict == null ? 'Assign class' : 'Scheduling conflict detected'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (conflict != null) ...[
                Text('Teacher: ${conflict!['teacherName']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text('Existing: ${conflict!['existingClass']} ${conflict!['existingSubject']} ${conflict!['existingStart']}–${conflict!['existingEnd']}'),
                Text('New: ${conflict!['proposedClass']} ${conflict!['proposedSubject']} ${conflict!['proposedStart']}–${conflict!['proposedEnd']}'),
                const SizedBox(height: 12),
                const Text('How would you like to resolve this?'),
                const SizedBox(height: 8),
                AppDropdownField<String>(
                  label: 'New time for previous class (start)',
                  value: rescheduleStartTime,
                  items: _clockItems(rescheduleStartTime),
                  onChanged: (value) => setState(() => rescheduleStartTime = value ?? rescheduleStartTime),
                ),
                AppDropdownField<String>(
                  label: 'New time for previous class (end)',
                  value: rescheduleEndTime,
                  items: _clockItems(rescheduleEndTime),
                  onChanged: (value) => setState(() => rescheduleEndTime = value ?? rescheduleEndTime),
                ),
                AppDropdownField<String>(
                  label: 'Or choose another teacher',
                  value: otherTeacherId ?? '',
                  items: [
                    const DropdownMenuItem(value: '', child: Text('Keep same teacher')),
                    for (final row in widget.teachers)
                      DropdownMenuItem(value: row['id']?.toString(), child: Text(row['fullName']?.toString() ?? '')),
                  ],
                  onChanged: (value) => setState(() => otherTeacherId = (value == null || value.isEmpty) ? null : value),
                ),
              ] else ...[
                AppDropdownField<String>(
                  key: const ValueKey('assign-teacher'),
                  label: 'Teacher',
                  value: teacherId,
                  isRequired: true,
                  items: [
                    for (final row in widget.teachers)
                      DropdownMenuItem(value: row['id']?.toString(), child: Text(row['fullName']?.toString() ?? '')),
                  ],
                  onChanged: (value) => setState(() {
                    teacherId = value;
                    _applyFreeSlot();
                  }),
                ),
                const AppFormFieldGap(),
                if (widget.catalogClasses.isEmpty)
                  const Text('Create a class in Class catalog first, then assign a teacher.')
                else ...[
                  AppDropdownField<String>(
                    key: const ValueKey('assign-class'),
                    label: 'Class',
                    value: classId,
                    isRequired: true,
                    items: [
                      for (final row in widget.catalogClasses)
                        DropdownMenuItem(value: row['id']?.toString(), child: Text(row['name']?.toString() ?? 'Class')),
                    ],
                    onChanged: (value) {
                      setState(() {
                        classId = value;
                        sectionId = null;
                        subjectId = null;
                        sections = [];
                        subjects = [];
                      });
                      _loadClassDetail();
                    },
                  ),
                  const AppFormFieldGap(),
                  AppDropdownField<String>(
                    key: ValueKey('assign-section-$classId'),
                    label: 'Section',
                    value: sectionId,
                    items: [
                      for (final row in sections)
                        DropdownMenuItem(value: row['id']?.toString(), child: Text(row['name']?.toString() ?? 'Section')),
                    ],
                    onChanged: (value) => setState(() => sectionId = value),
                  ),
                  const AppFormFieldGap(),
                  AppDropdownField<String>(
                    key: ValueKey('assign-subject-$classId'),
                    label: 'Subject',
                    value: subjectId,
                    isRequired: true,
                    items: [
                      for (final row in subjects)
                        DropdownMenuItem(value: row['id']?.toString(), child: Text(row['subjectName']?.toString() ?? 'Subject')),
                    ],
                    onChanged: (value) => setState(() => subjectId = value),
                  ),
                ],
                if (loadingCatalog) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
                const AppFormFieldGap(),
                AppDropdownField<String>(
                  key: const ValueKey('assign-start'),
                  label: 'Start time',
                  value: startTime,
                  isRequired: true,
                  items: _clockItems(startTime),
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() {
                      startTime = value;
                      final mins = _minutes(value) ?? 9 * 60;
                      endTime = _hhmm(mins + 60);
                    });
                  },
                ),
                AppDropdownField<String>(
                  key: const ValueKey('assign-end'),
                  label: 'End time',
                  value: endTime,
                  isRequired: true,
                  items: _clockItems(endTime),
                  onChanged: (value) => setState(() => endTime = value ?? endTime),
                ),
                AppTextField(key: const ValueKey('assign-room'), label: 'Room (optional)', controller: room),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final day in const ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT'])
                      FilterChip(
                        key: ValueKey('assign-day-$day'),
                        label: Text(day),
                        selected: days.contains(day),
                        onSelected: (on) => setState(() => on ? days.add(day) : days.remove(day)),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel assignment')),
        if (conflict != null)
          TextButton(
            onPressed: saving ? null : () => _save(replace: true),
            child: const Text('Change previous class timing'),
          ),
        FilledButton(
          onPressed: saving || loadingCatalog ? null : () => _save(),
          child: Text(conflict == null ? 'Assign' : 'Use selected option'),
        ),
      ],
    );
  }
}

String _clock(String raw) {
  final match = RegExp(r'(\d{1,2})\s*[:.]\s*(\d{2})').firstMatch(raw.trim());
  if (match == null) return raw.trim();
  return '${match.group(1)!.padLeft(2, '0')}:${match.group(2)}';
}

const _clockChoices = [
  '07:00', '07:30', '08:00', '08:30', '09:00', '09:30', '10:00', '10:30',
  '11:00', '11:30', '12:00', '12:30', '13:00', '13:30', '14:00', '14:30',
  '15:00', '15:30', '16:00', '16:30', '17:00', '17:30', '18:00', '18:30', '19:00',
];

List<DropdownMenuItem<String>> _clockItems([String? extra]) {
  final values = [..._clockChoices];
  if (extra != null && extra.isNotEmpty && !values.contains(extra)) values.add(extra);
  return [
    for (final time in values) DropdownMenuItem(value: time, child: Text(time)),
  ];
}

String _hhmm(int minutes) {
  final hour = (minutes ~/ 60) % 24;
  final min = minutes % 60;
  return '${hour.toString().padLeft(2, '0')}:${min.toString().padLeft(2, '0')}';
}

int? _minutes(String raw) {
  final match = RegExp(r'(\d{1,2})\s*[:.]\s*(\d{2})').firstMatch(raw.trim());
  if (match == null) return null;
  return int.parse(match.group(1)!) * 60 + int.parse(match.group(2)!);
}

(String, String) _nextFreeSlot(String? teacherId, List<Map<String, dynamic>> existing) {
  final taken = <({int start, int end})>[];
  for (final row in existing) {
    if (teacherId != null && row['teacherId']?.toString() != teacherId) continue;
    final start = _minutes(row['startTime']?.toString() ?? '');
    final end = _minutes(row['endTime']?.toString() ?? '');
    if (start == null || end == null || end <= start) continue;
    taken.add((start: start, end: end));
  }
  for (var hour = 8; hour <= 16; hour++) {
    final start = hour * 60;
    final end = start + 60;
    if (taken.any((slot) => start < slot.end && slot.start < end)) continue;
    return ('${hour.toString().padLeft(2, '0')}:00', '${(hour + 1).toString().padLeft(2, '0')}:00');
  }
  return ('09:00', '10:00');
}

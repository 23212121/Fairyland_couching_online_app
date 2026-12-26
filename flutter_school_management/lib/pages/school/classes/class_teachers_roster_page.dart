import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../api.dart';
import '../../../widgets.dart';
import '../school_dashboard_widgets.dart';
import '../school_theme.dart';
import 'classes_menu.dart';

class ClassTeachersRosterPage extends ConsumerStatefulWidget {
  const ClassTeachersRosterPage({super.key});

  @override
  ConsumerState<ClassTeachersRosterPage> createState() => _ClassTeachersRosterPageState();
}

class _ClassTeachersRosterPageState extends ConsumerState<ClassTeachersRosterPage> {
  final searchCtrl = TextEditingController();
  Timer? _debounce;

  String? classId;
  String? sectionId;
  String? subjectFilter;
  String? timeFilter;
  String? availabilityFilter;
  String? assignmentFilter;
  String? activeTile;
  String sort = 'name';
  String sortDir = 'asc';
  int page = 0;
  int pageSize = 25;

  List<Map<String, dynamic>> catalogClasses = [];
  List<Map<String, dynamic>> sections = [];
  List<Map<String, dynamic>> rows = [];
  Map<String, dynamic> stats = {};
  int totalPages = 0;
  int totalElements = 0;
  bool loading = true;
  String? error;
  final Set<String> selected = {};

  @override
  void initState() {
    super.initState();
    searchCtrl.addListener(_onSearchChanged);
    _bootstrap();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    searchCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      page = 0;
      _loadRoster();
    });
  }

  Future<void> _bootstrap() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      catalogClasses = await ref.read(apiProvider).classCatalogClasses();
      if (catalogClasses.isNotEmpty) {
        classId = catalogClasses.first['id']?.toString();
        await _loadSections();
      }
      await _loadRoster();
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        loading = false;
        rows = [];
      });
    }
  }

  Future<void> _loadSections() async {
    final id = classId;
    if (id == null) return;
    sections = await ref.read(apiProvider).classCatalogSections(id);
    if (sectionId != null && !sections.any((s) => s['id']?.toString() == sectionId)) {
      sectionId = null;
    }
  }

  Future<void> _loadRoster() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final data = await ref.read(apiProvider).classCatalogTeacherRoster(
            q: searchCtrl.text.trim(),
            classId: classId,
            sectionId: sectionId,
            subject: subjectFilter,
            timeSlot: timeFilter,
            availability: availabilityFilter,
            assignmentStatus: assignmentFilter,
            tile: activeTile,
            sort: sort,
            sortDir: sortDir,
            page: page,
            size: pageSize,
          );
      if (!mounted) return;
      setState(() {
        stats = Map<String, dynamic>.from(data['stats'] as Map? ?? {});
        rows = List<Map<String, dynamic>>.from(data['content'] as List? ?? []);
        totalPages = (data['totalPages'] as num?)?.toInt() ?? 0;
        totalElements = (data['totalElements'] as num?)?.toInt() ?? 0;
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

  void _selectTile(String? tile) {
    setState(() {
      activeTile = activeTile == tile ? null : tile;
      page = 0;
    });
    _loadRoster();
  }

  Future<void> _openAssignWizard({String? teacherUserId}) async {
    await showDialog<void>(
      context: context,
      useRootNavigator: true,
      builder: (context) => _TeacherAssignWizard(
        initialTeacherId: teacherUserId,
        catalogClasses: catalogClasses,
      ),
    );
    await _loadRoster();
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1100;
    return ColoredBox(
      color: const Color(0xFFF4F6F9),
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
        _rosterPageHeader(
          context,
          'Class Teachers',
          'Teacher directory and class allocation — separate people from assignments, days and timings.',
          actions: [
            OutlinedButton.icon(
              onPressed: () => context.go('${SchoolTheme.managePrefix}/teachers'),
              icon: const Icon(Icons.person_add_outlined),
              label: const Text('Add teacher'),
            ),
            FilledButton.icon(
              onPressed: () => _openAssignWizard(),
              icon: const Icon(Icons.assignment_ind_outlined),
              label: const Text('Assign to class'),
            ),
            OutlinedButton.icon(
              onPressed: () => context.go('${ClassesMenu.prefix}/timetable'),
              icon: const Icon(Icons.calendar_view_week_outlined),
              label: const Text('Manage timetable'),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: ResponsiveTileGrid(
            children: [
              _statTile('All teachers', '${stats['allTeachers'] ?? '—'}', Icons.groups_outlined, SchoolTheme.navy, null),
              _statTile('Assigned', '${stats['assigned'] ?? '—'}', Icons.check_circle_outline, SchoolTheme.teal, 'ASSIGNED'),
              _statTile('Available', '${stats['availableForAllocation'] ?? '—'}', Icons.event_available_outlined, SchoolTheme.presentGreen, 'AVAILABLE'),
              _statTile('Conflict', '${stats['conflicts'] ?? '—'}', Icons.warning_amber_rounded, Colors.red.shade700, 'CONFLICT'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              SizedBox(
                width: 260,
                child: AppTextField(
                  label: 'Search teachers',
                  controller: searchCtrl,
                  prefixIconData: Icons.search,
                  hintText: 'Name, ID, subject, class, email…',
                ),
              ),
              SizedBox(
                width: 180,
                child: AppDropdownField<String?>(
                  label: 'Class',
                  value: classId,
                  hint: const Text('All classes'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All classes')),
                    for (final c in catalogClasses) DropdownMenuItem(value: c['id'].toString(), child: Text(c['name']?.toString() ?? '')),
                  ],
                  onChanged: (v) async {
                    setState(() {
                      classId = v;
                      sectionId = null;
                      page = 0;
                    });
                    await _loadSections();
                    await _loadRoster();
                  },
                ),
              ),
              SizedBox(
                width: 140,
                child: AppDropdownField<String?>(
                  label: 'Section',
                  value: sectionId,
                  hint: const Text('All'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All')),
                    for (final s in sections) DropdownMenuItem(value: s['id'].toString(), child: Text(s['name']?.toString() ?? '')),
                  ],
                  onChanged: (v) {
                    setState(() {
                      sectionId = v;
                      page = 0;
                    });
                    _loadRoster();
                  },
                ),
              ),
              SizedBox(
                width: 150,
                child: AppDropdownField<String?>(
                  label: 'Availability',
                  value: availabilityFilter,
                  hint: const Text('All'),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('All')),
                    DropdownMenuItem(value: 'AVAILABLE', child: Text('Available')),
                    DropdownMenuItem(value: 'BUSY', child: Text('Busy')),
                  ],
                  onChanged: (v) {
                    setState(() {
                      availabilityFilter = v;
                      page = 0;
                    });
                    _loadRoster();
                  },
                ),
              ),
              SizedBox(
                width: 170,
                child: AppDropdownField<String?>(
                  label: 'Assignment',
                  value: assignmentFilter,
                  hint: const Text('All'),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('All')),
                    DropdownMenuItem(value: 'ASSIGNED', child: Text('Assigned')),
                    DropdownMenuItem(value: 'PARTIALLY_ASSIGNED', child: Text('Partially assigned')),
                    DropdownMenuItem(value: 'UNASSIGNED', child: Text('Unassigned')),
                  ],
                  onChanged: (v) {
                    setState(() {
                      assignmentFilter = v;
                      page = 0;
                    });
                    _loadRoster();
                  },
                ),
              ),
              SizedBox(
                width: 120,
                child: AppDropdownField<int>(
                  label: 'Rows',
                  value: pageSize,
                  isRequired: true,
                  items: const [
                    DropdownMenuItem(value: 25, child: Text('25')),
                    DropdownMenuItem(value: 50, child: Text('50')),
                    DropdownMenuItem(value: 100, child: Text('100')),
                  ],
                  onChanged: (v) {
                    setState(() {
                      pageSize = v ?? 25;
                      page = 0;
                    });
                    _loadRoster();
                  },
                ),
              ),
            ],
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                EmptyView(
                  title: 'Could not load class teachers',
                  detail: error!,
                ),
                const SizedBox(height: 8),
                FilledButton(onPressed: _bootstrap, child: const Text('Retry')),
              ],
            ),
          ),
              ],
            ),
          ),
          if (loading)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            SliverPadding(
              padding: const EdgeInsets.all(20),
              sliver: SliverToBoxAdapter(
                child: _RosterTable(
                  rows: rows,
                  wide: wide,
                  selected: selected,
                  onToggle: (id, on) => setState(() {
                    if (on) {
                      selected.add(id);
                    } else {
                      selected.remove(id);
                    }
                  }),
                  onSort: (field) {
                    setState(() {
                      if (sort == field) {
                        sortDir = sortDir == 'asc' ? 'desc' : 'asc';
                      } else {
                        sort = field;
                        sortDir = 'asc';
                      }
                      page = 0;
                    });
                    _loadRoster();
                  },
                  onView: (row) => _showTeacherDetail(row),
                  onAssign: (row) => _openAssignWizard(teacherUserId: row['teacherUserId']?.toString()),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      onPressed: page > 0
                          ? () {
                              page--;
                              _loadRoster();
                            }
                          : null,
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Text('$totalElements teachers · page ${page + 1} / ${totalPages == 0 ? 1 : totalPages}'),
                    IconButton(
                      onPressed: page + 1 < totalPages
                          ? () {
                              page++;
                              _loadRoster();
                            }
                          : null,
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statTile(String label, String value, IconData icon, Color color, String? tile) {
    final selected = activeTile == tile || (tile == null && activeTile == null);
    return Material(
      color: selected ? color.withValues(alpha: 0.08) : Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () => _selectTile(tile),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? color : Colors.grey.shade200),
          ),
          child: Row(
            children: [
              Icon(icon, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
                    Text(label, style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showTeacherDetail(Map<String, dynamic> row) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(row['fullName']?.toString() ?? 'Teacher'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('ID: ${row['teacherCode']}'),
              Text('Email: ${row['email'] ?? '—'}'),
              Text('Qualification: ${row['qualification'] ?? '—'}'),
              Text('Subject: ${row['primarySubject']}'),
              Text('Classes: ${row['classSections']}'),
              Text('Timing: ${row['classTiming']}'),
              Text('Status: ${row['assignmentStatus']} · ${row['availability']}'),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
      ),
    );
  }
}

class _RosterTable extends StatelessWidget {
  const _RosterTable({
    required this.rows,
    required this.wide,
    required this.selected,
    required this.onToggle,
    required this.onSort,
    required this.onView,
    required this.onAssign,
  });

  final List<Map<String, dynamic>> rows;
  final bool wide;
  final Set<String> selected;
  final void Function(String id, bool on) onToggle;
  final void Function(String field) onSort;
  final void Function(Map<String, dynamic> row) onView;
  final void Function(Map<String, dynamic> row) onAssign;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return const EmptyView(title: 'No teachers match filters', detail: 'Adjust search or tiles above.');
    }
    return AppTableScroll(
      child: DataTable(
        headingRowColor: WidgetStateProperty.all(SchoolTheme.teal.withValues(alpha: 0.08)),
        columns: [
          const DataColumn(label: Text('')),
          DataColumn(label: _sortLabel('Teacher', 'name', onSort)),
          DataColumn(label: _sortLabel('Teacher ID', 'id', onSort)),
          if (wide) DataColumn(label: _sortLabel('Subject', 'subject', onSort)),
          DataColumn(label: _sortLabel('Class & section', 'class', onSort)),
          if (wide) const DataColumn(label: Text('Assigned')),
          if (wide) const DataColumn(label: Text('Days')),
          DataColumn(label: _sortLabel('Timing', 'timing', onSort)),
          const DataColumn(label: Text('Availability')),
          const DataColumn(label: Text('Assignment')),
          const DataColumn(label: Text('Actions')),
        ],
        rows: [
          for (final row in rows)
            DataRow(
              selected: selected.contains(row['teacherUserId']?.toString()),
              cells: [
                DataCell(Checkbox(
                  value: selected.contains(row['teacherUserId']?.toString()),
                  onChanged: (v) => onToggle(row['teacherUserId']?.toString() ?? '', v == true),
                )),
                DataCell(Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: SchoolTheme.teal.withValues(alpha: 0.15),
                      child: Text(
                        (row['fullName']?.toString() ?? '?').substring(0, 1).toUpperCase(),
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(child: Text(row['fullName']?.toString() ?? '', overflow: TextOverflow.ellipsis)),
                  ],
                )),
                DataCell(Text(row['teacherCode']?.toString() ?? '')),
                if (wide) DataCell(Text(row['primarySubject']?.toString() ?? '')),
                DataCell(Text(row['classSections']?.toString() ?? '—', overflow: TextOverflow.ellipsis)),
                if (wide) DataCell(Text('${row['assignedClassCount'] ?? 0}')),
                if (wide) DataCell(Text(row['days']?.toString() ?? '—')),
                DataCell(Text(row['classTiming']?.toString() ?? '—')),
                DataCell(_availChip(row['availability']?.toString() ?? '', row['hasConflict'] == true)),
                DataCell(_assignChip(row['assignmentStatus']?.toString() ?? '')),
                DataCell(
                  PopupMenuButton<String>(
                    onSelected: (v) {
                      if (v == 'view') onView(row);
                      if (v == 'assign') onAssign(row);
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'view', child: Text('View')),
                      PopupMenuItem(value: 'assign', child: Text('Assign')),
                      PopupMenuItem(value: 'edit', child: Text('Edit (People)')),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _sortLabel(String text, String field, void Function(String) onSort) {
    return InkWell(onTap: () => onSort(field), child: Text('$text ↕'));
  }

  Widget _availChip(String value, bool conflict) {
    Color c = value == 'AVAILABLE' ? SchoolTheme.presentGreen : Colors.orange.shade800;
    if (conflict) c = Colors.red.shade700;
    return Chip(label: Text(conflict ? 'Conflict' : value), backgroundColor: c.withValues(alpha: 0.12), labelStyle: TextStyle(color: c, fontSize: 11));
  }

  Widget _assignChip(String status) {
    Color c = Colors.grey;
    if (status == 'ASSIGNED') c = SchoolTheme.teal;
    if (status == 'PARTIALLY_ASSIGNED') c = Colors.amber.shade800;
    if (status == 'UNASSIGNED') c = Colors.orange.shade900;
    final label = status.replaceAll('_', ' ');
    return Chip(label: Text(label), backgroundColor: c.withValues(alpha: 0.12), labelStyle: TextStyle(color: c, fontSize: 11));
  }
}

String? _firstOrNull(Iterable<String?> items) {
  for (final item in items) {
    if (item != null) return item;
  }
  return null;
}

Widget _rosterPageHeader(BuildContext context, String title, String subtitle, {List<Widget>? actions}) {
  final heading = Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Classes › $title', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: SchoolTheme.slate)),
      const SizedBox(height: 4),
      Text(title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, color: SchoolTheme.navy)),
      const SizedBox(height: 4),
      Text(subtitle, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey.shade700)),
    ],
  );
  return Padding(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading,
        if (actions != null) ...[const SizedBox(height: 12), Wrap(spacing: 8, runSpacing: 8, children: actions)],
      ],
    ),
  );
}

class _TeacherAssignWizard extends ConsumerStatefulWidget {
  const _TeacherAssignWizard({this.initialTeacherId, required this.catalogClasses});
  final String? initialTeacherId;
  final List<Map<String, dynamic>> catalogClasses;

  @override
  ConsumerState<_TeacherAssignWizard> createState() => _TeacherAssignWizardState();
}

class _TeacherAssignWizardState extends ConsumerState<_TeacherAssignWizard> {
  int step = 0;
  List<Map<String, dynamic>> teachers = [];
  String? teacherId;
  String? classId;
  String? sectionId;
  String? subjectId;
  String year = '2026-27';
  bool classTeacher = false;
  final startCtrl = TextEditingController(text: '08:00');
  final endCtrl = TextEditingController(text: '09:00');
  final roomCtrl = TextEditingController(text: '101');
  List<Map<String, dynamic>> sections = [];
  List<Map<String, dynamic>> subjects = [];
  List<Map<String, dynamic>> teacherSubjects = [];
  String? conflictMsg;

  @override
  void initState() {
    super.initState();
    teacherId = widget.initialTeacherId;
    _loadTeachers();
  }

  @override
  void dispose() {
    startCtrl.dispose();
    endCtrl.dispose();
    roomCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadTeachers() async {
    teachers = await ref.read(apiProvider).classCatalogTeachers();
    if (teacherId == null && teachers.isNotEmpty) {
      teacherId = teachers.first['id']?.toString();
    }
    if (teacherId != null) await _loadTeacherProfile();
    if (mounted) setState(() {});
  }

  Future<void> _loadTeacherProfile() async {
    final id = teacherId;
    if (id == null) return;
    try {
      teacherSubjects = await ref.read(apiProvider).teacherSubjects(id);
    } catch (_) {
      teacherSubjects = [];
    }
  }

  Future<void> _loadClassDetail() async {
    final id = classId;
    if (id == null) return;
    sections = await ref.read(apiProvider).classCatalogSections(id);
    subjects = await ref.read(apiProvider).classCatalogSubjects(id);
    sectionId = sections.isNotEmpty ? sections.first['id']?.toString() : null;
    subjectId = subjects.isNotEmpty ? subjects.first['id']?.toString() : null;
  }

  String _clock(String raw) {
    final match = RegExp(r'(\d{1,2})\s*[:.]\s*(\d{2})').firstMatch(raw.trim());
    if (match == null) return raw.trim();
    return '${match.group(1)!.padLeft(2, '0')}:${match.group(2)}';
  }

  Future<bool> _validateSchedule() async {
    final tid = teacherId;
    if (tid == null) return false;
    try {
      final result = await ref.read(apiProvider).checkClassCatalogTeacherSchedule(
            teacherId: tid,
            startTime: _clock(startCtrl.text),
            endTime: _clock(endCtrl.text),
          );
      if (!mounted) return false;
      conflictMsg = result['message']?.toString();
      if (result['conflict'] == true) {
        final overlap = result['overlappingClass'];
        final time = result['overlappingTime'];
        conflictMsg = '${result['message']} — $overlap at $time';
        setState(() {});
        showMessage(context, conflictMsg!);
        return false;
      }
      setState(() {});
      return true;
    } catch (err) {
      if (!mounted) return false;
      conflictMsg = errorText(err);
      setState(() {});
      showMessage(context, conflictMsg!);
      return false;
    }
  }

  Future<void> _save() async {
    final tid = teacherId;
    final sid = sectionId;
    if (tid == null || sid == null) return;
    if (!await _validateSchedule()) return;
    try {
      if (classTeacher) {
        final sec = sections.firstWhere((s) => s['id']?.toString() == sid);
        await ref.read(apiProvider).updateClassCatalogSection(sid, {
          'name': sec['name'],
          'room': sec['room'],
          'maxCapacity': sec['maxCapacity'],
          'classTeacherId': tid,
          'status': sec['status'] ?? 'ACTIVE',
        });
      }
      if (subjectId != null) {
        await ref.read(apiProvider).assignClassCatalogSubjectTeacher(sid, subjectId!, tid);
      }
      final sub = _firstOrNull(subjects.where((s) => s['id']?.toString() == subjectId).map((s) => s['subjectName']?.toString())) ?? 'Subject';
      final cls = _firstOrNull(widget.catalogClasses.where((c) => c['id']?.toString() == classId).map((c) => c['name']?.toString())) ?? 'Class';
      final secName = sections.firstWhere((s) => s['id']?.toString() == sid)['name']?.toString() ?? '';
      await ref.read(apiProvider).addClassPeriod(
            tid,
            sub,
            '$cls-$secName',
            _clock(startCtrl.text),
            _clock(endCtrl.text),
          );
      if (mounted) {
        showMessage(context, 'Assignment saved');
        Navigator.pop(context);
      }
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Assign teacher — step ${step + 1} of 4'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: switch (step) {
            0 => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppDropdownField<String>(
                    label: 'Teacher',
                    value: teacherId,
                    isRequired: true,
                    items: [for (final t in teachers) DropdownMenuItem(value: t['id'].toString(), child: Text(t['fullName']?.toString() ?? ''))],
                    onChanged: (v) async {
                      setState(() => teacherId = v);
                      await _loadTeacherProfile();
                      setState(() {});
                    },
                  ),
                  if (teacherSubjects.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text('Qualifications / subjects:', style: TextStyle(color: Colors.grey.shade700)),
                    for (final s in teacherSubjects) Text('• ${s['subjectName']} (${s['className']})'),
                  ],
                ],
              ),
            1 => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppDropdownField<String>(
                    label: 'Academic year',
                    value: year,
                    isRequired: true,
                    items: const [
                      DropdownMenuItem(value: '2025-26', child: Text('2025-26')),
                      DropdownMenuItem(value: '2026-27', child: Text('2026-27')),
                    ],
                    onChanged: (v) => setState(() => year = v ?? year),
                  ),
                  const AppFormFieldGap(height: 12),
                  AppDropdownField<String>(
                    label: 'Class',
                    value: classId,
                    isRequired: true,
                    items: [for (final c in widget.catalogClasses) DropdownMenuItem(value: c['id'].toString(), child: Text(c['name']?.toString() ?? ''))],
                    onChanged: (v) async {
                      setState(() => classId = v);
                      await _loadClassDetail();
                      setState(() {});
                    },
                  ),
                  const AppFormFieldGap(height: 12),
                  AppDropdownField<String>(
                    label: 'Section',
                    value: sectionId,
                    isRequired: true,
                    items: [for (final s in sections) DropdownMenuItem(value: s['id'].toString(), child: Text(s['name']?.toString() ?? ''))],
                    onChanged: (v) => setState(() => sectionId = v),
                  ),
                  const AppFormFieldGap(height: 12),
                  AppDropdownField<String>(
                    label: 'Subject',
                    value: subjectId,
                    isRequired: true,
                    items: [for (final s in subjects) DropdownMenuItem(value: s['id'].toString(), child: Text(s['subjectName']?.toString() ?? ''))],
                    onChanged: (v) => setState(() => subjectId = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Designate as class teacher'),
                    value: classTeacher,
                    onChanged: (v) => setState(() => classTeacher = v),
                  ),
                ],
              ),
            2 => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Teaching days default to Mon–Fri until day-specific slots are added.'),
                  const AppFormFieldGap(height: 12),
                  AppTextField(label: 'Start time (HH:mm)', controller: startCtrl),
                  const AppFormFieldGap(height: 12),
                  AppTextField(label: 'End time (HH:mm)', controller: endCtrl),
                  const AppFormFieldGap(height: 12),
                  AppTextField(label: 'Room', controller: roomCtrl),
                ],
              ),
            _ => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Teacher: ${_firstOrNull(teachers.where((t) => t['id']?.toString() == teacherId).map((t) => t['fullName'])) ?? '—'}'),
                  Text('Class / section / subject selected'),
                  Text('Time: ${startCtrl.text} – ${endCtrl.text} · Room ${roomCtrl.text}'),
                  if (conflictMsg != null) ...[
                    const SizedBox(height: 8),
                    Text(conflictMsg!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ],
                ],
              ),
          },
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        if (step > 0) TextButton(onPressed: () => setState(() => step--), child: const Text('Back')),
        FilledButton(
          onPressed: () async {
            if (step < 3) {
              if (step == 0) {
                setState(() => step = 1);
                if (classId == null && widget.catalogClasses.isNotEmpty) {
                  classId = widget.catalogClasses.first['id']?.toString();
                }
                if (classId != null && sections.isEmpty) {
                  await _loadClassDetail();
                }
                if (mounted) setState(() {});
                return;
              }
              if (step == 1 && (classId == null || sectionId == null)) {
                showMessage(context, 'Select a class and section. Create a section under Classes → Sections if none exist.');
                return;
              }
              setState(() => step++);
              if (step == 3) await _validateSchedule();
              return;
            }
            await _save();
          },
          child: Text(step < 3 ? 'Next' : 'Save assignment'),
        ),
      ],
    );
  }
}

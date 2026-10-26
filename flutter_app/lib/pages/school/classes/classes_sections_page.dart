import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../api.dart';
import '../../../widgets.dart';
import '../school_theme.dart';
import 'classes_menu.dart';
import 'classes_pages.dart';

class ClassesSectionsPage extends ConsumerStatefulWidget {
  const ClassesSectionsPage({super.key});

  @override
  ConsumerState<ClassesSectionsPage> createState() => _ClassesSectionsPageState();
}

class _ClassesSectionsPageState extends ConsumerState<ClassesSectionsPage> with ClassCatalogLoader {
  String? classId;
  String? selectedSectionId;
  List<Map<String, dynamic>> sections = [];
  List<Map<String, dynamic>> sidebarStudents = [];
  List<Map<String, dynamic>> studentUsers = [];
  bool loadingSections = false;
  bool loadingStudents = false;

  final _sectionSearchCtrl = TextEditingController();
  String _statusFilter = 'ALL';
  String? _teacherFilter;
  String? _roomFilter;

  @override
  void initState() {
    super.initState();
    loadCatalogBase().then((_) async {
      try {
        studentUsers = await ref.read(apiProvider).users(role: 'STUDENT');
      } catch (_) {}
      if (!mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) => _pickInitial());
    });
  }

  @override
  void dispose() {
    _sectionSearchCtrl.dispose();
    super.dispose();
  }

  void _pickInitial() {
    if (!mounted) return;
    final qp = GoRouterState.of(context).uri.queryParameters;
    classId = qp['classId'] ?? (catalogClasses.isNotEmpty ? catalogClasses.first['id']?.toString() : null);
    selectedSectionId = qp['sectionId'];
    setState(() {});
    loadSections();
  }

  Map<String, dynamic>? get _selectedClass {
    if (classId == null) return null;
    for (final c in catalogClasses) {
      if (c['id']?.toString() == classId) return c;
    }
    return null;
  }

  Map<String, dynamic>? get _selectedSection {
    if (selectedSectionId == null) return null;
    for (final s in _filteredSections) {
      if (s['id']?.toString() == selectedSectionId) return s;
    }
    for (final s in sections) {
      if (s['id']?.toString() == selectedSectionId) return s;
    }
    return null;
  }

  List<Map<String, dynamic>> get _filteredSections {
    final q = _sectionSearchCtrl.text.trim().toLowerCase();
    return sections.where((s) {
      if (_statusFilter != 'ALL' && s['status']?.toString() != _statusFilter) return false;
      if (_teacherFilter != null && s['classTeacherId']?.toString() != _teacherFilter) return false;
      if (_roomFilter != null && s['room']?.toString() != _roomFilter) return false;
      if (q.isEmpty) return true;
      final name = s['name']?.toString().toLowerCase() ?? '';
      final room = s['room']?.toString().toLowerCase() ?? '';
      return name.contains(q) || room.contains(q);
    }).toList();
  }

  Future<void> loadSections() async {
    final id = classId;
    if (id == null) return;
    setState(() => loadingSections = true);
    try {
      final rows = await ref.read(apiProvider).classCatalogSections(id);
      if (!mounted) return;
      setState(() {
        sections = rows;
        loadingSections = false;
        if (selectedSectionId != null && !rows.any((s) => s['id']?.toString() == selectedSectionId)) {
          selectedSectionId = rows.isNotEmpty ? rows.first['id']?.toString() : null;
        } else if (selectedSectionId == null && rows.isNotEmpty) {
          selectedSectionId = rows.first['id']?.toString();
        }
      });
      await _loadSidebarStudents();
    } catch (err) {
      if (!mounted) return;
      setState(() => loadingSections = false);
      showMessage(context, errorText(err));
    }
  }

  Future<void> _loadSidebarStudents() async {
    final sid = selectedSectionId;
    if (sid == null) {
      setState(() => sidebarStudents = []);
      return;
    }
    setState(() => loadingStudents = true);
    try {
      final rows = await ref.read(apiProvider).classCatalogEnrollments(sid);
      if (!mounted) return;
      setState(() {
        sidebarStudents = rows;
        loadingStudents = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        sidebarStudents = [];
        loadingStudents = false;
      });
    }
  }

  Future<void> _addSection() async {
    final id = classId;
    if (id == null) return;
    final saved = await showDialog<Map<String, dynamic>>(
      context: context,
      useRootNavigator: true,
      builder: (context) => SectionEditorDialog(teachers: teachers),
    );
    if (saved == null) return;
    try {
      await ref.read(apiProvider).createClassCatalogSection(id, saved);
      await loadSections();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> _editSection(Map<String, dynamic> section) async {
    final saved = await showDialog<Map<String, dynamic>>(
      context: context,
      useRootNavigator: true,
      builder: (context) => SectionEditorDialog(teachers: teachers, existing: section),
    );
    if (saved == null) return;
    try {
      await ref.read(apiProvider).updateClassCatalogSection(section['id'].toString(), saved);
      await loadSections();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  void _selectSection(String? id) {
    setState(() => selectedSectionId = id);
    final cid = classId;
    if (cid != null && id != null) {
      context.go('${ClassesMenu.prefix}/sections?classId=$cid&sectionId=$id');
    }
    _loadSidebarStudents();
  }

  Set<String> get _enrolledUserIdsInSelectedSection =>
      sidebarStudents.map((e) => e['studentUserId']?.toString()).whereType<String>().toSet();

  Future<void> _addStudentToSelectedSection() async {
    final sid = selectedSectionId;
    if (sid == null) {
      showMessage(context, 'Select a section in the table first.');
      return;
    }
    final sec = _selectedSection;
    final label = sec == null ? null : 'Section ${sec['name']}';
    await _loadSidebarStudents();
    if (!mounted) return;
    final ok = await showSectionEnrollStudentDialog(
      context: context,
      ref: ref,
      sectionId: sid,
      studentUsers: studentUsers,
      excludeUserIds: _enrolledUserIdsInSelectedSection,
      sectionLabel: label,
    );
    if (ok && mounted) {
      await loadSections();
      if (mounted) showMessage(context, 'Student added to $label.');
    }
  }

  void _allocateStudents() {
    if (selectedSectionId != null) {
      _addStudentToSelectedSection();
      return;
    }
    context.go('${ClassesMenu.prefix}/students${classId != null ? '?classId=$classId' : ''}');
  }

  int get _totalCapacity => sections.fold<int>(0, (sum, s) => sum + ((s['maxCapacity'] as num?)?.toInt() ?? 0));

  int get _totalEnrolled => sections.fold<int>(0, (sum, s) => sum + ((s['studentCount'] as num?)?.toInt() ?? 0));

  double get _capacityUsed {
    if (_totalCapacity == 0) return 0;
    return (_totalEnrolled / _totalCapacity).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final cls = _selectedClass;
    final wide = MediaQuery.sizeOf(context).width >= 1100;
    final showSidebar = wide && selectedSectionId != null;

    return ColoredBox(
      color: const Color(0xFFF4F6F9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _topBar(context, cls),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (cls != null) _classSummaryCard(context, cls),
                        const SizedBox(height: 16),
                        _filtersCard(context),
                        const SizedBox(height: 12),
                        _sectionsTable(context),
                        if (!wide && selectedSectionId != null) ...[
                          const SizedBox(height: 16),
                          _sectionStudentsPanel(context),
                        ],
                        const SizedBox(height: 16),
                        _footerRow(context),
                      ],
                    ),
                  ),
                ),
                if (showSidebar) _detailSidebar(context),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _topBar(BuildContext context, Map<String, dynamic>? cls) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton(onPressed: () => context.go('${ClassesMenu.prefix}/manage'), child: const Text('Classes')),
              const Icon(Icons.chevron_right, size: 18, color: SchoolTheme.slate),
              TextButton(
                onPressed: cls == null ? null : () => context.go('${ClassesMenu.prefix}/manage'),
                child: Text(cls?['name']?.toString() ?? 'Class'),
              ),
              const Icon(Icons.chevron_right, size: 18, color: SchoolTheme.slate),
              const Text('Sections', style: TextStyle(fontWeight: FontWeight.w600, color: SchoolTheme.navy)),
            ],
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, c) {
              final stack = c.maxWidth < 900;
              final actions = Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _addSection,
                    style: FilledButton.styleFrom(backgroundColor: SchoolTheme.primaryBlue),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Create Section'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => context.go('${ClassesMenu.prefix}/teachers${classId != null ? '?classId=$classId' : ''}'),
                    icon: const Icon(Icons.badge_outlined, size: 18),
                    label: const Text('Assign Teachers'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _allocateStudents,
                    icon: const Icon(Icons.group_add_outlined, size: 18),
                    label: const Text('Add Student'),
                  ),
                  PopupMenuButton<String>(
                    child: OutlinedButton.icon(
                      onPressed: null,
                      icon: const Icon(Icons.download_outlined, size: 18),
                      label: const Text('Export'),
                    ),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'csv', child: Text('Export CSV (coming soon)')),
                    ],
                  ),
                ],
              );
              final title = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cls != null ? '${cls['name']} — Sections' : 'Sections',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, color: SchoolTheme.navy),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Manage sections, teachers, rooms and student capacity for this class.',
                    style: TextStyle(color: Colors.grey.shade700),
                  ),
                ],
              );
              if (stack) {
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [title, const SizedBox(height: 12), actions]);
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [Expanded(child: title), actions],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _classSummaryCard(BuildContext context, Map<String, dynamic> cls) {
    final active = cls['status']?.toString() == 'ACTIVE';
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.grey.shade200)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: LayoutBuilder(
          builder: (context, c) {
            final narrow = c.maxWidth < 720;
            final kpis = [
              _kpiTile('Sections', '${sections.length}', Icons.grid_view_outlined),
              _kpiTile('Total Students', '$_totalEnrolled', Icons.groups_outlined),
              _kpiTile('Class Teachers', '${cls['classTeacherCount'] ?? sections.where((s) => s['classTeacherId'] != null).length}', Icons.person_outline),
              _capacityGauge(),
            ];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(cls['name']?.toString() ?? '', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: active ? SchoolTheme.presentGreen.withValues(alpha: 0.12) : Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              active ? 'Active' : cls['status']?.toString() ?? '',
                              style: TextStyle(color: active ? SchoolTheme.presentGreen : Colors.grey.shade700, fontWeight: FontWeight.w600, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!narrow)
                      AppDropdownField<String>(
                        label: '',
                        value: classId,
                        prefixIconData: Icons.class_outlined,
                        items: [
                          for (final c in catalogClasses)
                            DropdownMenuItem(value: c['id'].toString(), child: Text(c['name']?.toString() ?? '')),
                        ],
                        onChanged: (v) {
                          setState(() => classId = v);
                          loadSections();
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Year ${cls['academicYear']} · Code ${cls['code']} · Max capacity ${cls['maxStudents']}',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                ),
                if (narrow) ...[
                  const SizedBox(height: 12),
                  AppDropdownField<String>(
                    label: 'Class',
                    value: classId,
                    prefixIconData: Icons.class_outlined,
                    items: [
                      for (final c in catalogClasses)
                        DropdownMenuItem(value: c['id'].toString(), child: Text(c['name']?.toString() ?? '')),
                    ],
                    onChanged: (v) {
                      setState(() => classId = v);
                      loadSections();
                    },
                  ),
                ],
                const SizedBox(height: 16),
                narrow
                    ? Column(children: [for (final k in kpis) Padding(padding: const EdgeInsets.only(bottom: 8), child: k)])
                    : Row(children: [for (final k in kpis) Expanded(child: Padding(padding: const EdgeInsets.only(right: 8), child: k))]),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _kpiTile(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Icon(icon, color: SchoolTheme.primaryBlue, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                Text(value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: SchoolTheme.navy)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _capacityGauge() {
    final pct = (_capacityUsed * 100).round();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            height: 44,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(value: _capacityUsed, strokeWidth: 5, color: SchoolTheme.primaryBlue, backgroundColor: Colors.grey.shade200),
                Center(child: Text('$pct%', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700))),
              ],
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Capacity used', style: TextStyle(color: SchoolTheme.slate, fontSize: 12)),
                Text('Across all sections', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _filtersCard(BuildContext context) {
    final rooms = sections.map((s) => s['room']?.toString()).whereType<String>().where((r) => r.isNotEmpty).toSet().toList()..sort();
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.grey.shade200)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            SizedBox(
              width: 220,
              child: AppTextField(
                label: 'Search sections',
                controller: _sectionSearchCtrl,
                hintText: 'Name or room',
                prefixIconData: Icons.search,
                onChanged: (_) => setState(() {}),
              ),
            ),
            SizedBox(
              width: 140,
              child: AppDropdownField<String>(
                label: 'Status',
                value: _statusFilter,
                isRequired: true,
                items: const [
                  DropdownMenuItem(value: 'ALL', child: Text('All')),
                  DropdownMenuItem(value: 'ACTIVE', child: Text('Active')),
                  DropdownMenuItem(value: 'INACTIVE', child: Text('Inactive')),
                ],
                onChanged: (v) => setState(() => _statusFilter = v ?? 'ALL'),
              ),
            ),
            SizedBox(
              width: 180,
              child: AppDropdownField<String?>(
                label: 'Class teacher',
                value: _teacherFilter,
                hint: const Text('All'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('All')),
                  for (final t in teachers)
                    DropdownMenuItem(value: t['id'].toString(), child: Text(t['fullName']?.toString() ?? 'Teacher')),
                ],
                onChanged: (v) => setState(() => _teacherFilter = v),
              ),
            ),
            SizedBox(
              width: 120,
              child: AppDropdownField<String?>(
                label: 'Room',
                value: _roomFilter,
                hint: const Text('All'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('All')),
                  for (final r in rooms) DropdownMenuItem(value: r, child: Text(r)),
                ],
                onChanged: (v) => setState(() => _roomFilter = v),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionsTable(BuildContext context) {
    if (loadingSections) {
      return const Card(
        child: SizedBox(height: 200, child: Center(child: CircularProgressIndicator())),
      );
    }
    if (sections.isEmpty) {
      return const Card(
        child: Padding(padding: EdgeInsets.all(32), child: EmptyView(title: 'No sections', detail: 'Create your first section for this class.')),
      );
    }
    final rows = _filteredSections;
    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.grey.shade200)),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: MediaQuery.sizeOf(context).width - (MediaQuery.sizeOf(context).width >= 1100 ? 340 : 40)),
          child: DataTable(
            headingRowColor: WidgetStateProperty.all(const Color(0xFFF1F5F9)),
            columns: const [
              DataColumn(label: Text('Section')),
              DataColumn(label: Text('Students')),
              DataColumn(label: Text('Class Teacher')),
              DataColumn(label: Text('Subject Teachers')),
              DataColumn(label: Text('Room')),
              DataColumn(label: Text('Status')),
              DataColumn(label: Text('')),
            ],
            rows: [
              for (final s in rows)
                DataRow(
                  selected: s['id']?.toString() == selectedSectionId,
                  onSelectChanged: (_) => _selectSection(s['id']?.toString()),
                  cells: [
                    DataCell(_sectionCell(s)),
                    DataCell(_studentsCell(s)),
                    DataCell(_classTeacherCell(s)),
                    DataCell(_subjectTeachersCell(s)),
                    DataCell(Text(s['room']?.toString() ?? '—')),
                    DataCell(_statusBadge(s['status']?.toString() ?? 'ACTIVE')),
                    DataCell(_actionsMenu(s)),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionCell(Map<String, dynamic> s) {
    final letter = s['name']?.toString() ?? '?';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: SchoolTheme.primaryBlue.withValues(alpha: 0.12),
          child: Text(letter, style: const TextStyle(fontWeight: FontWeight.w700, color: SchoolTheme.primaryBlue)),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Section $letter', style: const TextStyle(fontWeight: FontWeight.w600)),
            Text('${s['className']}-$letter', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
          ],
        ),
      ],
    );
  }

  Widget _studentsCell(Map<String, dynamic> s) {
    final cap = (s['maxCapacity'] as num?)?.toInt() ?? 50;
    final count = (s['studentCount'] as num?)?.toInt() ?? 0;
    final v = cap == 0 ? 0.0 : count / cap;
    return SizedBox(
      width: 120,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$count/$cap', style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: v, minHeight: 6, color: SchoolTheme.primaryBlue, backgroundColor: Colors.grey.shade200),
          ),
        ],
      ),
    );
  }

  Widget _classTeacherCell(Map<String, dynamic> s) {
    final name = s['classTeacherName']?.toString();
    if (name == null || name.isEmpty) {
      return Text('Not assigned', style: TextStyle(color: Colors.grey.shade600, fontSize: 13));
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(radius: 14, child: Text(name.substring(0, 1).toUpperCase(), style: const TextStyle(fontSize: 12))),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(name, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13)),
            Text('(Primary)', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
          ],
        ),
      ],
    );
  }

  Widget _subjectTeachersCell(Map<String, dynamic> s) {
    final lines = List<Map<String, dynamic>>.from(s['subjectTeachers'] as List? ?? []);
    if (lines.isEmpty) {
      return Text('—', style: TextStyle(color: Colors.grey.shade600));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final line in lines.take(3))
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(width: 6, height: 6, decoration: const BoxDecoration(color: SchoolTheme.teal, shape: BoxShape.circle)),
                const SizedBox(width: 6),
                Text('${line['subjectName']}: ${line['teacherName'] ?? '—'}', style: const TextStyle(fontSize: 12)),
              ],
            ),
          ),
        if (lines.length > 3) Text('+${lines.length - 3} more', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
      ],
    );
  }

  Widget _statusBadge(String status) {
    final active = status == 'ACTIVE';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: active ? SchoolTheme.presentGreen.withValues(alpha: 0.12) : Colors.grey.shade200,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(status, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: active ? SchoolTheme.presentGreen : Colors.grey.shade700)),
    );
  }

  Widget _actionsMenu(Map<String, dynamic> s) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert),
      onSelected: (action) async {
        switch (action) {
          case 'view':
            _selectSection(s['id']?.toString());
          case 'edit':
            await _editSection(s);
          case 'addStudent':
            _selectSection(s['id']?.toString());
            await _addStudentToSelectedSection();
          case 'students':
            context.go('${ClassesMenu.prefix}/students?classId=${s['classId']}&sectionId=${s['id']}');
          case 'teachers':
            context.go('${ClassesMenu.prefix}/teachers?classId=${s['classId']}&sectionId=${s['id']}');
          case 'deactivate':
            try {
              await ref.read(apiProvider).updateClassCatalogSection(s['id'].toString(), {
                'name': s['name'],
                'room': s['room'],
                'maxCapacity': s['maxCapacity'],
                'classTeacherId': s['classTeacherId'],
                'status': 'INACTIVE',
              });
              await loadSections();
            } catch (err) {
              if (mounted) showMessage(context, errorText(err));
            }
          case 'delete':
            showMessage(context, 'Remove students first, then archive the section from Edit.');
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(value: 'view', child: Text('View Details')),
        const PopupMenuItem(value: 'edit', child: Text('Edit Section')),
        const PopupMenuItem(value: 'addStudent', child: Text('Add student to section')),
        const PopupMenuItem(value: 'students', child: Text('Manage Students')),
        const PopupMenuItem(value: 'teachers', child: Text('Assign Teacher')),
        const PopupMenuItem(value: 'deactivate', child: Text('Deactivate')),
        const PopupMenuItem(value: 'delete', child: Text('Delete', style: TextStyle(color: Colors.red))),
      ],
    );
  }

  Widget _detailSidebar(BuildContext context) {
    final s = _selectedSection;
    if (s == null) return const SizedBox.shrink();
    final cap = (s['maxCapacity'] as num?)?.toInt() ?? 50;
    final count = sidebarStudents.isNotEmpty ? sidebarStudents.length : ((s['studentCount'] as num?)?.toInt() ?? 0);
    return Container(
      width: 320,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(left: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Section ${s['name']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      const SizedBox(height: 4),
                      _statusBadge(s['status']?.toString() ?? 'ACTIVE'),
                    ],
                  ),
                ),
                IconButton(onPressed: () => setState(() => selectedSectionId = null), icon: const Icon(Icons.close)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(child: _sidebarStat('Students', '$count')),
                const SizedBox(width: 8),
                Expanded(child: _sidebarStat('Capacity', '$cap')),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ListTile(
            dense: true,
            title: const Text('Class teacher', style: TextStyle(fontSize: 12, color: SchoolTheme.slate)),
            subtitle: Text(s['classTeacherName']?.toString() ?? 'Not assigned'),
            trailing: const Icon(Icons.chevron_right, size: 20),
            onTap: () => context.go('${ClassesMenu.prefix}/teachers?classId=${s['classId']}&sectionId=${s['id']}'),
          ),
          ListTile(
            dense: true,
            title: const Text('Room', style: TextStyle(fontSize: 12, color: SchoolTheme.slate)),
            subtitle: Text(s['room']?.toString() ?? '—'),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text('Subjects & teachers', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          ),
          Flexible(
            flex: 2,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              shrinkWrap: true,
              children: [
                for (final line in List<Map<String, dynamic>>.from(s['subjectTeachers'] as List? ?? []))
                  ListTile(
                    dense: true,
                    title: Text(line['subjectName']?.toString() ?? ''),
                    subtitle: Text(line['teacherName']?.toString() ?? 'Unassigned'),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                const Expanded(child: Text('Students in section', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
                TextButton.icon(
                  onPressed: _addStudentToSelectedSection,
                  icon: const Icon(Icons.person_add_alt_1, size: 18),
                  label: const Text('Add'),
                ),
              ],
            ),
          ),
          Flexible(
            flex: 3,
            child: loadingStudents
                ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                : sidebarStudents.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text('No students yet. Tap Add to enroll a student in this section.', style: TextStyle(color: Colors.grey.shade600, fontSize: 13), textAlign: TextAlign.center),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        itemCount: sidebarStudents.length,
                        itemBuilder: (context, i) {
                          final e = sidebarStudents[i];
                          final name = e['studentName']?.toString() ?? 'Student';
                          return ListTile(
                            dense: true,
                            leading: CircleAvatar(radius: 16, child: Text(name.isNotEmpty ? name.substring(0, 1).toUpperCase() : '?')),
                            title: Text(name, style: const TextStyle(fontSize: 13)),
                            subtitle: Text(e['status']?.toString() ?? 'ACTIVE', style: const TextStyle(fontSize: 11)),
                          );
                        },
                      ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: OutlinedButton.icon(
              onPressed: () => context.go('${ClassesMenu.prefix}/students?classId=${s['classId']}&sectionId=${s['id']}'),
              icon: const Icon(Icons.open_in_new, size: 16),
              label: const Text('Full student roster'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionStudentsPanel(BuildContext context) {
    final sec = _selectedSection;
    if (sec == null) return const SizedBox.shrink();
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.grey.shade200)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Section ${sec['name']} — ${sidebarStudents.length} students',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                ),
                FilledButton.icon(
                  onPressed: _addStudentToSelectedSection,
                  style: FilledButton.styleFrom(backgroundColor: SchoolTheme.primaryBlue, visualDensity: VisualDensity.compact),
                  icon: const Icon(Icons.person_add_alt_1, size: 18),
                  label: const Text('Add student'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (loadingStudents)
              const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2)))
            else if (sidebarStudents.isEmpty)
              Text('No students in this section yet.', style: TextStyle(color: Colors.grey.shade700))
            else
              ...sidebarStudents.map(
                (e) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    radius: 18,
                    child: Text(() {
                      final name = e['studentName']?.toString() ?? '?';
                      return name.isNotEmpty ? name.substring(0, 1).toUpperCase() : '?';
                    }()),
                  ),
                  title: Text(e['studentName']?.toString() ?? ''),
                  subtitle: Text('Status: ${e['status']?.toString() ?? 'ACTIVE'}'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _sidebarStat(String label, String value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: SchoolTheme.slate)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
        ],
      ),
    );
  }

  Widget _footerRow(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final stack = c.maxWidth < 800;
        final quick = Card(
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.grey.shade200)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Quick actions', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(onPressed: _addSection, icon: const Icon(Icons.add, size: 18), label: const Text('Create Section')),
                    OutlinedButton.icon(
                      onPressed: () => context.go('${ClassesMenu.prefix}/teachers${classId != null ? '?classId=$classId' : ''}'),
                      icon: const Icon(Icons.badge_outlined, size: 18),
                      label: const Text('Assign Teachers'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _addStudentToSelectedSection,
                      icon: const Icon(Icons.group_add_outlined, size: 18),
                      label: const Text('Add student to section'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => context.go('${ClassesMenu.prefix}/students${classId != null && selectedSectionId != null ? '?classId=$classId&sectionId=$selectedSectionId' : classId != null ? '?classId=$classId' : ''}'),
                      icon: const Icon(Icons.list_alt_outlined, size: 18),
                      label: const Text('Full roster'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
        final tips = Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: SchoolTheme.presentGreen.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: SchoolTheme.presentGreen.withValues(alpha: 0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Section management tips', style: TextStyle(fontWeight: FontWeight.w700, color: SchoolTheme.navy)),
              const SizedBox(height: 8),
              _tip('Assign one primary class teacher per section.'),
              _tip('Keep section capacity aligned with room size.'),
              _tip('Link subject teachers before publishing timetables.'),
            ],
          ),
        );
        if (stack) {
          return Column(children: [quick, const SizedBox(height: 12), tips]);
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: quick),
            const SizedBox(width: 12),
            Expanded(child: tips),
          ],
        );
      },
    );
  }

  Widget _tip(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.check_circle_outline, size: 16, color: SchoolTheme.presentGreen.withValues(alpha: 0.9)),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: TextStyle(fontSize: 13, color: Colors.grey.shade800))),
        ],
      ),
    );
  }
}

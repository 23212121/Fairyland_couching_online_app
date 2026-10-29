import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../api.dart';
import '../../../widgets.dart';
import '../class_timetable_page.dart';
import '../school_dashboard_widgets.dart';
import '../school_enterprise_charts.dart';
import '../school_theme.dart';
import 'class_teachers_roster_page.dart';
import 'classes_menu.dart';

mixin ClassCatalogLoader<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  List<Map<String, dynamic>> catalogClasses = [];
  List<Map<String, dynamic>> teachers = [];
  bool catalogLoading = true;
  String? catalogError;
  Uri? _cachedRouteUri;

  /// Returns true when [GoRouterState] path or query changed since last call.
  bool consumeRouteChange() {
    final uri = GoRouterState.of(context).uri;
    if (_cachedRouteUri == uri) return false;
    _cachedRouteUri = uri;
    return true;
  }

  Widget catalogGate(Widget child) {
    if (catalogLoading && catalogClasses.isEmpty) {
      return const ColoredBox(
        color: Color(0xFFF4F6F9),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (catalogError != null && catalogClasses.isEmpty) {
      return ColoredBox(
        color: const Color(0xFFF4F6F9),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                EmptyView(title: 'Could not load classes', detail: catalogError!),
                const SizedBox(height: 12),
                FilledButton(onPressed: loadCatalogBase, child: const Text('Retry')),
              ],
            ),
          ),
        ),
      );
    }
    return child;
  }

  Future<void> loadCatalogBase({
    String? academicYear,
    String? search,
    String? status,
    bool includeArchived = false,
  }) async {
    setState(() {
      catalogLoading = catalogClasses.isEmpty;
      catalogError = null;
    });
    try {
      final api = ref.read(apiProvider);
      final results = await Future.wait([
        api.classCatalogClasses(
          academicYear: academicYear,
          search: search,
          status: status,
          includeArchived: includeArchived,
        ),
        api.classCatalogTeachers(),
      ]);
      if (!mounted) return;
      setState(() {
        catalogClasses = List<Map<String, dynamic>>.from(results[0] as List);
        teachers = List<Map<String, dynamic>>.from(results[1] as List);
        catalogLoading = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        catalogError = errorText(err);
        catalogLoading = false;
      });
    }
  }
}

Widget classesPageHeader(BuildContext context, String title, String subtitle, {List<Widget>? actions}) {
  final heading = Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Classes â€º $title', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: SchoolTheme.slate)),
      const SizedBox(height: 4),
      Text(title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, color: SchoolTheme.navy)),
      const SizedBox(height: 4),
      Text(subtitle, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey.shade700)),
    ],
  );
  final actionWrap = actions == null
      ? null
      : Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: actions,
        );

  return Padding(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final stackActions = constraints.maxWidth < 720;
        if (stackActions || actionWrap == null) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              heading,
              if (actionWrap != null) ...[const SizedBox(height: 12), actionWrap],
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: heading),
            actionWrap,
          ],
        );
      },
    ),
  );
}

/// AlertDialog [actions] on web can pass unbounded width to each button; group them in one row.
List<Widget> classesDialogActions({
  required BuildContext context,
  required VoidCallback onCancel,
  required VoidCallback onConfirm,
  String confirmLabel = 'Save',
}) {
  return [
    Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        TextButton(onPressed: onCancel, child: const Text('Cancel')),
        const SizedBox(width: 8),
        FilledButton(onPressed: onConfirm, child: Text(confirmLabel)),
      ],
    ),
  ];
}

/// Enrolls an existing student account into [sectionId]. Returns true when enrollment succeeded.
Future<bool> showSectionEnrollStudentDialog({
  required BuildContext context,
  required WidgetRef ref,
  required String sectionId,
  required List<Map<String, dynamic>> studentUsers,
  Set<String>? excludeUserIds,
  String? sectionLabel,
}) async {
  final excluded = excludeUserIds ?? {};
  final available = studentUsers
      .where((s) {
        final id = s['id']?.toString();
        return id != null && !excluded.contains(id);
      })
      .toList();
  if (available.isEmpty) {
    showMessage(context, excluded.isEmpty ? 'No student accounts found. Add students in Student Management first.' : 'All listed students are already in this section.');
    return false;
  }
  String? studentId = available.first['id']?.toString();
  final enrolled = await showDialog<bool>(
    context: context,
    useRootNavigator: true,
    builder: (context) => StatefulBuilder(
      builder: (context, setLocal) => AlertDialog(
        title: Text(sectionLabel == null ? 'Add student to section' : 'Add student — $sectionLabel'),
        content: SizedBox(
          width: 420,
          child: AppDropdownField<String>(
            label: 'Student',
            value: studentId,
            isRequired: true,
            items: [
              for (final s in available)
                DropdownMenuItem(
                  value: s['id'].toString(),
                  child: Text(s['fullName']?.toString() ?? s['email']?.toString() ?? 'Student'),
                ),
            ],
            onChanged: (v) => setLocal(() => studentId = v),
          ),
        ),
        actions: classesDialogActions(
          context: context,
          onCancel: () => Navigator.pop(context, false),
          confirmLabel: 'Add to section',
          onConfirm: () async {
            if (studentId == null) return;
            try {
              await ref.read(apiProvider).enrollClassCatalogStudent(sectionId, studentId!);
              if (context.mounted) Navigator.pop(context, true);
            } catch (err) {
              if (context.mounted) showMessage(context, errorText(err));
            }
          },
        ),
      ),
    ),
  );
  return enrolled == true;
}

class ClassesDashboardPage extends ConsumerStatefulWidget {
  const ClassesDashboardPage({super.key});

  @override
  ConsumerState<ClassesDashboardPage> createState() => _ClassesDashboardPageState();
}

class _ClassesDashboardPageState extends ConsumerState<ClassesDashboardPage> {
  Map<String, dynamic>? data;
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = data == null;
      error = null;
    });
    try {
      final loaded = await ref.read(apiProvider).classCatalogDashboard();
      if (!mounted) return;
      setState(() {
        data = loaded;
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

  @override
  Widget build(BuildContext context) {
    if (loading && data == null) return const Center(child: CircularProgressIndicator());
    final d = data ?? {};
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          classesPageHeader(context, 'Dashboard', 'Overview of classes, sections, students, teachers and subjects.'),
          if (error != null) Padding(padding: const EdgeInsets.all(20), child: Text(error!, style: const TextStyle(color: AppColors.error))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: LayoutBuilder(
              builder: (context, c) {
                final cols = c.maxWidth > 900 ? 4 : (c.maxWidth > 520 ? 2 : 1);
                final cards = [
                  _statCard('Total Classes', '${d['totalClasses'] ?? 0}', Icons.class_outlined, SchoolTheme.primaryBlue),
                  _statCard('Total Students', '${d['totalStudents'] ?? 0}', Icons.groups_outlined, SchoolTheme.teal),
                  _statCard('Class Teachers', '${d['classTeachers'] ?? 0}', Icons.badge_outlined, SchoolTheme.emerald),
                  _statCard('Subjects', '${d['subjects'] ?? 0}', Icons.menu_book_outlined, SchoolTheme.orange),
                ];
                return GridView.count(
                  crossAxisCount: cols,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 1.6,
                  children: cards,
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Wrap(
              spacing: 8,
              children: [
                FilledButton.icon(onPressed: () => context.go('${ClassesMenu.prefix}/manage'), icon: const Icon(Icons.add), label: const Text('Create class')),
                OutlinedButton.icon(onPressed: () => context.go('${ClassesMenu.prefix}/teachers'), icon: const Icon(Icons.person_add_alt_1_outlined), label: const Text('Assign teacher')),
                OutlinedButton.icon(onPressed: () => context.go('${ClassesMenu.prefix}/sections'), icon: const Icon(Icons.grid_view_outlined), label: const Text('Manage sections')),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: _dashboardCharts(context, d),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: SchoolDashCard(
              title: 'Incomplete teacher assignments',
              child: (d['incompleteAssignments'] as List? ?? []).isEmpty
                  ? const Text('All sections have class teachers assigned.')
                  : Column(
                      children: [
                        for (final row in d['incompleteAssignments'] as List)
                          ListTile(
                            dense: true,
                            title: Text('${row['className']} Â· Section ${row['sectionName']}'),
                            subtitle: Text(row['detail']?.toString() ?? ''),
                          ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  static const _chartColors = [
    SchoolTheme.primaryBlue,
    SchoolTheme.teal,
    SchoolTheme.emerald,
    SchoolTheme.orange,
    SchoolTheme.amber,
    Color(0xFF8B5CF6),
    Color(0xFFEC4899),
    Color(0xFF0EA5E9),
  ];

  Widget _dashboardCharts(BuildContext context, Map<String, dynamic> d) {
    final bars = (d['classStudentCounts'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final incomplete = (d['incompleteAssignments'] as List? ?? []).length;
    final assigned = (d['classTeachers'] as num?)?.toInt() ?? 0;
    return LayoutBuilder(
      builder: (context, c) {
        final stack = c.maxWidth < 800;
        final students = _studentsByClassChart(bars);
        final teachers = _teacherAssignmentChart(assigned, incomplete);
        if (stack) {
          return Column(
            children: [
              students,
              const SizedBox(height: 12),
              teachers,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: students),
            const SizedBox(width: 12),
            Expanded(child: teachers),
          ],
        );
      },
    );
  }

  Widget _studentsByClassChart(List<Map<String, dynamic>> bars) {
    final total = bars.fold<int>(0, (sum, bar) => sum + ((bar['students'] as num?)?.toInt() ?? 0));
    final segments = <DonutSegmentData>[];
    for (var i = 0; i < bars.length; i++) {
      final count = (bars[i]['students'] as num?)?.toInt() ?? 0;
      if (count <= 0) continue;
      final percent = total == 0 ? 0 : ((count / total) * 100).round();
      segments.add(
        DonutSegmentData(
          label: bars[i]['className']?.toString() ?? 'Class',
          count: count,
          percent: percent == 0 && count > 0 ? 1 : percent,
          color: _chartColors[i % _chartColors.length],
        ),
      );
    }
    if (segments.isEmpty) {
      segments.add(DonutSegmentData(label: 'No students yet', count: 0, percent: 0, color: Colors.grey.shade300));
    }
    return EnterpriseDonutCard(
      title: 'Class-wise student count',
      centerValue: '$total',
      centerLabel: 'Students',
      segments: segments,
    );
  }

  Widget _teacherAssignmentChart(int assigned, int incomplete) {
    final total = assigned + incomplete;
    final assignedPct = total == 0 ? 0 : ((assigned / total) * 100).round();
    final incompletePct = total == 0 ? 0 : 100 - assignedPct;
    return EnterpriseDonutCard(
      title: 'Teacher assignments',
      centerValue: '$assigned',
      centerLabel: 'Assigned',
      segments: [
        DonutSegmentData(label: 'Assigned', count: assigned, percent: assignedPct, color: SchoolTheme.presentGreen),
        DonutSegmentData(label: 'Incomplete', count: incomplete, percent: incompletePct, color: SchoolTheme.orange),
      ],
    );
  }

  Widget _statCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: const [SchoolTheme.cardShadow],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const Spacer(),
          Text(value, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: SchoolTheme.navy)),
          Text(label, style: TextStyle(color: Colors.grey.shade700)),
        ],
      ),
    );
  }
}

class ManageClassesPage extends ConsumerStatefulWidget {
  const ManageClassesPage({super.key});

  @override
  ConsumerState<ManageClassesPage> createState() => _ManageClassesPageState();
}

class _ManageClassesPageState extends ConsumerState<ManageClassesPage> with ClassCatalogLoader {
  final searchCtrl = TextEditingController();
  String? filterYear;
  String? filterStatus;
  bool includeArchived = false;

  @override
  void initState() {
    super.initState();
    _reloadClasses();
  }

  @override
  void dispose() {
    searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _reloadClasses() async {
    await loadCatalogBase(
      academicYear: filterYear,
      search: searchCtrl.text.trim(),
      status: filterStatus,
      includeArchived: includeArchived,
    );
  }

  Future<void> _viewClass(Map<String, dynamic> row) async {
    await showDialog<void>(
      context: context,
      useRootNavigator: true,
      builder: (context) => AlertDialog(
        title: Text(row['name']?.toString() ?? 'Class'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _detailLine('Academic year', row['academicYear']?.toString()),
              _detailLine('Code', row['code']?.toString()),
              _detailLine('Sections', row['sectionLabels']?.toString() ?? '${row['sectionCount']}'),
              _detailLine('Students', '${row['studentCount'] ?? 0}'),
              _detailLine('Class teachers', '${row['classTeacherCount'] ?? 0}'),
              _detailLine('Capacity', '${row['maxStudents'] ?? 'â€”'}'),
              _detailLine('Status', row['status']?.toString()),
              if ((row['description']?.toString() ?? '').isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(row['description'].toString(), style: TextStyle(color: Colors.grey.shade700)),
              ],
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
      ),
    );
  }

  Widget _detailLine(String label, String? value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 120, child: Text(label, style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.w600))),
          Expanded(child: Text(value ?? 'â€”')),
        ],
      ),
    );
  }

  Future<void> _copyClass(Map<String, dynamic> row) async {
    final result = await showDialog<({String year, bool copyTeachers})>(
      context: context,
      useRootNavigator: true,
      builder: (context) => _CopyClassDialog(),
    );
    if (result == null) return;
    try {
      await ref.read(apiProvider).copyClassCatalogClass(row['id'].toString(), {
        'academicYear': result.year,
        'copySubjectTeachers': result.copyTeachers,
      });
      if (mounted) {
        showMessage(context, 'Class copied to ${result.year}');
        await _reloadClasses();
      }
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> _archiveClass(Map<String, dynamic> row) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Archive class?'),
        content: const Text('Historical enrollments are kept. The class will be hidden from default lists.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Archive')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(apiProvider).updateClassCatalogClass(row['id'].toString(), {
        'academicYear': row['academicYear'],
        'name': row['name'],
        'code': row['code'],
        'description': row['description'],
        'maxStudents': row['maxStudents'],
        'status': 'ARCHIVED',
      });
      if (mounted) {
        showMessage(context, 'Class archived');
        await _reloadClasses();
      }
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  void _onRowAction(String action, Map<String, dynamic> row) {
    switch (action) {
      case 'view':
        _viewClass(row);
      case 'edit':
        _openCreate(row);
      case 'sections':
        context.go('${ClassesMenu.prefix}/sections?classId=${row['id']}');
      case 'subjects':
        context.go('${ClassesMenu.prefix}/subjects?classId=${row['id']}');
      case 'students':
        context.go('${ClassesMenu.prefix}/students?classId=${row['id']}');
      case 'teachers':
        context.go('${ClassesMenu.prefix}/teachers?classId=${row['id']}');
      case 'copy':
        _copyClass(row);
      case 'archive':
        _archiveClass(row);
    }
  }

  Future<void> _openCreate([Map<String, dynamic>? existing]) async {
    final saved = await showDialog<Map<String, dynamic>>(
      context: context,
      useRootNavigator: true,
      builder: (context) => _CreateClassDialog(existing: existing),
    );
    if (saved == null) return;
    try {
      final api = ref.read(apiProvider);
      if (existing != null) {
        await api.updateClassCatalogClass(existing['id'].toString(), saved);
      } else {
        await api.createClassCatalogClass(saved);
      }
      if (mounted) await _reloadClasses();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = catalogClasses;

    return catalogGate(
      RefreshIndicator(
        onRefresh: _reloadClasses,
        child: ListView(
          primary: false,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            classesPageHeader(
              context,
              'Manage Classes',
              'Search and filter classes. Create Nursery through Class 12, copy structures across years, and archive safely.',
              actions: [
                FilledButton.icon(onPressed: () => _openCreate(), icon: const Icon(Icons.add), label: const Text('Create class')),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 280,
                    child: AppTextField(
                      label: 'Search class or code',
                      controller: searchCtrl,
                      prefixIconData: Icons.search,
                      onSubmitted: (_) => _reloadClasses(),
                    ),
                  ),
                  SizedBox(
                    width: 160,
                    child: AppDropdownField<String?>(
                      label: 'Academic year',
                      value: filterYear,
                      hint: const Text('All years'),
                      items: const [
                        DropdownMenuItem(value: null, child: Text('All years')),
                        DropdownMenuItem(value: '2025-26', child: Text('2025-26')),
                        DropdownMenuItem(value: '2026-27', child: Text('2026-27')),
                        DropdownMenuItem(value: '2027-28', child: Text('2027-28')),
                      ],
                      onChanged: (v) {
                        setState(() => filterYear = v);
                        _reloadClasses();
                      },
                    ),
                  ),
                  SizedBox(
                    width: 140,
                    child: AppDropdownField<String?>(
                      label: 'Status',
                      value: filterStatus,
                      hint: const Text('All'),
                      items: const [
                        DropdownMenuItem(value: null, child: Text('All')),
                        DropdownMenuItem(value: 'ACTIVE', child: Text('Active')),
                        DropdownMenuItem(value: 'INACTIVE', child: Text('Inactive')),
                        DropdownMenuItem(value: 'ARCHIVED', child: Text('Archived')),
                      ],
                      onChanged: (v) {
                        setState(() => filterStatus = v);
                        _reloadClasses();
                      },
                    ),
                  ),
                  FilterChip(
                    label: const Text('Include archived'),
                    selected: includeArchived,
                    onSelected: (v) {
                      setState(() => includeArchived = v);
                      _reloadClasses();
                    },
                  ),
                  OutlinedButton(onPressed: _reloadClasses, child: const Text('Apply')),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (catalogError != null)
              Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text(catalogError!, style: const TextStyle(color: AppColors.error))),
            if (catalogLoading)
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (rows.isEmpty)
              const EmptyView(title: 'No classes yet', detail: 'Tap Create class to add Nursery through Class 12.')
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('${rows.length} classes', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    const SizedBox(height: 12),
                    for (final row in rows) ...[
                      _classCard(row),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _classCard(Map<String, dynamic> row) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(row['name']?.toString() ?? 'Class', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    const SizedBox(height: 4),
                    Text('${row['code'] ?? '—'} · ${row['academicYear'] ?? '—'}', style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
                  ],
                ),
              ),
              _statusChip(row['status']?.toString() ?? 'ACTIVE'),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Sections ${row['sectionLabels'] ?? row['sectionCount'] ?? 0}  ·  Students ${row['studentCount'] ?? 0}  ·  Class teachers ${row['classTeacherCount'] ?? 0}',
            style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              TextButton(onPressed: () => _onRowAction('view', row), child: const Text('View')),
              TextButton(onPressed: () => _onRowAction('edit', row), child: const Text('Edit')),
              TextButton(onPressed: () => _onRowAction('sections', row), child: const Text('Sections')),
              PopupMenuButton<String>(
                tooltip: 'More',
                onSelected: (v) => _onRowAction(v, row),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'subjects', child: Text('Subjects')),
                  PopupMenuItem(value: 'students', child: Text('Class students')),
                  PopupMenuItem(value: 'teachers', child: Text('Class teachers')),
                  PopupMenuDivider(),
                  PopupMenuItem(value: 'copy', child: Text('Copy to new year')),
                  PopupMenuItem(value: 'archive', child: Text('Archive class')),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statusChip(String status) {
    final color = status == 'ACTIVE' ? SchoolTheme.presentGreen : Colors.grey;
    return Chip(label: Text(status), backgroundColor: color.withValues(alpha: 0.15), labelStyle: TextStyle(color: color, fontSize: 12));
  }
}

class _CreateClassDialog extends StatefulWidget {
  const _CreateClassDialog({this.existing});
  final Map<String, dynamic>? existing;

  @override
  State<_CreateClassDialog> createState() => _CreateClassDialogState();
}

class _CreateClassDialogState extends State<_CreateClassDialog> {
  late final TextEditingController nameCtrl;
  late final TextEditingController codeCtrl;
  late final TextEditingController descCtrl;
  late final TextEditingController maxCtrl;
  late final TextEditingController sectionsCtrl;
  late String year;
  late String status;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    nameCtrl = TextEditingController(text: e?['name']?.toString() ?? '');
    codeCtrl = TextEditingController(text: e?['code']?.toString() ?? '');
    descCtrl = TextEditingController(text: e?['description']?.toString() ?? '');
    maxCtrl = TextEditingController(text: '${e?['maxStudents'] ?? 150}');
    sectionsCtrl = TextEditingController(text: 'A, B, C');
    year = e?['academicYear']?.toString() ?? '2026-27';
    status = e?['status']?.toString() ?? 'ACTIVE';
  }

  @override
  void dispose() {
    nameCtrl.dispose();
    codeCtrl.dispose();
    descCtrl.dispose();
    maxCtrl.dispose();
    sectionsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'Create new class' : 'Edit class'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTextField(label: 'Class name', controller: nameCtrl, prefixIconData: Icons.class_outlined),
              const AppFormFieldGap(height: 12),
              AppDropdownField<String>(
                label: 'Academic year',
                value: year,
                items: const [
                  DropdownMenuItem(value: '2025-26', child: Text('2025-26')),
                  DropdownMenuItem(value: '2026-27', child: Text('2026-27')),
                  DropdownMenuItem(value: '2027-28', child: Text('2027-28')),
                ],
                onChanged: (v) => setState(() => year = v ?? year),
              ),
              const AppFormFieldGap(height: 12),
              AppTextField(label: 'Class code', controller: codeCtrl, prefixIconData: Icons.tag_outlined),
              const AppFormFieldGap(height: 12),
              AppTextField(label: 'Maximum students (all sections)', controller: maxCtrl, keyboardType: TextInputType.number),
              const AppFormFieldGap(height: 12),
              if (widget.existing == null)
                AppTextField(label: 'Sections (comma separated)', controller: sectionsCtrl, hintText: 'A, B, C'),
              const AppFormFieldGap(height: 12),
              AppTextField(label: 'Description', controller: descCtrl, maxLines: 2),
              const AppFormFieldGap(height: 12),
              AppDropdownField<String>(
                label: 'Status',
                value: status,
                items: const [
                  DropdownMenuItem(value: 'ACTIVE', child: Text('Active')),
                  DropdownMenuItem(value: 'INACTIVE', child: Text('Inactive')),
                  DropdownMenuItem(value: 'ARCHIVED', child: Text('Archived')),
                ],
                onChanged: (v) => setState(() => status = v ?? status),
              ),
            ],
          ),
        ),
      ),
      actions: classesDialogActions(
        context: context,
        onCancel: () => Navigator.pop(context),
        confirmLabel: 'Save class',
        onConfirm: () {
          final max = int.tryParse(maxCtrl.text.trim()) ?? 0;
          if (nameCtrl.text.trim().isEmpty || codeCtrl.text.trim().isEmpty || max < 1) return;
          Navigator.pop(context, {
            'academicYear': year,
            'name': nameCtrl.text.trim(),
            'code': codeCtrl.text.trim(),
            'description': descCtrl.text.trim(),
            'maxStudents': max,
            'status': status,
            if (widget.existing == null)
              'sectionNames': sectionsCtrl.text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList(),
          });
        },
      ),
    );
  }
}

class SectionEditorDialog extends StatefulWidget {
  const SectionEditorDialog({super.key, required this.teachers, this.existing});
  final List<Map<String, dynamic>> teachers;
  final Map<String, dynamic>? existing;

  @override
  State<SectionEditorDialog> createState() => _SectionEditorDialogState();
}

class _SectionEditorDialogState extends State<SectionEditorDialog> {
  late final TextEditingController nameCtrl;
  late final TextEditingController roomCtrl;
  late final TextEditingController capCtrl;
  String? teacherId;
  late String status;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    nameCtrl = TextEditingController(text: e?['name']?.toString() ?? 'A');
    roomCtrl = TextEditingController(text: e?['room']?.toString() ?? '101');
    capCtrl = TextEditingController(text: '${e?['maxCapacity'] ?? 50}');
    teacherId = e?['classTeacherId']?.toString();
    status = e?['status']?.toString() ?? 'ACTIVE';
  }

  @override
  void dispose() {
    nameCtrl.dispose();
    roomCtrl.dispose();
    capCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'Create section' : 'Edit section'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
          AppTextField(label: 'Section name', controller: nameCtrl),
          const AppFormFieldGap(height: 12),
          AppTextField(label: 'Room', controller: roomCtrl),
          const AppFormFieldGap(height: 12),
          AppTextField(label: 'Max capacity', controller: capCtrl, keyboardType: TextInputType.number),
          const AppFormFieldGap(height: 12),
          AppDropdownField<String?>(
            label: 'Class teacher',
            value: teacherId,
            hint: const Text('Not assigned'),
            items: [
              const DropdownMenuItem(value: null, child: Text('Not assigned')),
              for (final t in widget.teachers)
                DropdownMenuItem(value: t['id'].toString(), child: Text(t['fullName']?.toString() ?? t['email']?.toString() ?? 'Teacher')),
            ],
            onChanged: (v) => setState(() => teacherId = v),
          ),
          const AppFormFieldGap(height: 12),
          AppDropdownField<String>(
            label: 'Status',
            value: status,
            isRequired: true,
            items: const [
              DropdownMenuItem(value: 'ACTIVE', child: Text('Active')),
              DropdownMenuItem(value: 'INACTIVE', child: Text('Inactive')),
            ],
            onChanged: (v) => setState(() => status = v ?? status),
          ),
        ],
        ),
      ),
      actions: classesDialogActions(
        context: context,
        onCancel: () => Navigator.pop(context),
        onConfirm: () {
          Navigator.pop(context, {
            'name': nameCtrl.text.trim(),
            'room': roomCtrl.text.trim(),
            'maxCapacity': int.tryParse(capCtrl.text.trim()) ?? 50,
            'classTeacherId': teacherId,
            'status': status,
          });
        },
      ),
    );
  }
}

class ClassesTeachersPage extends ConsumerWidget {
  const ClassesTeachersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => const ClassTeachersRosterPage();
}

class ClassesReportsPage extends ConsumerStatefulWidget {
  const ClassesReportsPage({super.key});

  @override
  ConsumerState<ClassesReportsPage> createState() => _ClassesReportsPageState();
}

class _ClassesReportsPageState extends ConsumerState<ClassesReportsPage> {
  Map<String, dynamic>? dash;

  @override
  void initState() {
    super.initState();
    ref.read(apiProvider).classCatalogDashboard().then((d) {
      if (mounted) setState(() => dash = d);
    }).catchError((_) {
      if (mounted) setState(() => dash = const {});
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        classesPageHeader(context, 'Class Reports', 'Enrollment, attendance hooks, and fee summaries (export coming soon).'),
        Padding(
          padding: const EdgeInsets.all(20),
          child: SchoolDashCard(
            title: 'Enrollment snapshot',
            child: Text('${dash?['totalStudents'] ?? 'â€”'} students across ${dash?['totalClasses'] ?? 'â€”'} classes'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: OutlinedButton.icon(
            onPressed: () => context.go('${SchoolTheme.managePrefix}/finance'),
            icon: const Icon(Icons.payments_outlined),
            label: const Text('Open fees & payments'),
          ),
        ),
      ],
    );
  }
}

class _CopyClassDialog extends StatefulWidget {
  @override
  State<_CopyClassDialog> createState() => _CopyClassDialogState();
}

class _CopyClassDialogState extends State<_CopyClassDialog> {
  String year = '2027-28';
  bool copyTeachers = false;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Copy to academic year'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Copies sections and subjects. Student enrollments stay on the original year.'),
            const SizedBox(height: 12),
            AppDropdownField<String>(
              label: 'Target year',
              value: year,
              isRequired: true,
              items: const [
                DropdownMenuItem(value: '2026-27', child: Text('2026-27')),
                DropdownMenuItem(value: '2027-28', child: Text('2027-28')),
                DropdownMenuItem(value: '2028-29', child: Text('2028-29')),
              ],
              onChanged: (v) => setState(() => year = v ?? year),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Copy subject teacher assignments'),
              value: copyTeachers,
              onChanged: (v) => setState(() => copyTeachers = v),
            ),
          ],
        ),
      ),
      actions: classesDialogActions(
        context: context,
        onCancel: () => Navigator.pop(context),
        confirmLabel: 'Copy',
        onConfirm: () => Navigator.pop(context, (year: year, copyTeachers: copyTeachers)),
      ),
    );
  }
}

class ClassesTimetablePage extends StatelessWidget {
  const ClassesTimetablePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        classesPageHeader(
          context,
          'Timetable',
          'Weekly schedules with teachers, rooms and periods. Conflict checks apply when saving slots.',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: SchoolDashCard(
            title: 'Scheduling',
            child: Text(
              'Use the grid below to assign periods. Teacher double-booking and room clashes are flagged on save. '
              'Substitutions and publish-to-parents flows will extend this module.',
              style: TextStyle(color: Colors.grey.shade700),
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Expanded(child: ClassTimetablePage()),
      ],
    );
  }
}

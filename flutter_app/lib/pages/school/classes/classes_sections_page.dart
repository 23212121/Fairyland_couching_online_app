import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../api.dart';
import '../../../session.dart';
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
  String? sectionsError;

  final _sectionSearchCtrl = TextEditingController();
  String _statusFilter = 'ALL';
  String? _teacherFilter;
  String? _roomFilter;
  String? _capacityFilter;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await loadCatalogBase();
    if (!mounted) return;
    _applySelection(fromRoute: true, load: true);
    loadStudentAccounts(ref.read(apiProvider), schoolWide: catalogAdmin).then((users) {
      if (mounted) setState(() => studentUsers = users);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _sectionSearchCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!catalogLoading) _syncFromRoute();
  }

  void _syncFromRoute() {
    if (!consumeRouteChange()) return;
    _applySelection(fromRoute: true, load: true);
  }

  void _applySelection({required bool fromRoute, required bool load}) {
    if (!mounted) return;
    final qp = GoRouterState.of(context).uri.queryParameters;
    final requested = qp['classId'];
    final known = catalogClasses.any((c) => c['id']?.toString() == requested);
    final nextClass = known
        ? requested
        : (catalogClasses.isNotEmpty ? catalogClasses.first['id']?.toString() : null);
    final nextSection = fromRoute ? qp['sectionId'] : selectedSectionId;
    setState(() {
      classId = nextClass;
      selectedSectionId = nextSection;
    });
    if (load) loadSections();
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
      final cap = (s['maxCapacity'] as num?)?.toInt() ?? 0;
      final count = (s['studentCount'] as num?)?.toInt() ?? 0;
      if (_capacityFilter == 'FULL' && count < cap) return false;
      if (_capacityFilter == 'AVAILABLE' && count >= cap) return false;
      if (_capacityFilter == 'NEARLY_FULL' && (cap == 0 || count < cap * 0.85 || count >= cap)) return false;
      if (q.isEmpty) return true;
      final name = s['name']?.toString().toLowerCase() ?? '';
      final room = s['room']?.toString().toLowerCase() ?? '';
      final cls = s['className']?.toString().toLowerCase() ?? '';
      final teacher = s['classTeacherName']?.toString().toLowerCase() ?? '';
      return name.contains(q) || room.contains(q) || cls.contains(q) || teacher.contains(q);
    }).toList();
  }

  int get _teachersAssignedCount => sections.where((s) => s['classTeacherId'] != null).length;

  String? get _viewerId => ref.read(sessionProvider).userId;

  List<Map<String, dynamic>> _ownSubjectLines(Map<String, dynamic> s) {
    final lines = [
      for (final line in List<Map<String, dynamic>>.from(s['subjectTeachers'] as List? ?? [])) line,
    ];
    if (catalogAdmin) return lines;
    final uid = _viewerId;
    if (uid == null || uid.isEmpty) return lines;
    return [
      for (final line in lines)
        if (line['teacherId']?.toString() == uid) line,
    ];
  }

  String _periodLabel(Map<String, dynamic> line) {
    final start = line['startTime']?.toString() ?? '';
    final end = line['endTime']?.toString() ?? '';
    if (start.isEmpty || end.isEmpty) return '';
    return '$start–$end';
  }

  String _classTeacherLabel(Map<String, dynamic> s) {
    if (catalogAdmin) return s['classTeacherName']?.toString() ?? 'Not assigned';
    final uid = _viewerId;
    final selfName = ref.read(sessionProvider).fullName ?? 'You';
    if (uid != null && s['classTeacherId']?.toString() == uid) {
      return s['classTeacherName']?.toString() ?? selfName;
    }
    final own = _ownSubjectLines(s);
    if (own.isNotEmpty) {
      final line = own.first;
      final name = line['teacherName']?.toString() ?? selfName;
      final period = _periodLabel(line);
      return period.isEmpty ? name : '$name · $period';
    }
    return selfName;
  }

  int get _availableSeatsTotal => sections.fold<int>(0, (sum, s) {
        final cap = (s['maxCapacity'] as num?)?.toInt() ?? 0;
        final count = (s['studentCount'] as num?)?.toInt() ?? 0;
        return sum + (cap - count).clamp(0, cap);
      });

  void _resetFilters() {
    setState(() {
      _sectionSearchCtrl.clear();
      _statusFilter = 'ALL';
      _teacherFilter = null;
      _roomFilter = null;
      _capacityFilter = null;
    });
  }

  Future<void> loadSections() async {
    if (catalogClasses.isEmpty) {
      if (mounted) {
        setState(() {
          sections = [];
          loadingSections = false;
          sectionsError = null;
        });
      }
      return;
    }
    setState(() {
      loadingSections = true;
      sectionsError = null;
    });
    try {
      final api = ref.read(apiProvider);
      final List<Map<String, dynamic>> rows;
      if (classId == null) {
        final lists = await Future.wait([
          for (final c in catalogClasses)
            if (c['id'] != null) api.classCatalogSections(c['id'].toString()),
        ]);
        rows = [for (final list in lists) ...list];
      } else {
        rows = await api.classCatalogSections(classId!);
      }
      if (!mounted) return;
      setState(() {
        sections = rows;
        loadingSections = false;
        sectionsError = null;
        if (selectedSectionId != null && !rows.any((s) => s['id']?.toString() == selectedSectionId)) {
          selectedSectionId = rows.isNotEmpty ? rows.first['id']?.toString() : null;
        } else if (selectedSectionId == null && rows.isNotEmpty) {
          selectedSectionId = rows.first['id']?.toString();
        }
      });
      await _loadSidebarStudents();
    } catch (err) {
      if (!mounted) return;
      setState(() {
        loadingSections = false;
        sectionsError = errorText(err);
      });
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

  String _nextSectionName() {
    const letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    final used = {
      for (final s in sections) (s['name']?.toString() ?? '').trim().toUpperCase(),
    };
    for (var i = 0; i < letters.length; i++) {
      final letter = letters[i];
      if (!used.contains(letter)) return letter;
    }
    return 'S${sections.length + 1}';
  }

  Future<void> _addSection() async {
    final id = classId ?? (catalogClasses.isNotEmpty ? catalogClasses.first['id']?.toString() : null);
    if (id == null) {
      showMessage(context, 'Create a class under Classes → Manage first.');
      return;
    }
    classId = id;
    final saved = await showDialog<Map<String, dynamic>>(
      context: context,
      useRootNavigator: true,
      builder: (context) => SectionEditorDialog(teachers: teachers, initialName: _nextSectionName()),
    );
    if (saved == null) return;
    try {
      final created = await ref.read(apiProvider).createClassCatalogSection(id, saved);
      selectedSectionId = created['id']?.toString();
      await loadSections();
      if (mounted) showMessage(context, 'Section ${saved['name'] ?? ''} created.');
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> _assignTeacher(Map<String, dynamic> section) async {
    final teacherIds = {for (final t in teachers) t['id']?.toString()};
    var teacherId = teacherIds.contains(section['classTeacherId']?.toString()) ? section['classTeacherId']?.toString() : null;
    final picked = await showDialog<String?>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('Assign class teacher · Section ${section['name'] ?? ''}'),
          content: SizedBox(
            width: 420,
            child: AppDropdownField<String>(
              label: 'Class teacher',
              value: teacherId ?? '__none__',
              hint: const Text('Not assigned'),
              items: [
                const DropdownMenuItem(value: '__none__', child: Text('Not assigned')),
                for (final t in teachers)
                  if (t['id'] != null)
                    DropdownMenuItem(value: t['id'].toString(), child: Text(t['fullName']?.toString() ?? t['email']?.toString() ?? 'Teacher')),
              ],
              onChanged: (v) => setLocal(() => teacherId = (v == null || v == '__none__') ? null : v),
            ),
          ),
          actions: classesDialogActions(
            context: ctx,
            onCancel: () => Navigator.pop(ctx),
            onConfirm: () => Navigator.pop(ctx, teacherId ?? ''),
            confirmLabel: 'Assign',
          ),
        ),
      ),
    );
    if (picked == null) return;
    try {
      await ref.read(apiProvider).updateClassCatalogSection(section['id'].toString(), {
        'name': section['name'],
        'room': section['room'],
        'maxCapacity': section['maxCapacity'] ?? 50,
        'classTeacherId': picked.isEmpty ? null : picked,
        'status': section['status'] ?? 'ACTIVE',
      });
      await loadSections();
      if (mounted) showMessage(context, picked.isEmpty ? 'Class teacher cleared.' : 'Class teacher assigned.');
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
      catalogClasses: catalogClasses,
      sections: sections,
      initialClassId: classId,
      catalogEnrollments: sidebarStudents,
    );
    if (ok && mounted) {
      await loadSections();
      if (mounted) showMessage(context, 'Student added to $label.');
    }
  }

  int get _totalEnrolled => sections.fold<int>(0, (sum, s) => sum + ((s['studentCount'] as num?)?.toInt() ?? 0));

  @override
  Widget build(BuildContext context) {
    if (catalogLoading && catalogClasses.isEmpty) {
      return const ColoredBox(
        color: Color(0xFFF4F6F9),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (catalogError != null && catalogClasses.isEmpty) {
      return _pageCrashFallback(catalogError!);
    }
    try {
      return _buildPage(context);
    } catch (err) {
      return _pageCrashFallback(err);
    }
  }

  Widget _pageCrashFallback(Object err) {
    return ColoredBox(
      color: const Color(0xFFF4F6F9),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const EmptyView(title: 'Sections could not be shown', detail: 'A layout error stopped this page. Retry to load it again.'),
              const SizedBox(height: 8),
              Text('$err', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade700, fontSize: 12)),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  loadCatalogBase().then((_) {
                    if (mounted) _applySelection(fromRoute: true, load: true);
                  });
                },
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPage(BuildContext context) {
    final cls = _selectedClass;
    return ColoredBox(
      color: const Color(0xFFF4F6F9),
      child: ListView(
        primary: false,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          _topBar(context, cls),
          if (catalogClasses.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: EmptyView(
                title: catalogAdmin ? 'No classes yet' : 'No classes assigned',
                detail: catalogAdmin
                    ? 'Create a class under Classes → Manage, then manage sections here.'
                    : 'Only sections assigned to you appear here. Ask an administrator to assign a class or subject.',
              ),
            )
          else ...[
            if (catalogError != null) ...[
              EmptyView(title: 'Could not load class catalog', detail: catalogError!),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(onPressed: loadCatalogBase, child: const Text('Retry')),
              ),
              const SizedBox(height: 12),
            ],
            if (sectionsError != null) ...[
              EmptyView(title: 'Could not load sections', detail: sectionsError!),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(onPressed: loadSections, child: const Text('Retry')),
              ),
              const SizedBox(height: 12),
            ],
            _summaryGrid(context, cls),
            const SizedBox(height: 16),
            _sectionDirectory(context, cls),
            const SizedBox(height: 12),
            _sectionsList(context, cls),
            if (selectedSectionId != null) ...[
              const SizedBox(height: 16),
              _sectionStudentsPanel(context),
            ],
            const SizedBox(height: 16),
            _footerRow(context),
          ],
        ],
      ),
    );
  }

  Widget _topBar(BuildContext context, Map<String, dynamic>? cls) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      child: LayoutBuilder(
        builder: (context, c) {
          final title = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sections',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0F172A),
                      letterSpacing: -0.5,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                catalogAdmin
                    ? 'Manage sections, class teachers and student capacity.'
                    : 'Sections assigned to you. Students in those sections are listed here.',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
              ),
              if (cls != null) ...[
                const SizedBox(height: 4),
                Text(
                  '${cls['name']} · ${cls['academicYear']}',
                  style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
                ),
              ],
            ],
          );
          final addBtn = catalogAdmin
              ? FilledButton.icon(
                  onPressed: catalogClasses.isEmpty ? null : _addSection,
                  style: classesHeaderButtonStyle(),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add Section'),
                )
              : null;
          return classesHeaderBar(context: context, constraints: c, title: title, action: addBtn);
        },
      ),
    );
  }

  Widget _summaryGrid(BuildContext context, Map<String, dynamic>? cls) {
    final assigned = _teachersAssignedCount;
    final totalSec = sections.length;
    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth > 900 ? 4 : (c.maxWidth > 520 ? 2 : 1);
        const gap = 12.0;
        final maxW = c.maxWidth.isFinite && c.maxWidth > 0 ? c.maxWidth : 320.0;
        final width = cols == 1 ? maxW : (maxW - gap * (cols - 1)) / cols;
        final cards = [
          _summaryStatCard(Icons.layers_outlined, const Color(0xFF2563EB), '$totalSec', 'Total Sections', 'Across selected class'),
          _summaryStatCard(Icons.groups_outlined, const Color(0xFF16A34A), '$_totalEnrolled', 'Total Students', 'Allocated to sections'),
          _summaryStatCard(Icons.verified_user_outlined, const Color(0xFF7C3AED), '$assigned/${totalSec == 0 ? '—' : totalSec}', 'Teachers Assigned', 'Sections with a teacher'),
          _summaryStatCard(Icons.meeting_room_outlined, const Color(0xFFEA580C), '$_availableSeatsTotal', 'Available Seats', 'Remaining capacity'),
        ];
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [for (final card in cards) SizedBox(width: width, child: card)],
        );
      },
    );
  }

  Widget _summaryStatCard(IconData icon, Color color, String value, String label, String hint) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
                Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                Text(hint, style: TextStyle(fontSize: 11, color: Colors.grey.shade600), maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionDirectory(BuildContext context, Map<String, dynamic>? cls) {
    final filtered = _filteredSections;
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
          const Text('Section Directory', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 4),
          Text('Search directly by section, class, teacher or room.', style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
          const SizedBox(height: 14),
          AppTextField(
            label: '',
            controller: _sectionSearchCtrl,
            hintText: 'Search section, teacher, class or room…',
            prefixIconData: Icons.search,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, c) {
              final stacked = c.maxWidth < 640;
              const allValue = '__all__';
              final classIds = {for (final item in catalogClasses) item['id']?.toString()};
              final classValue = classIds.contains(classId) ? classId : allValue;
              final classField = AppDropdownField<String>(
                label: 'Class',
                value: classValue,
                isExpanded: true,
                hint: const Text('All classes'),
                items: [
                  const DropdownMenuItem<String>(value: allValue, child: Text('All classes')),
                  for (final item in catalogClasses)
                    if (item['id'] != null) DropdownMenuItem(value: item['id'].toString(), child: Text(item['name']?.toString() ?? '')),
                ],
                onChanged: (v) {
                  setState(() {
                    classId = (v == null || v == allValue) ? null : v;
                    selectedSectionId = null;
                  });
                  loadSections();
                },
              );
              final teacherIds = {for (final t in teachers) t['id']?.toString()};
              final teacherValue = teacherIds.contains(_teacherFilter) ? _teacherFilter! : allValue;
              final teacherField = AppDropdownField<String>(
                label: 'Teacher',
                value: teacherValue,
                hint: const Text('All teachers'),
                items: [
                  const DropdownMenuItem(value: allValue, child: Text('All teachers')),
                  for (final t in teachers)
                    if (t['id'] != null) DropdownMenuItem(value: t['id'].toString(), child: Text(t['fullName']?.toString() ?? 'Teacher')),
                ],
                onChanged: (v) => setState(() => _teacherFilter = (v == null || v == allValue) ? null : v),
              );
              final capacityField = AppDropdownField<String>(
                label: 'Capacity',
                value: _capacityFilter ?? allValue,
                hint: const Text('All capacity statuses'),
                items: const [
                  DropdownMenuItem(value: allValue, child: Text('All capacity statuses')),
                  DropdownMenuItem(value: 'AVAILABLE', child: Text('Seats available')),
                  DropdownMenuItem(value: 'NEARLY_FULL', child: Text('Nearly full')),
                  DropdownMenuItem(value: 'FULL', child: Text('Full')),
                ],
                onChanged: (v) => setState(() => _capacityFilter = (v == null || v == allValue) ? null : v),
              );
              if (stacked) {
                return Column(
                  children: [
                    classField,
                    if (catalogAdmin) ...[const SizedBox(height: 8), teacherField],
                    const SizedBox(height: 8),
                    capacityField,
                  ],
                );
              }
              return Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: classField),
                      if (catalogAdmin) ...[
                        const SizedBox(width: 10),
                        Expanded(child: teacherField),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  capacityField,
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text('${filtered.length} sections found', style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
              const Spacer(),
              TextButton(onPressed: _resetFilters, child: const Text('Reset filters')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sectionsList(BuildContext context, Map<String, dynamic>? cls) {
    if (loadingSections) {
      return const SizedBox(height: 160, child: Center(child: CircularProgressIndicator()));
    }
    if (sections.isEmpty) {
      return EmptyView(
        title: 'No sections',
        detail: catalogClasses.isEmpty
            ? 'Create a class under Classes → Manage, then add sections here.'
            : 'Use Add Section to create the first section, then assign a teacher and students.',
      );
    }
    final rows = _filteredSections;
    if (rows.isEmpty) {
      return const EmptyView(title: 'No matches', detail: 'Try different filters or reset filters.');
    }
    return Column(
      children: [
        for (final s in rows) ...[
          _sectionCard(context, s, cls),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _sectionCard(BuildContext context, Map<String, dynamic> s, Map<String, dynamic>? cls) {
    final selected = s['id']?.toString() == selectedSectionId;
    final cap = (s['maxCapacity'] as num?)?.toInt() ?? 50;
    final count = (s['studentCount'] as num?)?.toInt() ?? 0;
    final remaining = (cap - count).clamp(0, cap);
    final fill = cap == 0 ? 0.0 : count / cap;
    final classLabel = cls?['name']?.toString() ?? s['className']?.toString() ?? 'Class';
    final year = cls?['academicYear']?.toString() ?? '';
    final secName = s['name']?.toString() ?? '?';
    final active = s['status']?.toString() == 'ACTIVE';

    return Material(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: selected ? SchoolTheme.primaryBlue : const Color(0xFFE2E8F0), width: selected ? 1.5 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _selectSection(s['id']?.toString()),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2, right: 8),
                    child: Icon(
                      selected ? Icons.radio_button_checked : Icons.radio_button_off,
                      size: 22,
                      color: selected ? SchoolTheme.primaryBlue : Colors.grey.shade400,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text('$classLabel – Section $secName', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: active ? const Color(0xFFDCFCE7) : Colors.grey.shade200,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                active ? 'Active' : s['status']?.toString() ?? '',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: active ? const Color(0xFF15803D) : Colors.grey.shade700),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'SEC-$secName · Academic year $year',
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, c) {
                  final stack = c.maxWidth < 480;
                  final teacher = _metaBlock(Icons.person_outline, catalogAdmin ? 'Class Teacher' : 'Your class', _classTeacherLabel(s));
                  final room = _metaBlock(Icons.meeting_room_outlined, 'Room', s['room']?.toString() ?? '—');
                  if (stack) {
                    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [teacher, const SizedBox(height: 8), room]);
                  }
                  return Row(children: [Expanded(child: teacher), const SizedBox(width: 12), Expanded(child: room)]);
                },
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Text('Student capacity', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  const Spacer(),
                  Text('$count/$cap', style: const TextStyle(fontWeight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(value: fill.clamp(0.0, 1.0), minHeight: 8, color: SchoolTheme.primaryBlue, backgroundColor: const Color(0xFFE2E8F0)),
              ),
              const SizedBox(height: 4),
              Text('$remaining seats remaining', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (context, c) {
                  final viewBtn = OutlinedButton(
                    onPressed: () {
                      _selectSection(s['id']?.toString());
                      if (catalogAdmin) _addStudentToSelectedSection();
                    },
                    child: const Text('Students'),
                  );
                  final assignBtn = catalogAdmin
                      ? OutlinedButton(
                          onPressed: () => _assignTeacher(s),
                          child: const Text('Teacher'),
                        )
                      : null;
                  final editBtn = catalogAdmin
                      ? FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF111827)),
                          onPressed: () => _editSection(s),
                          child: const Text('Edit'),
                        )
                      : null;
                  if (c.maxWidth < 520) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        viewBtn,
                        if (assignBtn != null) ...[const SizedBox(height: 8), assignBtn],
                        if (editBtn != null) ...[const SizedBox(height: 8), editBtn],
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: viewBtn),
                      if (assignBtn != null) ...[const SizedBox(width: 8), Expanded(child: assignBtn)],
                      if (editBtn != null) ...[const SizedBox(width: 8), Expanded(child: editBtn)],
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metaBlock(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Colors.grey.shade600),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
              Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13), maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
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
            title: Text(catalogAdmin ? 'Class teacher' : 'Your class', style: const TextStyle(fontSize: 12, color: SchoolTheme.slate)),
            subtitle: Text(_classTeacherLabel(s)),
            trailing: catalogAdmin ? const Icon(Icons.chevron_right, size: 20) : null,
            onTap: catalogAdmin
                ? () => context.go('${ClassesMenu.prefix}/teachers?classId=${s['classId']}&sectionId=${s['id']}')
                : null,
          ),
          ListTile(
            dense: true,
            title: const Text('Room', style: TextStyle(fontSize: 12, color: SchoolTheme.slate)),
            subtitle: Text(s['room']?.toString() ?? '—'),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text(
              catalogAdmin ? 'Subjects & teachers' : 'Your subjects & periods',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
          Flexible(
            flex: 2,
            child: ListView(
              primary: false,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              shrinkWrap: true,
              children: [
                if (_ownSubjectLines(s).isEmpty)
                  ListTile(
                    dense: true,
                    title: Text(
                      catalogAdmin ? 'No subject teachers yet' : 'No subject or period assigned to you here',
                      style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                    ),
                  ),
                for (final line in _ownSubjectLines(s))
                  ListTile(
                    dense: true,
                    title: Text(line['subjectName']?.toString() ?? ''),
                    subtitle: Text([
                      if (catalogAdmin) (line['teacherName']?.toString() ?? 'Unassigned'),
                      if (_periodLabel(line).isNotEmpty) _periodLabel(line),
                    ].where((part) => part.trim().isNotEmpty).join(' · ')),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                const Expanded(child: Text('Students in section', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
                if (catalogAdmin)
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
                if (catalogAdmin)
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
                    if (catalogAdmin)
                      OutlinedButton.icon(onPressed: _addSection, icon: const Icon(Icons.add, size: 18), label: const Text('Create Section')),
                    if (catalogAdmin)
                      OutlinedButton.icon(
                        onPressed: () => context.go('${ClassesMenu.prefix}/teachers${classId != null ? '?classId=$classId' : ''}'),
                        icon: const Icon(Icons.badge_outlined, size: 18),
                        label: const Text('Assign Teachers'),
                      ),
                    if (catalogAdmin)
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

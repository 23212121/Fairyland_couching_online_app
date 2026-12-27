import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../api.dart';
import '../../../widgets.dart';
import '../school_theme.dart';
import 'classes_pages.dart';

class ClassesStudentsPage extends ConsumerStatefulWidget {
  const ClassesStudentsPage({super.key});

  @override
  ConsumerState<ClassesStudentsPage> createState() => _ClassesStudentsPageState();
}

class _ClassesStudentsPageState extends ConsumerState<ClassesStudentsPage> with ClassCatalogLoader {
  String? classId;
  String? sectionId;
  String? statusFilter;
  final searchCtrl = TextEditingController();
  final _pageScroll = ScrollController();
  List<Map<String, dynamic>> sections = [];
  List<Map<String, dynamic>> enrollments = [];
  List<Map<String, dynamic>> studentUsers = [];
  Map<String, dynamic>? summary;
  int page = 0;
  int totalPages = 0;
  int totalElements = 0;
  bool loadingRows = false;
  String? rowsError;
  static const _pageSize = 25;

  @override
  void initState() {
    super.initState();
    loadCatalogBase().then((_) {
      if (!mounted) return;
      setState(_applyRouteParams);
      reloadSections();
      loadStudentAccounts(ref.read(apiProvider), schoolWide: catalogAdmin).then((users) {
        if (mounted) setState(() => studentUsers = users);
      }).catchError((_) {});
    });
  }

  @override
  void dispose() {
    searchCtrl.dispose();
    _pageScroll.dispose();
    super.dispose();
  }

  void _applyRouteParams() {
    final qp = GoRouterState.of(context).uri.queryParameters;
    final nextClass = qp['classId'];
    final knownClass = nextClass != null &&
        nextClass.isNotEmpty &&
        catalogClasses.any((c) => c['id']?.toString() == nextClass);
    classId = knownClass
        ? nextClass
        : (catalogClasses.isNotEmpty ? catalogClasses.first['id']?.toString() : null);
    final nextSection = qp['sectionId'];
    sectionId = (nextSection != null && nextSection.isNotEmpty) ? nextSection : null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!catalogLoading) _syncFromRoute();
  }

  void _syncFromRoute() {
    if (!consumeRouteChange()) return;
    final qp = GoRouterState.of(context).uri.queryParameters;
    final nextClass = qp['classId'];
    final nextSection = qp['sectionId'];
    if (nextClass == classId && nextSection == sectionId) return;
    setState(_applyRouteParams);
    reloadSections();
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

  Future<void> reloadSections() async {
    setState(() {
      loadingRows = true;
      rowsError = null;
    });
    try {
      final api = ref.read(apiProvider);
      if (catalogClasses.isNotEmpty) {
        final lists = await Future.wait([
          for (final c in catalogClasses)
            if (c['id'] != null) api.classCatalogSections(c['id'].toString()),
        ]);
        if (!mounted) return;
        final secs = [for (final list in lists) ...list];
        setState(() {
          sections = secs;
          if (sectionId != null && secs.isNotEmpty && !secs.any((s) => s['id']?.toString() == sectionId)) {
            sectionId = null;
          }
        });
      } else if (mounted) {
        setState(() => sections = []);
      }
      await loadEnrollments(resetPage: true);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        loadingRows = false;
        rowsError = errorText(err);
      });
    }
  }

  List<Map<String, dynamic>> _asMaps(dynamic raw) {
    if (raw is! List) return [];
    return [
      for (final item in raw)
        if (item is Map) Map<String, dynamic>.from(item),
    ];
  }

  Future<void> loadEnrollments({bool resetPage = false}) async {
    if (resetPage) page = 0;
    setState(() {
      loadingRows = true;
      rowsError = null;
    });
    try {
      final api = ref.read(apiProvider);
      Map<String, dynamic>? sum;
      try {
        sum = await api.studentManagementSummary();
      } catch (_) {}

      var manageRows = <Map<String, dynamic>>[];
      var catalogRows = <Map<String, dynamic>>[];
      Object? lastErr;
      try {
        manageRows = await _searchManagement(api);
      } catch (err) {
        lastErr = err;
      }
      try {
        catalogRows = await _searchCatalog(api);
      } catch (err) {
        lastErr = err;
      }
      final rows = _visibleRows(_mergeRows(catalogRows, manageRows));
      if (rows.isEmpty && lastErr != null) throw lastErr;

      if (!mounted) return;
      setState(() {
        summary = sum;
        enrollments = rows;
        totalElements = rows.length > totalElements ? rows.length : (totalElements == 0 ? rows.length : totalElements);
        if (totalPages == 0) totalPages = rows.isEmpty ? 0 : 1;
        loadingRows = false;
        rowsError = null;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        loadingRows = false;
        rowsError = errorText(err);
      });
    }
  }

  List<Map<String, dynamic>> _mergeRows(
    List<Map<String, dynamic>> catalogRows,
    List<Map<String, dynamic>> manageRows,
  ) {
    final byUser = <String, Map<String, dynamic>>{};
    var anon = 0;
    void put(Map<String, dynamic> row, {required bool fromCatalog}) {
      var id = row['studentUserId']?.toString();
      if (id == null || id.isEmpty) {
        id = row['id']?.toString();
      }
      if (id == null || id.isEmpty) {
        anon += 1;
        id = 'anon-$anon';
      }
      final existing = byUser[id];
      if (existing == null) {
        byUser[id] = Map<String, dynamic>.from(row);
        return;
      }
      if (fromCatalog) {
        existing['className'] = row['className'] ?? existing['className'];
        existing['sectionName'] = row['sectionName'] ?? existing['sectionName'];
        existing['sectionId'] = row['sectionId'] ?? existing['sectionId'];
        existing['status'] = row['status'] ?? existing['status'];
        existing['studentName'] = row['studentName'] ?? existing['studentName'];
        existing['studentCode'] = row['studentCode'] ?? existing['studentCode'];
        existing['studentUserId'] = row['studentUserId'] ?? existing['studentUserId'];
        return;
      }
      existing['paymentStatus'] = row['paymentStatus'] ?? existing['paymentStatus'];
      existing['amountDue'] = row['amountDue'] ?? existing['amountDue'];
      existing['parentName'] = row['parentName'] ?? existing['parentName'];
      existing['parentPhone'] = row['parentPhone'] ?? existing['parentPhone'];
      existing['studentCode'] = existing['studentCode'] ?? row['studentCode'];
      existing['studentName'] = existing['studentName'] ?? row['studentName'];
      existing['rollNumber'] = existing['rollNumber'] ?? row['rollNumber'];
    }

    for (final row in catalogRows) {
      put(row, fromCatalog: true);
    }
    for (final row in manageRows) {
      put(row, fromCatalog: false);
    }
    return byUser.values.toList();
  }

  List<Map<String, dynamic>> _visibleRows(List<Map<String, dynamic>> rows) {
    if (sectionId != null) {
      return rows.where((e) => e['sectionId']?.toString() == sectionId).toList();
    }
    if (classId == null) return rows;
    return rows.where((e) {
      final rowClassId = e['classId']?.toString();
      if (rowClassId != null) return rowClassId == classId;
      return e['sectionId'] != null;
    }).toList();
  }

  Future<List<Map<String, dynamic>>> _searchManagement(Api api) async {
    final data = await api.studentManagementSearch(
      q: searchCtrl.text.trim(),
      enrollmentStatus: statusFilter,
      page: 0,
      size: 100,
    );
    final manageTotal = (data['totalElements'] as num?)?.toInt() ?? 0;
    final managePages = (data['totalPages'] as num?)?.toInt() ?? 0;
    if (manageTotal > totalElements) totalElements = manageTotal;
    if (managePages > totalPages) totalPages = managePages;
    final items = _asMaps(data['items'] ?? data['content']);
    return [
      for (final row in items)
        {
          'id': row['id'],
          'studentUserId': row['userId'],
          'studentName': row['fullName'] ?? row['studentName'],
          'studentCode': row['studentCode'],
          'className': _displayClass(row['className']?.toString()),
          'sectionName': _displaySection(row['className']?.toString(), row['section']?.toString()),
          'status': row['enrollmentStatus'] ?? row['status'] ?? 'ACTIVE',
          'paymentStatus': row['paymentStatus'] ?? 'PENDING',
          'amountDue': row['amountDue'],
          'parentName': row['parentName'],
          'parentPhone': row['parentPhone'],
          'rollNumber': _rollFromCode(row['studentCode']?.toString()),
        },
    ];
  }

  Future<List<Map<String, dynamic>>> _searchCatalog(Api api) async {
    final ids = classId != null
        ? <String>[classId!]
        : [
            for (final c in catalogClasses)
              if (c['id'] != null) c['id'].toString(),
          ];
    if (ids.isEmpty) {
      totalPages = 0;
      totalElements = 0;
      return [];
    }
    final pages = await Future.wait([
      for (final id in ids)
        () async {
          try {
            final data = await api.classCatalogStudentsPage(
              id,
              sectionId: classId == id ? sectionId : (ids.length == 1 ? sectionId : null),
              status: statusFilter,
              q: searchCtrl.text.trim(),
              page: ids.length == 1 ? page : 0,
              size: ids.length == 1 ? _pageSize : 100,
            );
            return {'classId': id, 'page': data};
          } catch (_) {
            return {
              'classId': id,
              'page': <String, dynamic>{'content': <dynamic>[], 'totalElements': 0, 'totalPages': 0},
            };
          }
        }(),
    ]);
    final merged = <Map<String, dynamic>>[];
    var elements = 0;
    for (final entry in pages) {
      final catalogClassId = entry['classId']?.toString();
      final data = entry['page'] as Map<String, dynamic>;
      elements += (data['totalElements'] as num?)?.toInt() ?? 0;
      for (final row in _asMaps(data['content'] ?? data['items'])) {
        merged.add({...row, if (catalogClassId != null) 'classId': catalogClassId});
      }
    }
    if (sectionId != null && ids.length > 1) {
      merged.removeWhere((e) => e['sectionId']?.toString() != sectionId);
    }
    totalElements = ids.length == 1 ? elements : merged.length;
    totalPages = ids.length == 1
        ? (((pages.first['page'] as Map)['totalPages'] as num?)?.toInt() ?? 0)
        : (merged.isEmpty ? 0 : 1);
    return [
      for (final row in merged)
        {
          'id': row['id'],
          'studentUserId': row['studentUserId'],
          'studentName': row['studentName'] ?? 'Student',
          'studentCode': row['studentCode'],
          'className': row['className'],
          'classId': row['classId'],
          'sectionId': row['sectionId'],
          'sectionName': row['sectionName'],
          'status': row['status'] ?? 'ACTIVE',
          'paymentStatus': row['paymentStatus'] ?? 'PAID',
          'amountDue': row['amountDue'],
          'parentName': row['parentName'],
          'parentPhone': row['parentPhone'],
          'rollNumber': _rollFromCode(row['studentCode']?.toString()),
        },
    ];
  }

  String _displayClass(String? raw) {
    if (raw == null || raw.isEmpty || raw == '—') return '—';
    final lower = raw.toLowerCase();
    if (lower.startsWith('class') || lower.startsWith('grade')) return raw;
    return 'Class $raw';
  }

  String _displaySection(String? className, String? section) {
    if (section == null || section.isEmpty || section == '—') return '—';
    if (section.contains('-')) {
      final parts = section.split('-');
      if (parts.length >= 2) return parts.sublist(1).join('-');
    }
    return section;
  }

  String _rollFromCode(String? code) {
    if (code == null || code.isEmpty) return '—';
    final digits = RegExp(r'(\d+)\s*$').firstMatch(code)?.group(1);
    if (digits == null) return code;
    return int.tryParse(digits)?.toString() ?? digits;
  }

  int get _totalStudents => (summary?['totalStudents'] as num?)?.toInt() ?? totalElements;
  int get _activeStudents => (summary?['activeStudents'] as num?)?.toInt() ??
      enrollments.where((e) => (e['status']?.toString().toUpperCase() ?? '') == 'ACTIVE').length;
  int get _pendingAdmission =>
      (summary?['pendingAdmission'] as num?)?.toInt() ?? (_totalStudents - _activeStudents).clamp(0, _totalStudents);
  int get _feeDueCount {
    final fromSummary = (summary?['feeDueStudents'] as num?)?.toInt();
    if (fromSummary != null) return fromSummary;
    return enrollments.where((e) {
      final due = (e['amountDue'] as num?)?.toDouble() ?? 0;
      final pay = e['paymentStatus']?.toString().toUpperCase();
      return due > 0 || pay == 'PENDING' || pay == 'PARTIAL' || pay == 'UNPAID' || pay == 'OVERDUE';
    }).length;
  }

  Future<void> _addStudent() async {
    if (sections.isEmpty && classId != null) {
      showMessage(context, 'Create a section under Classes → Sections first, then assign students.');
      return;
    }
    final sid = sectionId;
    final sectionName = sid == null
        ? null
        : sections.where((s) => s['id']?.toString() == sid).map((s) => s['name']?.toString()).firstOrNull;
    final ok = await showSectionEnrollStudentDialog(
      context: context,
      ref: ref,
      sectionId: sid,
      studentUsers: studentUsers,
      sectionLabel: sectionName == null ? null : 'Section $sectionName',
      catalogClasses: catalogClasses,
      sections: sections,
      initialClassId: classId,
      catalogEnrollments: enrollments,
      excludeUserIds: {
        for (final row in enrollments)
          if (sid != null && row['sectionId']?.toString() == sid) row['studentUserId']?.toString(),
      }.whereType<String>().toSet(),
    );
    if (ok && mounted) await loadEnrollments(resetPage: true);
  }

  Future<void> _assignStudentSection(Map<String, dynamic> row) async {
    if (sections.isEmpty) {
      showMessage(context, 'Create a section under Classes → Sections first.');
      return;
    }
    final userId = row['studentUserId']?.toString();
    final named = [
      if (userId != null)
        {
          'id': userId,
          'fullName': row['studentName'] ?? 'Student',
        },
      ...studentUsers,
    ];
    final ok = await showSectionEnrollStudentDialog(
      context: context,
      ref: ref,
      studentUsers: named,
      catalogClasses: catalogClasses,
      sections: sections,
      initialClassId: classId ?? row['classId']?.toString(),
      currentEnrollmentId: row['id']?.toString(),
      currentSectionId: row['sectionId']?.toString(),
      catalogEnrollments: enrollments,
    );
    if (ok && mounted) {
      await loadEnrollments(resetPage: true);
      if (mounted) showMessage(context, 'Student assigned to section.');
    }
  }

  void _resetFilters() {
    setState(() {
      searchCtrl.clear();
      classId = null;
      sectionId = null;
      statusFilter = null;
      page = 0;
    });
    reloadSections();
  }

  void _viewProfile(Map<String, dynamic> row) {
    final userId = row['studentUserId']?.toString() ?? row['userId']?.toString();
    final recordId = row['sectionId'] == null ? row['id']?.toString() : null;
    if (userId != null && userId.isNotEmpty) {
      context.push('${SchoolTheme.managePrefix}/students/user/$userId');
      return;
    }
    if (recordId != null && recordId.isNotEmpty) {
      context.push('${SchoolTheme.managePrefix}/students/$recordId');
      return;
    }
    showMessage(context, 'This student does not have a profile record yet.');
  }

  Future<void> _promoteStudent(Map<String, dynamic> row) async {
    final enrollmentId = row['sectionId'] == null ? null : row['id']?.toString();
    final fromClassId = row['classId']?.toString() ?? classId;
    if (enrollmentId == null || fromClassId == null) {
      showMessage(context, 'Open a class section to promote this student.');
      return;
    }
    final target = await pickPromotionTarget(
      fromClassId: fromClassId,
      fromClassName: row['className']?.toString() ?? 'class',
    );
    if (target == null) return;
    try {
      await ref.read(apiProvider).promoteClassCatalogEnrollment(
            enrollmentId,
            target.toClassId,
            toSectionId: target.toSectionId,
          );
      if (mounted) {
        showMessage(context, 'Student promoted');
        await loadEnrollments(resetPage: true);
      }
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> _promoteClass() async {
    if (classId == null) {
      showMessage(context, 'Choose a class first');
      return;
    }
    final current = catalogClasses.where((row) => row['id']?.toString() == classId).toList();
    final target = await pickPromotionTarget(
      fromClassId: classId!,
      fromClassName: current.isEmpty ? 'class' : current.first['name']?.toString() ?? 'class',
    );
    if (target == null) return;
    try {
      final moved = await ref.read(apiProvider).promoteClassCatalogClass(
            classId!,
            target.toClassId,
            toSectionId: target.toSectionId,
          );
      if (mounted) {
        showMessage(context, moved.isEmpty ? 'No active students to promote' : 'Promoted ${moved.length} student${moved.length == 1 ? '' : 's'}');
        await loadEnrollments(resetPage: true);
      }
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  String _classSectionLabel(Map<String, dynamic> row) {
    final cls = row['className']?.toString() ?? '—';
    final sec = row['sectionName']?.toString() ?? '—';
    return '$cls - $sec';
  }

  String _titleCase(String? value) {
    if (value == null || value.isEmpty) return '—';
    final lower = value.toLowerCase();
    return '${lower[0].toUpperCase()}${lower.substring(1)}';
  }

  String _comma(int n) {
    return n.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');
  }

  @override
  Widget build(BuildContext context) {
    if (catalogLoading && catalogClasses.isEmpty) {
      return const ColoredBox(
        color: Colors.white,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (catalogError != null && catalogClasses.isEmpty) {
      return ColoredBox(
        color: Colors.white,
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
    try {
      return _buildPage(context);
    } catch (err) {
      return _crashFallback(err);
    }
  }

  Widget _crashFallback(Object err) {
    return ColoredBox(
      color: Colors.white,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const EmptyView(title: 'Students could not be shown', detail: 'A layout error stopped this page. Retry to load it again.'),
              const SizedBox(height: 8),
              Text('$err', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade700, fontSize: 12)),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => loadCatalogBase().then((_) {
                  if (mounted) reloadSections();
                }),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPage(BuildContext context) {
    return ColoredBox(
      color: Colors.white,
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
        child: Scrollbar(
          controller: _pageScroll,
          thumbVisibility: appUseDesktopScrollbar(context),
          child: ListView(
            controller: _pageScroll,
            primary: false,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
          _topBar(context),
          const SizedBox(height: 8),
          _kpiGrid(),
          const SizedBox(height: 28),
          _filters(context),
          const SizedBox(height: 28),
          _studentsHeader(),
          const SizedBox(height: 12),
          if (rowsError != null) ...[
            EmptyView(title: 'Could not load students', detail: rowsError!),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton(onPressed: () => loadEnrollments(resetPage: true), child: const Text('Retry')),
            ),
          ] else if (loadingRows)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (enrollments.isEmpty)
            EmptyView(
              title: 'No students',
              detail: sectionId != null
                  ? 'No students in this section yet. Tap Add Student to enroll someone here.'
                  : (classId != null
                      ? 'No students in this class yet. Tap Add Student or choose All Classes.'
                      : 'Add a student or pick another class/section.'),
            )
          else
            for (final row in enrollments) ...[
              _studentCard(context, row),
              const SizedBox(height: 12),
            ],
          if (!loadingRows && totalPages > 1) _pager(),
        ],
          ),
        ),
      ),
    );
  }

  Widget _topBar(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final title = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Student Directory',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                    letterSpacing: -0.5,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              catalogAdmin
                  ? 'Academic Year $_academicYear · All enrolled students'
                  : 'Academic Year $_academicYear · Students in your assigned sections only',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
            ),
          ],
        );
        final addBtn = catalogAdmin
            ? Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (classId != null)
                    OutlinedButton.icon(
                      onPressed: _promoteClass,
                      icon: const Icon(Icons.upgrade, size: 18),
                      label: const Text('Promote class'),
                    ),
                  FilledButton.icon(
                    onPressed: _addStudent,
                    style: classesHeaderButtonStyle(),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add Student'),
                  ),
                ],
              )
            : null;
        return classesHeaderBar(context: context, constraints: c, title: title, action: addBtn);
      },
    );
  }

  Widget _kpiGrid() {
    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth > 700 ? 2 : 1;
        const gap = 28.0;
        final maxW = c.maxWidth.isFinite && c.maxWidth > 0 ? c.maxWidth : 320.0;
        final width = cols == 1 ? maxW : (maxW - gap) / 2;
        final cards = [
          _kpiCard('Total Students', _comma(_totalStudents), 'Across all classes', const Color(0xFF5B4BFF)),
          _kpiCard('Active Students', _comma(_activeStudents), 'Currently enrolled', const Color(0xFF16A34A)),
          _kpiCard('Pending Admission', _comma(_pendingAdmission), 'New applications', const Color(0xFF0F172A)),
          _kpiCard('Fee Due', _comma(_feeDueCount), 'Students with outstanding fees', const Color(0xFF0F172A)),
        ];
        return Wrap(
          spacing: gap,
          runSpacing: 20,
          children: [for (final card in cards) SizedBox(width: width, child: card)],
        );
      },
    );
  }

  Widget _kpiCard(String label, String value, String hint, Color valueColor) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
        const SizedBox(height: 6),
        Text(value, style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: valueColor, height: 1.1)),
        const SizedBox(height: 4),
        Text(hint, style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
      ],
    );
  }

  Widget _filters(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Search and filters', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        const SizedBox(height: 12),
        AppTextField(
          controller: searchCtrl,
          hintText: 'Search by student name, ID, admission no. or parent…',
          prefixIconData: Icons.search,
          onSubmitted: (_) => loadEnrollments(resetPage: true),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, c) {
            final stacked = c.maxWidth < 640;
            const allValue = '__all__';
            final classIds = {for (final item in catalogClasses) item['id']?.toString()};
            final classValue = classIds.contains(classId) ? classId! : allValue;
            final classField = AppDropdownField<String>(
              value: classValue,
              hint: const Text('All Classes'),
              items: [
                const DropdownMenuItem(value: allValue, child: Text('All Classes')),
                for (final item in catalogClasses)
                  if (item['id'] != null)
                    DropdownMenuItem(value: item['id'].toString(), child: Text(item['name']?.toString() ?? 'Class')),
              ],
              onChanged: (v) {
                setState(() {
                  classId = (v == null || v == allValue) ? null : v;
                  sectionId = null;
                });
                reloadSections();
              },
            );
            final classSections = classId == null
                ? sections
                : sections.where((s) => s['classId']?.toString() == classId).toList();
            final sectionIds = {for (final s in classSections) s['id']?.toString()};
            final sectionValue = sectionIds.contains(sectionId) ? sectionId! : allValue;
            final sectionField = AppDropdownField<String>(
              value: sectionValue,
              hint: const Text('All Sections'),
              items: [
                const DropdownMenuItem(value: allValue, child: Text('All Sections')),
                for (final s in classSections)
                  if (s['id'] != null)
                    DropdownMenuItem(
                      value: s['id'].toString(),
                      child: Text('Section ${s['name']}'),
                    ),
              ],
              onChanged: (v) {
                setState(() => sectionId = (v == null || v == allValue) ? null : v);
                loadEnrollments(resetPage: true);
              },
            );
            final statusField = AppDropdownField<String>(
              value: statusFilter ?? allValue,
              hint: const Text('All Statuses'),
              items: const [
                DropdownMenuItem(value: allValue, child: Text('All Statuses')),
                DropdownMenuItem(value: 'ACTIVE', child: Text('Active')),
                DropdownMenuItem(value: 'INACTIVE', child: Text('Inactive')),
                DropdownMenuItem(value: 'TRANSFERRED', child: Text('Transferred')),
                DropdownMenuItem(value: 'GRADUATED', child: Text('Graduated')),
              ],
              onChanged: (v) {
                setState(() => statusFilter = (v == null || v == allValue) ? null : v);
                loadEnrollments(resetPage: true);
              },
            );
            final reset = SizedBox(
              height: 56,
              child: OutlinedButton(
                onPressed: _resetFilters,
                style: OutlinedButton.styleFrom(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Reset Filters'),
              ),
            );
            if (stacked) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  classField,
                  const SizedBox(height: 10),
                  sectionField,
                  const SizedBox(height: 10),
                  statusField,
                  const SizedBox(height: 10),
                  reset,
                ],
              );
            }
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: classField),
                    const SizedBox(width: 12),
                    Expanded(child: sectionField),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: statusField),
                    const SizedBox(width: 12),
                    Expanded(child: reset),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _studentsHeader() {
    final count = loadingRows ? '…' : '$totalElements records';
    return Row(
      children: [
        const Text('Students', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        const Spacer(),
        Text(count, style: TextStyle(color: Colors.grey.shade500, fontSize: 13)),
      ],
    );
  }

  Widget _studentCard(BuildContext context, Map<String, dynamic> row) {
    final status = (row['status']?.toString() ?? 'ACTIVE').toUpperCase();
    final active = status == 'ACTIVE';
    final fee = _titleCase(row['paymentStatus']?.toString());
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
              CircleAvatar(
                radius: 22,
                backgroundColor: const Color(0xFFF1F5F9),
                child: Icon(Icons.person_outline, color: Colors.grey.shade600),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row['studentName']?.toString() ?? 'Student',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Color(0xFF0F172A)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      row['studentCode']?.toString() ?? '—',
                      style: TextStyle(color: Colors.grey.shade500, fontSize: 12, letterSpacing: 0.2),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: active ? const Color(0xFFDCFCE7) : Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _titleCase(status),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: active ? const Color(0xFF16A34A) : Colors.grey.shade700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, c) {
              final stacked = c.maxWidth < 420;
              final classCol = _metaCol('Class / Section', _classSectionLabel(row));
              final rollCol = _metaCol('Roll Number', row['rollNumber']?.toString() ?? '—');
              if (stacked) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [classCol, const SizedBox(height: 12), rollCol],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: classCol),
                  Expanded(child: rollCol),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          _metaCol('Fee Status', fee),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _viewProfile(row),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('View Profile'),
                ),
              ),
              if (catalogAdmin) ...[
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _assignStudentSection(row),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('Assign section'),
                ),
              ),
              ],
            ],
          ),
          if (catalogAdmin && row['sectionId'] != null && (row['status']?.toString() ?? 'ACTIVE').toUpperCase() == 'ACTIVE') ...[
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => _promoteStudent(row),
              child: const Text('Promote to next class'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _metaCol(String label, String value) {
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

  Widget _pager() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          onPressed: page > 0
              ? () {
                  page--;
                  loadEnrollments();
                }
              : null,
          icon: const Icon(Icons.chevron_left),
        ),
        Text('Page ${page + 1} / $totalPages'),
        IconButton(
          onPressed: page + 1 < totalPages
              ? () {
                  page++;
                  loadEnrollments();
                }
              : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }
}

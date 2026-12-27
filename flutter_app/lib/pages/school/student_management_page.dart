import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../widgets.dart';
import '../school/school_enterprise_charts.dart';

/// OnCoaching admin — paginated student management (data from API / DB).
class StudentManagementPage extends ConsumerStatefulWidget {
  const StudentManagementPage({super.key, this.embeddedInSchoolManage = false});

  final bool embeddedInSchoolManage;

  @override
  ConsumerState<StudentManagementPage> createState() => _StudentManagementPageState();
}

class _StudentManagementPageState extends ConsumerState<StudentManagementPage> {
  final searchCtrl = TextEditingController();
  final scrollCtrl = ScrollController();
  Map<String, dynamic>? summary;
  Map<String, dynamic> filters = {};
  final items = <Map<String, dynamic>>[];
  bool loading = true;
  bool loadingMore = false;
  String? error;
  int page = 0;
  int totalPages = 1;
  int totalElements = 0;
  static const pageSize = 20;

  String? academicSession;
  String? className;
  String? section;
  String? feeStatus;
  String? enrollmentStatus;

  @override
  void initState() {
    super.initState();
    academicSession = null;
    enrollmentStatus = 'ACTIVE';
    scrollCtrl.addListener(_onScroll);
    bootstrap();
  }

  @override
  void dispose() {
    searchCtrl.dispose();
    scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (loadingMore || page + 1 >= totalPages) return;
    if (!scrollCtrl.hasClients) return;
    final position = scrollCtrl.position;
    if (!position.hasPixels || !position.hasContentDimensions) return;
    if (position.pixels >= position.maxScrollExtent - 240) {
      loadPage(page + 1, append: true);
    }
  }

  Future<void> bootstrap() async {
    setState(() {
      loading = true;
      error = null;
    });
    final api = ref.read(apiProvider);
    Object? summaryErr;
    Map<String, dynamic>? sumResult;
    try {
      sumResult = await api.studentManagementSummary();
    } catch (err) {
      summaryErr = err;
    }
    try {
      final filt = await api.studentManagementFilters();
      if (!mounted) return;
      setState(() {
        summary = sumResult;
        filters = filt;
        enrollmentStatus = enrollmentStatus ?? 'ACTIVE';
        if (summaryErr != null) error = errorText(summaryErr);
      });
      await loadPage(0);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        loading = false;
      });
    }
  }

  List<String> _list(String key) {
    final v = filters[key];
    if (v is! List) return const [];
    return [for (final item in v) item.toString()];
  }

  Future<void> loadPage(int nextPage, {bool append = false}) async {
    if (append) {
      setState(() => loadingMore = true);
    } else {
      setState(() {
        loading = true;
        error = null;
      });
    }
    try {
      final result = await ref.read(apiProvider).studentManagementSearch(
            q: searchCtrl.text.trim(),
            academicSession: academicSession,
            className: _all(className) ? null : className,
            section: _all(section) ? null : section,
            feeStatus: _all(feeStatus) ? null : feeStatus,
            enrollmentStatus: enrollmentStatus,
            page: nextPage,
            size: pageSize,
          );
      final rows = List<Map<String, dynamic>>.from(result['items'] as List? ?? []);
      if (!mounted) return;
      setState(() {
        page = (result['page'] as num?)?.toInt() ?? nextPage;
        totalPages = (result['totalPages'] as num?)?.toInt() ?? 1;
        totalElements = (result['totalElements'] as num?)?.toInt() ?? rows.length;
        if (append) {
          items.addAll(rows);
        } else {
          items
            ..clear()
            ..addAll(rows);
        }
        error = null;
        loading = false;
        loadingMore = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        loading = false;
        loadingMore = false;
      });
    }
  }

  bool _all(String? v) => v == null || v.isEmpty || v.toLowerCase().startsWith('all');

  void _resetFilters() {
    setState(() {
      searchCtrl.clear();
      academicSession = null;
      className = null;
      section = null;
      feeStatus = null;
      enrollmentStatus = 'ACTIVE';
    });
    loadPage(0);
  }

  void _chat(Map<String, dynamic> row) {
    final userId = row['userId']?.toString();
    if (userId == null || userId.isEmpty) {
      showMessage(context, 'No login linked for this student');
      return;
    }
    context.push('/menu/helpdesk/chat', extra: {
      'userId': userId,
      'name': row['fullName']?.toString() ?? 'Student',
      'direct': true,
    });
  }

  void _feeDetails(Map<String, dynamic> row) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Fee details — ${row['fullName']}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Status: ${row['paymentStatus']}'),
            Text('Total fee: ${money((row['totalFee'] as num?)?.toDouble() ?? 0)}'),
            Text('Paid: ${money((row['amountPaid'] as num?)?.toDouble() ?? 0)}'),
            Text('Due: ${money((row['amountDue'] as num?)?.toDouble() ?? 0)}'),
          ],
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
      ),
    );
  }

  Future<void> _addStudent() async {
    await context.push('/school/manage/admission');
    if (mounted) {
      final sum = await ref.read(apiProvider).studentManagementSummary();
      setState(() => summary = sum);
      await loadPage(0);
    }
  }

  String _formatCompactMoney(num? value) {
    if (value == null) return '₹0';
    final v = value.toDouble();
    if (v >= 100000) return '₹${(v / 100000).toStringAsFixed(1)}L';
    return money(v);
  }

  Widget _buildContent(BuildContext context, bool canManage) {
    if (loading && items.isEmpty && summary == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (error != null && items.isEmpty && summary == null) {
      return EmptyView(title: error!, detail: 'Check that the API gateway is running and academic-service is up to date.');
    }

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: Scrollbar(
        controller: scrollCtrl,
        thumbVisibility: appUseDesktopScrollbar(context),
        trackVisibility: appUseDesktopScrollbar(context),
        interactive: true,
        child: ListView(
          controller: scrollCtrl,
          primary: false,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 88),
          children: [
          Text('OnCoaching', style: Theme.of(context).textTheme.labelLarge?.copyWith(color: const Color(0xFF64748B), fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(
            canManage ? 'Student Management' : 'My students',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          if (error != null) ...[
            const SizedBox(height: 12),
            Text(error!, style: const TextStyle(color: AppColors.error)),
          ],
          const SizedBox(height: 16),
          if (summary != null) _kpiRow(context),
          if (summary != null) const SizedBox(height: 20),
          if (filters.isNotEmpty) ...[
            _filterCard(context, canManage),
            const SizedBox(height: 16),
          ] else if (loading)
            const Padding(padding: EdgeInsets.symmetric(vertical: 24), child: Center(child: CircularProgressIndicator())),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                loading && items.isEmpty
                    ? 'Loading students…'
                    : '$totalElements students (showing ${items.length})',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              TextButton(onPressed: () => showMessage(context, 'Export uses current filters — full export via reports module.'), child: const Text('Export options')),
            ],
          ),
          const SizedBox(height: 8),
          if (loading && items.isEmpty)
            const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
          else if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Text(
                  canManage
                      ? 'No students match these filters.\nTry Reset or add a student.'
                      : 'No students in your assigned classes yet.\nAsk an administrator to assign a section or subject.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xFF64748B)),
                ),
              ),
            )
          else
            for (final row in items) _studentCard(context, row, canManage),
          if (loadingMore) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
          if (!loadingMore && page + 1 < totalPages)
            Center(child: TextButton(onPressed: () => loadPage(page + 1, append: true), child: const Text('Load more'))),
        ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(sessionProvider).role;
    final canManage = isAdmin(role);
    final content = _buildContent(context, canManage);
    final fab = canManage
        ? FloatingActionButton.extended(onPressed: _addStudent, icon: const Icon(Icons.add), label: const Text('Add Student'))
        : null;

    if (widget.embeddedInSchoolManage) {
      // No nested Scaffold — school shell already provides layout; nested scaffolds can render blank on web.
      return ColoredBox(
        color: const Color(0xFFF5F7FB),
        child: Stack(
          fit: StackFit.expand,
          children: [
            content,
            if (fab != null) Positioned(right: 20, bottom: 20, child: fab),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: fairylandAppBar(context, title: 'Student Management'),
      floatingActionButton: fab,
      body: content,
    );
  }

  Widget _kpiRow(BuildContext context) {
    final total = (summary?['totalStudents'] as num?)?.toInt() ?? 0;
    final active = (summary?['activeStudents'] as num?)?.toInt() ?? 0;
    final pending = (summary?['pendingFees'] as num?) ?? 0;
    final pct = (summary?['feesCollectedPercent'] as num?)?.toInt() ?? 0;
    return LayoutBuilder(
      builder: (context, c) {
        final width = c.maxWidth.isFinite && c.maxWidth > 0 ? c.maxWidth : 600;
        final cols = width > 900 ? 4 : (width > 520 ? 2 : 1);
        final cards = [
          DashboardStatCard(icon: Icons.groups_outlined, label: 'Total Students', value: _formatCount(total), subtitle: 'All enrolled students', color: const Color(0xFF3B82F6)),
          DashboardStatCard(icon: Icons.verified_outlined, label: 'Active Students', value: _formatCount(active), subtitle: 'Currently enrolled', color: const Color(0xFF22C55E)),
          DashboardStatCard(icon: Icons.pending_actions_outlined, label: 'Pending Fees', value: _formatCompactMoney(pending), subtitle: 'Outstanding amount', color: const Color(0xFFF97316)),
          DashboardStatCard(icon: Icons.payments_outlined, label: 'Fees Collected', value: '$pct%', subtitle: 'Of total fees due', color: const Color(0xFF8B5CF6)),
        ];
        final rows = <Widget>[];
        for (var i = 0; i < cards.length; i += cols) {
          final slice = cards.sublist(i, i + cols > cards.length ? cards.length : i + cols);
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var j = 0; j < slice.length; j++) ...[
                    if (j > 0) const SizedBox(width: 12),
                    Expanded(child: slice[j]),
                  ],
                ],
              ),
            ),
          );
          if (i + cols < cards.length) rows.add(const SizedBox(height: 12));
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
      },
    );
  }

  String _formatCount(int n) {
    if (n >= 100000) return '${(n / 100000).toStringAsFixed(2)}L'.replaceAll('.00L', 'L');
    return n.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');
  }

  Widget _filterCard(BuildContext context, bool canManage) {
    final sessions = ['All years', ..._list('academicSessions')];
    final classes = ['All Classes', ..._list('classes')];
    final sections = ['All Sections', ..._list('sections')];
    final fees = ['All Fee Statuses', ..._list('feeStatuses')];
    final enrolls = [..._list('enrollmentStatuses')];
    if (enrolls.isEmpty) {
      enrolls.addAll(const ['ACTIVE', 'INACTIVE', 'COMPLETED', 'DROPPED']);
    }

    return LayoutBuilder(
      builder: (context, outer) {
        final cardWidth = outer.maxWidth.isFinite && outer.maxWidth > 0
            ? outer.maxWidth
            : MediaQuery.sizeOf(context).width;
        return SizedBox(
          width: cardWidth,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
            Text('Student Management', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            if (canManage) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  onPressed: _addStudent,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add Student'),
                ),
              ),
            ],
            const SizedBox(height: 4),
            Text(
              canManage
                  ? 'Manage profiles, classes, fees and communication.'
                  : 'Students in classes and sections assigned to you. Other teachers’ students are hidden.',
              style: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
            ),
            const SizedBox(height: 16),
            AppTextField(
              controller: searchCtrl,
              hintText: 'Search student name, student ID, parent phone or email',
              prefixIconData: Icons.search,
              onSubmitted: (_) => loadPage(0),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _dropdown(
                  'Academic year',
                  academicSession ?? 'All years',
                  sessions,
                  (v) => setState(() => academicSession = (v == null || v == 'All years') ? null : v),
                ),
                _dropdown('Class', className ?? 'All Classes', classes, (v) => setState(() => className = v)),
                _dropdown('Section', section ?? 'All Sections', sections, (v) => setState(() => section = v)),
                _dropdown('Fee status', feeStatus ?? 'All Fee Statuses', fees, (v) => setState(() => feeStatus = v)),
                _dropdown('Student status', enrollmentStatus, enrolls, (v) => setState(() => enrollmentStatus = v)),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                FilledButton(onPressed: () => loadPage(0), child: const Text('Apply filters')),
                OutlinedButton(onPressed: _resetFilters, child: const Text('Reset')),
              ],
            ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _dropdown(String label, String? value, List<String> options, ValueChanged<String?> onChanged) {
    if (options.isEmpty) {
      return SizedBox(
        width: 220,
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            filled: true,
          ),
          child: Text(value ?? '—', style: const TextStyle(color: Color(0xFF64748B))),
        ),
      );
    }

    var selected = value;
    if (selected == null || !options.contains(selected)) {
      selected = options.first;
    }

    final decoration = InputDecoration(
      labelText: label,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
    );

    return SizedBox(
      width: 220,
      child: InputDecorator(
        decoration: decoration,
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            isExpanded: true,
            value: selected,
            items: [for (final o in options) DropdownMenuItem(value: o, child: Text(o, overflow: TextOverflow.ellipsis))],
            onChanged: (v) {
              if (v != null) onChanged(v);
            },
          ),
        ),
      ),
    );
  }

  Widget _studentCard(BuildContext context, Map<String, dynamic> row, bool canManage) {
    final status = (row['paymentStatus']?.toString().trim().isNotEmpty == true
            ? row['paymentStatus'].toString()
            : 'PENDING')
        .toUpperCase();
    final statusLabel = status.length == 1
        ? status
        : status[0] + status.substring(1).toLowerCase();
    final statusColor = switch (status) {
      'PAID' => const Color(0xFF22C55E),
      'PARTIAL' => const Color(0xFFF97316),
      _ => const Color(0xFFEF4444),
    };
    final att = (row['attendancePercent'] as num?)?.toInt() ?? 0;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFE5E7EB))),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(row['fullName']?.toString() ?? 'Student', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                Text('${row['studentCode']} · ${row['className']} – Section ${row['section']}', style: const TextStyle(color: Color(0xFF64748B), fontSize: 12)),
                Text('Parent: ${row['parentName']} · ${row['parentPhone']}', style: const TextStyle(color: Color(0xFF64748B), fontSize: 12)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: statusColor.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20)),
                      child: Text(statusLabel, style: TextStyle(color: statusColor, fontWeight: FontWeight.w600, fontSize: 11)),
                    ),
                    Text('Attendance $att%', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                _moneyChip('Total fee', money((row['totalFee'] as num?)?.toDouble() ?? 0)),
                _moneyChip('Paid', money((row['amountPaid'] as num?)?.toDouble() ?? 0), color: const Color(0xFF22C55E)),
                _moneyChip('Due', money((row['amountDue'] as num?)?.toDouble() ?? 0), color: const Color(0xFFEF4444)),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton(onPressed: () => _feeDetails(row), child: const Text('Fee details')),
                FilledButton(onPressed: () => _chat(row), child: const Text('Chat')),
                if (canManage)
                  TextButton(
                    onPressed: () {
                      final id = row['id']?.toString();
                      if (id == null || id.isEmpty) return;
                      context.push('/school/manage/students/$id');
                    },
                    child: const Text('View'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _moneyChip(String label, String value, {Color? color}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8))),
        Text(value, style: TextStyle(fontWeight: FontWeight.w700, color: color ?? const Color(0xFF1E293B))),
      ],
    );
  }
}

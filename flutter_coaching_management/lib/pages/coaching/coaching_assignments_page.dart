import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../theme/coach_layout.dart';
import '../../widgets/fairyland_app_bar.dart';

class CoachingAssignmentsPage extends ConsumerStatefulWidget {
  const CoachingAssignmentsPage({super.key, this.view});

  final String? view;

  @override
  ConsumerState<CoachingAssignmentsPage> createState() => _CoachingAssignmentsPageState();
}

class _CoachingAssignmentsPageState extends ConsumerState<CoachingAssignmentsPage> {
  List<Map<String, dynamic>> assignments = [];
  List<Map<String, dynamic>> submissions = [];
  List<Map<String, dynamic>> results = [];
  Map<String, dynamic> summary = {};
  late String view;
  bool loading = true;
  String? error;

  bool get staff {
    final role = ref.read(sessionProvider).role;
    return isAdmin(role) || role == 'TEACHER';
  }

  bool get admin => isAdmin(ref.read(sessionProvider).role);

  @override
  void initState() {
    super.initState();
    view = _normalize(widget.view);
    load();
  }

  @override
  void didUpdateWidget(covariant CoachingAssignmentsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.view != widget.view) {
      view = _normalize(widget.view);
      load();
    }
  }

  String _normalize(String? raw) {
    final value = (raw ?? '').trim().toLowerCase();
    if (staff) {
      const allowed = {'all', 'submissions', 'evaluate', 'results'};
      return allowed.contains(value) ? value : 'all';
    }
    const allowed = {'all', 'pending', 'submitted', 'results'};
    return allowed.contains(value) ? value : 'all';
  }

  Future<void> load() async {
    setState(() {
      loading = assignments.isEmpty && submissions.isEmpty && results.isEmpty;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      if (staff) {
        final rows = await api.coachingAssignments();
        var submissionRows = <Map<String, dynamic>>[];
        var resultRows = <Map<String, dynamic>>[];
        try {
          submissionRows = await api.coachingAssignmentSubmissions();
        } catch (_) {}
        try {
          resultRows = await api.coachingAssignmentResults();
        } catch (_) {}
        if (!mounted) return;
        setState(() {
          assignments = rows;
          submissions = submissionRows;
          results = resultRows;
          loading = false;
        });
      } else {
        final home = await api.coachingAssignmentHome();
        final rows = (home['assignments'] as List? ?? [])
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList();
        if (!mounted) return;
        setState(() {
          assignments = rows;
          summary = Map<String, dynamic>.from(home['summary'] as Map? ?? {});
          loading = false;
        });
      }
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        loading = false;
      });
    }
  }

  void _setView(String next) {
    final path = next == 'all' ? '/coaching/assignments' : '/coaching/assignments?view=$next';
    context.go(path);
  }

  Future<void> _open(String path) async {
    await context.push(path);
    if (mounted) await load();
  }

  List<Map<String, dynamic>> get studentRows {
    return assignments.where((row) {
      final status = row['myStatus']?.toString() ?? 'PENDING';
      return switch (view) {
        'pending' => status != 'SUBMITTED' && status != 'EVALUATED',
        'submitted' => status == 'SUBMITTED',
        'results' => status == 'EVALUATED',
        _ => true,
      };
    }).toList();
  }

  List<Map<String, dynamic>> get staffSubmissions {
    if (view == 'evaluate') {
      return submissions.where((row) => row['status']?.toString() == 'SUBMITTED').toList();
    }
    return submissions;
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(sessionProvider).role;
    final title = staff
        ? (admin ? 'All Assignments' : 'My Assignments')
        : 'My Assignments';
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: coachingAlignedAppBar(
        context,
        AppBar(
          automaticallyImplyLeading: false,
          leading: coachingAppBarLeading(context),
          title: Text(title),
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF0F172A),
          elevation: 0,
          actions: [
            if (staff)
              TextButton.icon(
                onPressed: () => _open('/coaching/assignments/new'),
                icon: const Icon(Icons.add),
                label: const Text('Create'),
              ),
          ],
        ),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: load,
              child: ListView(
                padding: CoachLayout.pagePadding(context),
                children: [
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(error!, style: const TextStyle(color: Color(0xFFB91C1C))),
                    ),
                  Text(
                    staff
                        ? (admin
                            ? 'Manage and monitor assignments across courses, subjects and teachers.'
                            : 'Assignments for your assigned courses and subjects.')
                        : 'Assignments for courses you have purchased.',
                    style: const TextStyle(color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 16),
                  if (staff) _staffStats() else _studentStats(),
                  const SizedBox(height: 20),
                  if (!staff) ..._studentList() else if (view == 'results') ..._resultList() else if (view == 'submissions' || view == 'evaluate') ..._submissionList() else ..._staffAssignmentList(),
                ],
              ),
            ),
      floatingActionButton: staff && role != 'STUDENT'
          ? FloatingActionButton.extended(
              onPressed: () => _open('/coaching/assignments/new'),
              icon: const Icon(Icons.add),
              label: const Text('Create Assignment'),
            )
          : null,
    );
  }

  Widget _studentStats() {
    final all = (summary['all'] as num?)?.toInt() ?? assignments.length;
    final pending = (summary['pending'] as num?)?.toInt() ?? 0;
    final submitted = (summary['submitted'] as num?)?.toInt() ?? 0;
    final resultCount = (summary['results'] as num?)?.toInt() ?? 0;
    return Row(
      children: [
        _StatChip(value: '$all', label: 'All', selected: view == 'all', onTap: () => _setView('all')),
        _StatChip(value: '$pending', label: 'Pending', selected: view == 'pending', onTap: () => _setView('pending')),
        _StatChip(value: '$submitted', label: 'Submitted', selected: view == 'submitted', onTap: () => _setView('submitted')),
        _StatChip(value: '$resultCount', label: 'Results', selected: view == 'results', onTap: () => _setView('results')),
      ],
    );
  }

  Widget _staffStats() {
    final pendingReview = submissions.where((row) => row['status'] == 'SUBMITTED').length;
    return Row(
      children: [
        _StatChip(value: '${assignments.length}', label: 'All', selected: view == 'all', onTap: () => _setView('all')),
        _StatChip(
          value: '${submissions.length}',
          label: 'Submissions',
          selected: view == 'submissions',
          onTap: () => _setView('submissions'),
        ),
        _StatChip(
          value: '$pendingReview',
          label: admin ? 'Review' : 'Evaluate',
          selected: view == 'evaluate',
          onTap: () => _setView('evaluate'),
        ),
        _StatChip(value: '${results.length}', label: 'Results', selected: view == 'results', onTap: () => _setView('results')),
      ],
    );
  }

  List<Widget> _studentList() {
    final rows = studentRows;
    return [
      const Text('My Assignments', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      const SizedBox(height: 12),
      if (rows.isEmpty)
        const _EmptyCard(message: 'No assignments in this list yet.')
      else
        for (final row in rows) _StudentAssignmentCard(row: row, onOpen: _open),
    ];
  }

  List<Widget> _staffAssignmentList() {
    return [
      Text(admin ? 'All Assignments' : 'My Assignments', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      const SizedBox(height: 12),
      if (assignments.isEmpty)
        const _EmptyCard(message: 'No assignments yet. Create one and assign it to a course.')
      else
        for (final row in assignments) _StaffAssignmentCard(row: row, onOpen: _open),
    ];
  }

  List<Widget> _submissionList() {
    final rows = staffSubmissions;
    return [
      Text(view == 'evaluate' ? 'Evaluate' : 'Submissions', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      const SizedBox(height: 12),
      if (rows.isEmpty)
        _EmptyCard(message: view == 'evaluate' ? 'No submitted work waiting for marks.' : 'No student submissions yet.')
      else
        for (final row in rows)
          _SubmissionCard(row: row, evaluate: view == 'evaluate' || row['status'] == 'SUBMITTED', onOpen: _open),
    ];
  }

  List<Widget> _resultList() {
    return [
      const Text('Results', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      const SizedBox(height: 12),
      if (results.isEmpty)
        const _EmptyCard(message: 'No evaluated assignments yet.')
      else
        for (final row in results) _ResultCard(row: row, onOpen: _open),
    ];
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.value,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String value;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Material(
          color: selected ? const Color(0xFF0F172A) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Column(
                children: [
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: selected ? Colors.white : const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      color: selected ? const Color(0xFFE2E8F0) : const Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StudentAssignmentCard extends StatelessWidget {
  const _StudentAssignmentCard({required this.row, required this.onOpen});

  final Map<String, dynamic> row;
  final Future<void> Function(String path) onOpen;

  @override
  Widget build(BuildContext context) {
    final status = row['myStatus']?.toString() ?? 'PENDING';
    final evaluated = status == 'EVALUATED';
    final submitted = status == 'SUBMITTED';
    final subject = row['subjectName']?.toString();
    final course = row['courseTitle']?.toString();
    final title = [
      if (course != null && course.isNotEmpty) course,
      if (subject != null && subject.isNotEmpty) subject,
      row['title']?.toString() ?? 'Assignment',
    ].join(' – ');
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_assignmentThumbnail(row) != null) ...[
              _assignmentThumbnail(row, wide: true)!,
              const SizedBox(height: 12),
            ],
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 8),
            _StatusBadge(status: evaluated ? 'Evaluated' : submitted ? 'Submitted' : 'Pending'),
            const SizedBox(height: 8),
            if (!evaluated) ...[
              Text('Teacher: ${row['teacherName'] ?? 'Teacher'}', style: const TextStyle(color: Color(0xFF475569))),
              Text('Due Date: ${_dueLabel(row['dueAt'])}', style: const TextStyle(color: Color(0xFF475569))),
            ] else
              Text(
                '${row['myMarks'] ?? '—'} / ${row['maxMarks'] ?? 50}',
                style: const TextStyle(color: Color(0xFF15803D), fontWeight: FontWeight.w800, fontSize: 22),
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: evaluated || submitted
                  ? OutlinedButton(
                      onPressed: () => onOpen('/coaching/assignments/${row['id']}'),
                      child: Text(evaluated ? 'View Result' : 'View submission'),
                    )
                  : FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0F172A),
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                      ),
                      onPressed: () => onOpen('/coaching/assignments/${row['id']}'),
                      child: const Text('View & Submit'),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StaffAssignmentCard extends StatelessWidget {
  const _StaffAssignmentCard({required this.row, required this.onOpen});

  final Map<String, dynamic> row;
  final Future<void> Function(String path) onOpen;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
        leading: _assignmentThumbnail(row),
        title: Text(row['title']?.toString() ?? 'Assignment', style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            [
              row['courseTitle'],
              row['subjectName'],
              row['teacherName'],
              'Due ${_dueLabel(row['dueAt'])}',
              '${row['needsReviewCount'] ?? 0} to review',
            ].where((item) => item != null && item.toString().isNotEmpty).join(' · '),
          ),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => onOpen('/coaching/assignments/${row['id']}'),
      ),
    );
  }
}

class _SubmissionCard extends StatelessWidget {
  const _SubmissionCard({required this.row, required this.evaluate, required this.onOpen});

  final Map<String, dynamic> row;
  final bool evaluate;
  final Future<void> Function(String path) onOpen;

  @override
  Widget build(BuildContext context) {
    final status = row['status']?.toString() ?? 'PENDING';
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      child: ListTile(
        title: Text(row['studentName']?.toString() ?? 'Student', style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text('${row['assignmentTitle'] ?? 'Assignment'} · ${_prettyStatus(status)}'),
        trailing: Text(evaluate && status == 'SUBMITTED' ? 'Evaluate' : 'Open'),
        onTap: () => onOpen('/coaching/assignments/${row['assignmentId']}?student=${row['studentUserId']}'),
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.row, required this.onOpen});

  final Map<String, dynamic> row;
  final Future<void> Function(String path) onOpen;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      child: ListTile(
        title: Text(row['title']?.toString() ?? 'Assignment', style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(
          [
            row['studentName'],
            row['courseTitle'] ?? row['batchName'],
            row['subjectName'],
            row['feedback'],
          ].where((item) => item != null && item.toString().trim().isNotEmpty).join(' · '),
        ),
        trailing: Text(
          '${row['marks'] ?? '—'} / ${row['maxMarks'] ?? 50}',
          style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF15803D)),
        ),
        onTap: () => onOpen('/coaching/assignments/${row['assignmentId']}'),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final evaluated = status == 'Evaluated';
    final submitted = status == 'Submitted';
    final bg = evaluated
        ? const Color(0xFFDCFCE7)
        : submitted
            ? const Color(0xFFDBEAFE)
            : const Color(0xFFFFEDD5);
    final fg = evaluated
        ? const Color(0xFF15803D)
        : submitted
            ? const Color(0xFF1D4ED8)
            : const Color(0xFFC2410C);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(status, style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 12)),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Text(message, style: const TextStyle(color: Color(0xFF64748B))),
      ),
    );
  }
}

Widget? _assignmentThumbnail(Map<String, dynamic> row, {bool wide = false}) {
  final url = row['thumbnailUrl']?.toString();
  if (url == null || url.isEmpty) return null;
  final image = Image.network(
    url,
    width: wide ? double.infinity : 56,
    height: wide ? 140 : 56,
    fit: BoxFit.cover,
    errorBuilder: (_, __, ___) => Container(
      width: wide ? double.infinity : 56,
      height: wide ? 140 : 56,
      color: const Color(0xFFF1F5F9),
      alignment: Alignment.center,
      child: const Icon(Icons.image_outlined, color: Color(0xFF94A3B8)),
    ),
  );
  return ClipRRect(
    borderRadius: BorderRadius.circular(wide ? 12 : 8),
    child: wide ? SizedBox(width: double.infinity, child: image) : image,
  );
}

String _dueLabel(dynamic value) {
  if (value == null || value.toString().isEmpty) return 'No due date';
  final parsed = DateTime.tryParse(value.toString())?.toLocal();
  if (parsed == null) return value.toString();
  const months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  return '${parsed.day} ${months[parsed.month - 1]}';
}

String _prettyStatus(String status) {
  return switch (status) {
    'SUBMITTED' => 'Submitted',
    'EVALUATED' => 'Evaluated',
    _ => 'Pending',
  };
}

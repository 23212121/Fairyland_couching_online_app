import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../api.dart';
import '../../../format.dart';
import '../../../session.dart';
import '../../../widgets.dart';
import '../school_theme.dart';

const _dayLabels = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];

Color _kindColor(String? kind) {
  switch (kind) {
    case 'LAB':
      return const Color(0xFFDBEAFE);
    case 'ACTIVITY':
      return const Color(0xFFEDE9FE);
    case 'BREAK':
      return const Color(0xFFF1F5F9);
    case 'SUBSTITUTION':
      return const Color(0xFFFFEDD5);
    default:
      return const Color(0xFFDCFCE7);
  }
}

Color _kindAccent(String? kind) {
  switch (kind) {
    case 'LAB':
      return const Color(0xFF2563EB);
    case 'ACTIVITY':
      return const Color(0xFF7C3AED);
    case 'BREAK':
      return const Color(0xFF64748B);
    case 'SUBSTITUTION':
      return const Color(0xFFEA580C);
    default:
      return const Color(0xFF16A34A);
  }
}

class WeeklyTimetablePage extends ConsumerStatefulWidget {
  const WeeklyTimetablePage({super.key, this.embedded = false});

  final bool embedded;

  @override
  ConsumerState<WeeklyTimetablePage> createState() => _WeeklyTimetablePageState();
}

class _WeeklyTimetablePageState extends ConsumerState<WeeklyTimetablePage> {
  Map<String, dynamic> data = {};
  bool loading = true;
  String? error;
  String? classFilter;
  String? teacherFilter;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = data.isEmpty;
      error = null;
    });
    try {
      final loaded = await ref.read(apiProvider).assignmentTimetable(className: classFilter, teacherId: teacherFilter);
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
    final session = ref.watch(sessionProvider);
    if (!canSchoolDashboard(session.role)) {
      return const EmptyView(title: 'School access only', detail: 'Sign in as a teacher or administrator.');
    }
    final stats = Map<String, dynamic>.from(data['stats'] as Map? ?? {});
    final slots = [
      for (final item in data['slots'] as List? ?? [])
        if (item is Map) Map<String, dynamic>.from(item),
    ];
    final assignments = [
      for (final item in data['assignments'] as List? ?? [])
        if (item is Map) Map<String, dynamic>.from(item),
    ];
    final classes = {
      for (final row in assignments) '${row['className'] ?? ''}${row['sectionName'] != null ? '-${row['sectionName']}' : ''}',
    }.where((name) => name.trim().isNotEmpty).toList()
      ..sort();

    return ColoredBox(
      color: const Color(0xFFF8FAFC),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Timetable', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: SchoolTheme.navy)),
                      const SizedBox(height: 4),
                      Text(
                        classFilter == null ? 'Weekly schedule for all assigned classes' : 'Visual timetable for $classFilter',
                        style: const TextStyle(color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                ),
                if (classes.isNotEmpty)
                  DropdownButton<String>(
                    value: classFilter ?? '',
                    hint: const Text('All classes'),
                    items: [
                      const DropdownMenuItem(value: '', child: Text('All classes')),
                      for (final name in classes) DropdownMenuItem(value: name, child: Text(name)),
                    ],
                    onChanged: (value) {
                      setState(() => classFilter = (value == null || value.isEmpty) ? null : value);
                      load();
                    },
                  ),
                const SizedBox(width: 8),
                if (isAdmin(session.role))
                  FilledButton.icon(
                    onPressed: () => context.go('${SchoolTheme.managePrefix}/classes/assignments'),
                    icon: const Icon(Icons.publish_outlined, size: 18),
                    label: const Text('Assign class'),
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF15803D)),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _stat('Total Periods', '${stats['totalPeriods'] ?? 0}', 'Per week', Icons.menu_book_outlined, const Color(0xFF16A34A)),
                _stat('Total Teachers', '${stats['totalTeachers'] ?? 0}', 'Assigned', Icons.groups_outlined, const Color(0xFF7C3AED)),
                _stat('Total Rooms', '${stats['totalRooms'] ?? 0}', 'In use', Icons.meeting_room_outlined, const Color(0xFF2563EB)),
                _stat('Conflicts', '${stats['conflicts'] ?? 0}', 'Need attention', Icons.swap_horiz, const Color(0xFFEA580C)),
                _stat('Status', stats['publishedStatus']?.toString() ?? 'Draft', 'Live timetable', Icons.verified_outlined, const Color(0xFF15803D)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Wrap(
              spacing: 12,
              children: const [
                _Legend(color: Color(0xFF16A34A), label: 'Lecture'),
                _Legend(color: Color(0xFF2563EB), label: 'Lab'),
                _Legend(color: Color(0xFF7C3AED), label: 'Activity'),
                _Legend(color: Color(0xFF64748B), label: 'Break'),
                _Legend(color: Color(0xFFEA580C), label: 'Substitution'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(error!, style: const TextStyle(color: AppColors.error)),
            ),
          Expanded(
            child: loading && slots.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : slots.isEmpty
                    ? const Center(child: Text('No periods yet. Assign a teacher to a class to fill the week.'))
                    : SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: _grid(slots),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _grid(List<Map<String, dynamic>> slots) {
    const colW = 150.0;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Table(
        defaultColumnWidth: const FixedColumnWidth(colW),
        columnWidths: const {0: FixedColumnWidth(110)},
        border: TableBorder.symmetric(inside: const BorderSide(color: Color(0xFFF1F5F9))),
        children: [
          TableRow(
            decoration: const BoxDecoration(color: Color(0xFFF8FAFC)),
            children: [
              _head('Time / Day'),
              for (final day in _dayLabels) _head(day),
            ],
          ),
          for (final slot in slots)
            TableRow(
              children: [
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${slot['label']}', style: const TextStyle(fontWeight: FontWeight.w800, color: SchoolTheme.navy)),
                      Text('${slot['startTime']} – ${slot['endTime']}', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                    ],
                  ),
                ),
                for (var i = 0; i < 6; i++) _cell(_cellAt(slot, i)),
              ],
            ),
        ],
      ),
    );
  }

  Map<String, dynamic>? _cellAt(Map<String, dynamic> slot, int index) {
    final cells = slot['cellsByDay'] as List? ?? [];
    if (index >= cells.length || cells[index] == null) return null;
    if (cells[index] is! Map) return null;
    final cell = Map<String, dynamic>.from(cells[index] as Map);
    if (cell['kind']?.toString() == 'EMPTY' || (cell['subjectName']?.toString() ?? '').isEmpty) return null;
    return cell;
  }

  Widget _cell(Map<String, dynamic>? cell) {
    if (cell == null) {
      return const SizedBox(height: 72, child: Center(child: Text('—', style: TextStyle(color: Color(0xFF94A3B8)))));
    }
    final kind = cell['kind']?.toString();
    return Container(
      height: 88,
      margin: const EdgeInsets.all(6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: _kindColor(kind),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(cell['subjectName']?.toString() ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, color: _kindAccent(kind))),
          Text(cell['teacherName']?.toString() ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Color(0xFF334155))),
          Text(
            [
              if ((cell['room']?.toString() ?? '').isNotEmpty) cell['room'],
              if ((cell['sectionName']?.toString() ?? '').isNotEmpty) cell['sectionName'],
            ].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
          ),
        ],
      ),
    );
  }

  Widget _head(String label) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, color: SchoolTheme.navy)),
    );
  }

  Widget _stat(String label, String value, String detail, IconData icon, Color color) {
    return Container(
      width: 168,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(height: 8),
          Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w700, color: SchoolTheme.navy)),
          Text(detail, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
      ],
    );
  }
}

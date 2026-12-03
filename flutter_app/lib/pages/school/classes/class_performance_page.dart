import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../api.dart';
import '../../../format.dart';
import '../../../session.dart';
import '../../../widgets.dart';
import '../school_theme.dart';

class ClassPerformancePage extends ConsumerStatefulWidget {
  const ClassPerformancePage({super.key});

  @override
  ConsumerState<ClassPerformancePage> createState() => _ClassPerformancePageState();
}

class _ClassPerformancePageState extends ConsumerState<ClassPerformancePage> {
  List<Map<String, dynamic>> rows = [];
  bool loading = true;
  String? error;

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
    try {
      final loaded = await ref.read(apiProvider).classPerformance();
      if (!mounted) return;
      setState(() {
        rows = loaded;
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

  Future<void> _open(Map<String, dynamic> row) async {
    final homework = TextEditingController(text: row['homeworkStatus']?.toString() ?? 'PENDING');
    final marks = TextEditingController(text: row['testMarks']?.toString() ?? '');
    final remarks = TextEditingController(text: row['remarks']?.toString() ?? '');
    final improvement = TextEditingController(text: '');
    var marksValue = marks.text;
    var homeworkValue = homework.text;
    var remarksValue = remarks.text;
    var improvementValue = improvement.text;
    Map<String, dynamic> detail = {};
    try {
      if (row['studentUserId'] != null) {
        detail = await ref.read(apiProvider).classPerformanceDetail(
              row['studentUserId'].toString(),
              subject: row['subjectName']?.toString(),
            );
        improvement.text = detail['improvementAreas']?.toString() ?? '';
      }
    } catch (_) {}
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(row['studentName']?.toString() ?? 'Student'),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('${row['className']} · ${row['subjectName']}', style: const TextStyle(color: Color(0xFF64748B))),
                const SizedBox(height: 12),
                AppTextField(
                  label: 'Test marks / 100',
                  controller: marks,
                  keyboardType: TextInputType.number,
                  onChanged: (value) => marksValue = value,
                ),
                AppTextField(
                  label: 'Homework (COMPLETED / PENDING)',
                  controller: homework,
                  onChanged: (value) => homeworkValue = value,
                ),
                AppTextField(
                  label: 'Teacher remarks',
                  controller: remarks,
                  maxLines: 2,
                  onChanged: (value) => remarksValue = value,
                ),
                AppTextField(
                  label: 'Improvement areas',
                  controller: improvement,
                  maxLines: 2,
                  onChanged: (value) => improvementValue = value,
                ),
                const SizedBox(height: 12),
                const Text('Audit history', style: TextStyle(fontWeight: FontWeight.w700)),
                for (final item in detail['history'] as List? ?? [])
                  if (item is Map)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${item['fieldName']} → ${item['newValue']}'),
                      subtitle: Text('${item['teacherName']} · previous ${item['previousValue'] ?? '—'}'),
                    ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Close')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(apiProvider).updateClassPerformance({
        'studentUserId': row['studentUserId'],
        'className': row['className'],
        'sectionName': row['sectionName'],
        'subjectName': row['subjectName'],
        'testMarks': int.tryParse(marksValue.trim()),
        'testMax': 100,
        'homeworkStatus': homeworkValue.trim(),
        'remarks': remarksValue.trim(),
        'improvementAreas': improvementValue.trim(),
      });
      await load();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    if (!canSchoolDashboard(session.role)) {
      return const EmptyView(title: 'School access only', detail: 'Sign in as a teacher or administrator.');
    }
    if (loading && rows.isEmpty) return const Center(child: CircularProgressIndicator());
    return ColoredBox(
      color: const Color(0xFFF8FAFC),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
        children: [
          Text('Student performance', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: SchoolTheme.navy)),
          const SizedBox(height: 4),
          const Text('Assigned classes only. Every update keeps teacher, date, previous value and new value.', style: TextStyle(color: Color(0xFF64748B))),
          if (error != null) ...[const SizedBox(height: 8), Text(error!, style: const TextStyle(color: AppColors.error))],
          const SizedBox(height: 16),
          if (rows.isEmpty)
            const Card(
              child: ListTile(
                title: Text('No student performance yet'),
                subtitle: Text('Enroll students in a class, then tap a row to add marks, homework and remarks.'),
              ),
            )
          else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
              columns: const [
                DataColumn(label: Text('Student')),
                DataColumn(label: Text('Class')),
                DataColumn(label: Text('Subject')),
                DataColumn(label: Text('Attendance')),
                DataColumn(label: Text('Test marks')),
                DataColumn(label: Text('Homework')),
                DataColumn(label: Text('Performance')),
              ],
              rows: [
                for (final row in rows)
                  DataRow(
                    onSelectChanged: (_) => _open(row),
                    cells: [
                      DataCell(Text(row['studentName']?.toString() ?? '')),
                      DataCell(Text('${row['className'] ?? ''} ${row['sectionName'] ?? ''}')),
                      DataCell(Text(row['subjectName']?.toString() ?? '')),
                      DataCell(Text(row['attendancePercent'] == null ? '—' : '${row['attendancePercent']}%')),
                      DataCell(Text(row['testMarks'] == null ? '—' : '${row['testMarks']}/${row['testMax'] ?? 100}')),
                      DataCell(Text(row['homeworkStatus']?.toString() ?? 'PENDING')),
                      DataCell(Text(row['performanceBand']?.toString() ?? '—')),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

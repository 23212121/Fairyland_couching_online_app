import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../api.dart';
import '../../../widgets.dart';
import '../school_theme.dart';

/// Admin multi-select assign teachers and students to a coaching batch (section).
Future<bool> showBatchAssignDialog({
  required BuildContext context,
  required WidgetRef ref,
  required String sectionId,
  required String batchLabel,
  required List<Map<String, dynamic>> teachers,
  required List<Map<String, dynamic>> students,
}) async {
  final api = ref.read(apiProvider);
  Map<String, dynamic> current = {};
  try {
    current = await api.classCatalogBatchAssignments(sectionId);
  } catch (err) {
    if (context.mounted) showMessage(context, errorText(err));
    return false;
  }

  final selectedTeachers = <String>{
    ...((current['teacherIds'] as List? ?? []).map((e) => e.toString())),
    if (current['classTeacherId'] != null) current['classTeacherId'].toString(),
  };
  final selectedStudents = <String>{
    ...(current['studentUserIds'] as List? ?? []).map((e) => e.toString()),
  };
  final phoneCtrl = TextEditingController();

  if (!context.mounted) return false;
  List<String>? savedPhones;
  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) {
        return AlertDialog(
          title: Text('Assign batch — $batchLabel'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Teachers and students who belong to this batch see videos, tests, and live classes scoped to it.',
                    style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 16),
                  const Text('Teachers (multi-select)', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final t in teachers)
                        FilterChip(
                          label: Text(t['fullName']?.toString() ?? 'Teacher'),
                          selected: selectedTeachers.contains(t['id']?.toString()),
                          onSelected: (on) => setLocal(() {
                            final id = t['id']?.toString();
                            if (id == null) return;
                            if (on) {
                              selectedTeachers.add(id);
                            } else {
                              selectedTeachers.remove(id);
                            }
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text('Students (multi-select)', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  if (students.isEmpty)
                    const Text('No student accounts loaded. Add students in Student Management first.')
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 180),
                      child: ListView(
                        shrinkWrap: true,
                        children: [
                          for (final s in students)
                            CheckboxListTile(
                              dense: true,
                              title: Text(s['fullName']?.toString() ?? 'Student'),
                              subtitle: Text(
                                [s['email'], s['phone']].whereType<String>().where((v) => v.isNotEmpty).join(' · '),
                              ),
                              value: selectedStudents.contains(s['id']?.toString()),
                              onChanged: (on) => setLocal(() {
                                final id = s['id']?.toString();
                                if (id == null) return;
                                if (on == true) {
                                  selectedStudents.add(id);
                                } else {
                                  selectedStudents.remove(id);
                                }
                              }),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  const Text('Or add by mobile (online coaching)', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Mobile numbers',
                      hintText: '9000001001, 9000001002',
                      border: OutlineInputBorder(),
                      helperText: 'Comma-separated. Matched to student profile phone after self-payment too.',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                savedPhones = phoneCtrl.text
                    .split(RegExp(r'[,;\n]+'))
                    .map((s) => s.trim())
                    .where((s) => s.isNotEmpty)
                    .toList();
                Navigator.pop(ctx, true);
              },
              child: const Text('Save assignments'),
            ),
          ],
        );
      },
    ),
  );

  if (saved != true) {
    phoneCtrl.dispose();
    return false;
  }
  final phones = savedPhones ?? [];

  try {
    final result = await api.assignClassCatalogBatchMembers(
      sectionId,
      teacherIds: selectedTeachers.toList(),
      studentUserIds: selectedStudents.toList(),
      studentPhones: phones.isEmpty ? null : phones,
    );
    if (context.mounted) {
      final unknown = (result['unknownPhones'] as List? ?? []).map((e) => e.toString()).toList();
      var msg =
          'Assigned ${result['teachersAssigned']} teacher(s) and enrolled ${result['studentsEnrolled']} student(s).';
      if (unknown.isNotEmpty) {
        msg += ' Unknown phones: ${unknown.join(', ')}';
      }
      showMessage(context, msg);
    }
    return true;
  } catch (err) {
    if (context.mounted) showMessage(context, errorText(err));
    return false;
  } finally {
    phoneCtrl.dispose();
  }
}
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../widgets.dart';

/// Admin / teacher: schedule a live class (coaching dashboard quick action).
class AdminScheduleClassPage extends ConsumerStatefulWidget {
  const AdminScheduleClassPage({super.key});

  @override
  ConsumerState<AdminScheduleClassPage> createState() => _AdminScheduleClassPageState();
}

class _AdminScheduleClassPageState extends ConsumerState<AdminScheduleClassPage> {
  final title = TextEditingController();
  List<Map<String, dynamic>> catalogSubjects = [];
  String? subjectId;
  String? filterClassId;
  DateTime start = DateTime.now().add(const Duration(hours: 1));
  DateTime end = DateTime.now().add(const Duration(hours: 2));
  String? teacherId;
  List<Map<String, dynamic>> teachers = [];
  bool loading = true;
  bool saving = false;
  String? loadHint;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initFromRoute());
  }

  void _initFromRoute() {
    final classId = GoRouterState.of(context).uri.queryParameters['classId'];
    if (classId != null && classId.isNotEmpty) {
      filterClassId = classId;
    }
    _loadSubjects();
  }

  @override
  void dispose() {
    title.dispose();
    super.dispose();
  }

  Future<void> _loadSubjects() async {
    setState(() {
      loading = true;
      loadHint = null;
    });
    final api = ref.read(apiProvider);
    final rows = <Map<String, dynamic>>[];

    try {
      if (filterClassId != null) {
        final batchSubs = await api.classCatalogSubjects(filterClassId!);
        for (final s in batchSubs) {
          rows.add({
            'id': s['id']?.toString(),
            'label': s['subjectName']?.toString() ?? 'Subject',
          });
        }
      } else {
        final catalog = await api.classCatalogAllSubjects();
        for (final s in catalog) {
          final name = s['subjectName']?.toString() ?? 'Subject';
          final batch = s['className']?.toString() ?? '';
          rows.add({
            'id': s['id']?.toString(),
            'label': batch.isEmpty ? name : '$batch · $name',
          });
        }
      }
    } catch (err) {
      loadHint = errorText(err);
    }

    if (rows.isEmpty) {
      try {
        final courses = await api.courses();
        final details = await Future.wait(courses.map((c) => api.course(c['id'].toString())));
        for (final course in details) {
          final courseTitle = course['title']?.toString() ?? 'Course';
          for (final item in course['subjects'] as List? ?? []) {
            final sub = Map<String, dynamic>.from(item as Map);
            rows.add({
              'id': sub['id']?.toString(),
              'label': '$courseTitle · ${sub['title']}',
            });
          }
        }
        if (rows.isNotEmpty) loadHint = null;
      } catch (err) {
        loadHint ??= errorText(err);
      }
    }

    final admin = isAdmin(ref.read(sessionProvider).role);
    if (admin) {
      try {
        teachers = await api.users(role: 'TEACHER');
        teacherId = teachers.isEmpty ? null : teachers.first['id']?.toString();
      } catch (err) {
        loadHint ??= errorText(err);
        teachers = [];
        teacherId = null;
      }
    } else {
      teachers = [];
      teacherId = null;
    }

    if (!mounted) return;
    setState(() {
      catalogSubjects = rows;
      subjectId = rows.isEmpty ? null : rows.first['id']?.toString();
      loading = false;
      if (rows.isEmpty && loadHint == null) {
        loadHint = 'No subjects yet. Add subjects to the batch under Classes & subjects.';
      }
    });
  }

  Future<DateTime?> _pick(DateTime initial) async {
    final date = await showDatePicker(context: context, initialDate: initial, firstDate: DateTime.now(), lastDate: DateTime(2030));
    if (date == null || !mounted) return null;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(initial));
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _save() async {
    if (subjectId == null || title.text.trim().isEmpty) {
      showMessage(context, 'Choose a subject and enter a class title');
      return;
    }
    final admin = isAdmin(ref.read(sessionProvider).role);
    if (admin && (teacherId == null || teacherId!.isEmpty)) {
      showMessage(context, teachers.isEmpty ? 'Create a teacher account first' : 'Choose the teacher who will host this class');
      return;
    }
    setState(() => saving = true);
    try {
      await ref.read(apiProvider).scheduleClass({
        'subjectId': subjectId,
        'title': title.text.trim(),
        'startAt': start.toUtc().toIso8601String(),
        'endAt': end.toUtc().toIso8601String(),
        if (admin && teacherId != null) 'teacherId': teacherId,
      });
      if (!mounted) return;
      showMessage(context, 'Live class scheduled');
      context.pop();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: fairylandAppBar(context, title: 'Schedule class'),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                _formCard(
                  context,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Schedule live class', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(
                        filterClassId == null
                            ? 'Choose the batch subject, then set title and time.'
                            : 'Subjects for this batch only.',
                        style: const TextStyle(color: Color(0xFF64748B)),
                      ),
                      if (loadHint != null) ...[
                        const SizedBox(height: 8),
                        Text(loadHint!, style: const TextStyle(color: AppColors.error)),
                      ],
                      const AppFormFieldGap(),
                      AppDropdownField<String>(
                        label: 'Subject',
                        value: subjectId,
                        isRequired: true,
                        enabled: catalogSubjects.isNotEmpty,
                        prefixIconData: Icons.folder_outlined,
                        helperText: catalogSubjects.isEmpty ? 'Add batch subjects first' : null,
                        items: [
                          for (final s in catalogSubjects)
                            DropdownMenuItem(value: s['id']?.toString(), child: Text(s['label']?.toString() ?? 'Subject')),
                        ],
                        onChanged: catalogSubjects.isEmpty ? null : (v) => setState(() => subjectId = v),
                      ),
                      const AppFormFieldGap(),
                      AppTextField(label: 'Class title', controller: title, isRequired: true, prefixIconData: Icons.video_camera_front_outlined),
                      if (isAdmin(ref.watch(sessionProvider).role)) ...[
                        const AppFormFieldGap(),
                        AppDropdownField<String>(
                          label: 'Teacher',
                          value: teacherId,
                          isRequired: true,
                          enabled: teachers.isNotEmpty,
                          prefixIconData: Icons.person_outline,
                          helperText: teachers.isEmpty ? 'Create a teacher account first' : 'Host for this live class',
                          items: [
                            for (final teacher in teachers)
                              DropdownMenuItem(
                                value: teacher['id']?.toString(),
                                child: Text(teacher['fullName']?.toString() ?? teacher['email']?.toString() ?? 'Teacher'),
                              ),
                          ],
                          onChanged: teachers.isEmpty ? null : (v) => setState(() => teacherId = v),
                        ),
                      ],
                      const AppFormFieldGap(),
                      _dateTile('Starts', start, () async {
                        final p = await _pick(start);
                        if (p != null) {
                          setState(() {
                            start = p;
                            if (!end.isAfter(start)) end = start.add(const Duration(hours: 1));
                          });
                        }
                      }),
                      _dateTile('Ends', end, () async {
                        final p = await _pick(end);
                        if (p != null) setState(() => end = p);
                      }),
                      const AppFormFieldGap(height: 24),
                      FilledButton(
                        onPressed: saving || subjectId == null ? null : _save,
                        child: saving ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Schedule class'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _dateTile(String label, DateTime when, VoidCallback onTap) {
    return Material(
      color: AppColors.fieldFill,
      borderRadius: BorderRadius.circular(13),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: const BorderSide(color: AppColors.border)),
        leading: const Icon(Icons.schedule_outlined, color: AppColors.primary),
        title: Text(label),
        subtitle: Text(formatWhen(when.toUtc().toIso8601String())),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

Widget _formCard(BuildContext context, {required Widget child}) {
  return Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    elevation: 0,
    shadowColor: const Color(0x1A14213D),
    child: Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 12, offset: Offset(0, 4))],
      ),
      padding: const EdgeInsets.all(20),
      child: child,
    ),
  );
}
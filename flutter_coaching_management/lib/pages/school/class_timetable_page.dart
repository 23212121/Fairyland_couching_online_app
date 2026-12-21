import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../widgets.dart';
import 'school_dashboard_widgets.dart';
import 'school_theme.dart';

/// School manage · Class timetable — create slots, assign teachers (stored by teacher id), preview grid.
class ClassTimetablePage extends ConsumerStatefulWidget {
  const ClassTimetablePage({super.key});

  @override
  ConsumerState<ClassTimetablePage> createState() => _ClassTimetablePageState();
}

class _ClassTimetablePageState extends ConsumerState<ClassTimetablePage> {
  List<Map<String, dynamic>> teachers = [];
  List<Map<String, dynamic>> periods = [];
  List<Map<String, dynamic>> teacherSubjects = [];
  Map<String, dynamic>? dashData;
  bool loading = true;
  String? error;

  String? selectedTeacherId;
  String? selectedSubject;
  String? selectedClass;
  final startCtrl = TextEditingController(text: '08:00');
  final endCtrl = TextEditingController(text: '09:00');
  final subjectCtrl = TextEditingController();
  final classCtrl = TextEditingController();
  bool saving = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    startCtrl.dispose();
    endCtrl.dispose();
    subjectCtrl.dispose();
    classCtrl.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = teachers.isEmpty;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      final results = await Future.wait([
        api.users(role: 'TEACHER'),
        api.allClassPeriods(),
        api.schoolDashboard(date: DateTime.now()),
      ]);
      if (!mounted) return;
      setState(() {
        teachers = List<Map<String, dynamic>>.from(results[0] as List);
        periods = List<Map<String, dynamic>>.from(results[1] as List);
        dashData = Map<String, dynamic>.from(results[2] as Map);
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

  Future<void> _loadTeacherSubjects(String teacherId) async {
    setState(() {
      teacherSubjects = [];
      selectedSubject = null;
      selectedClass = null;
    });
    try {
      final rows = await ref.read(apiProvider).teacherSubjects(teacherId);
      if (!mounted) return;
      setState(() => teacherSubjects = rows);
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  List<String> get _subjectOptions {
    final names = <String>{};
    for (final row in teacherSubjects) {
      final name = row['subjectName']?.toString();
      if (name != null && name.isNotEmpty) names.add(name);
    }
    return names.toList()..sort();
  }

  List<String> get _classOptions {
    if (selectedSubject == null) return [];
    final names = <String>{};
    for (final row in teacherSubjects) {
      if (row['subjectName']?.toString() != selectedSubject) continue;
      final name = row['className']?.toString();
      if (name != null && name.isNotEmpty) names.add(name);
    }
    return names.toList()..sort();
  }

  Future<void> _save() async {
    final teacherId = selectedTeacherId;
    final subject = (selectedSubject ?? subjectCtrl.text).trim();
    final className = (selectedClass ?? classCtrl.text).trim();
    if (teacherId == null || subject.isEmpty || className.isEmpty) {
      showMessage(context, 'Choose teacher, subject, and class');
      return;
    }
    if (startCtrl.text.trim().isEmpty || endCtrl.text.trim().isEmpty) {
      showMessage(context, 'Enter start and end time');
      return;
    }
    setState(() => saving = true);
    try {
      await ref.read(apiProvider).addClassPeriod(
            teacherId,
            subject,
            className,
            startCtrl.text.trim(),
            endCtrl.text.trim(),
          );
      if (!mounted) return;
      setState(() => saving = false);
      showMessage(context, 'Class time saved');
      await load();
    } catch (err) {
      if (!mounted) return;
      setState(() => saving = false);
      showMessage(context, errorText(err));
    }
  }

  Future<void> _delete(String id) async {
    try {
      await ref.read(apiProvider).deleteClassPeriod(id);
      if (!mounted) return;
      await load();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  String _clock(dynamic value) {
    final text = value?.toString() ?? '';
    return text.length >= 5 ? text.substring(0, 5) : text;
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    if (!canSchoolDashboard(session.role)) {
      return const EmptyView(title: 'School access only', detail: 'Sign in as a teacher or administrator.');
    }
    if (loading && teachers.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.all(20),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          if (error != null) ...[
            Text(error!, style: const TextStyle(color: AppColors.error)),
            const SizedBox(height: 12),
          ],
          Text(
            isAdmin(session.role)
                ? 'Add class times and assign a teacher for each subject and class.'
                : 'Your class timetable. Only slots assigned to you are shown.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey.shade700),
          ),
          if (isAdmin(session.role)) ...[
          const SizedBox(height: 16),
          SchoolDashCard(
            title: 'New class time',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppDropdownField<String>(
                  label: 'Teacher',
                  value: selectedTeacherId,
                  prefixIconData: Icons.badge_outlined,
                  items: [
                    for (final t in teachers)
                      DropdownMenuItem(
                        value: t['id'].toString(),
                        child: Text(t['fullName']?.toString() ?? t['email']?.toString() ?? 'Teacher'),
                      ),
                  ],
                  onChanged: (id) {
                    setState(() => selectedTeacherId = id);
                    if (id != null) _loadTeacherSubjects(id);
                  },
                ),
                if (selectedTeacherId != null && teacherSubjects.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'No subjects for this teacher yet. Add them under Teacher profiles → Subject, or type below after we add manual fields.',
                      style: TextStyle(fontSize: 13, color: AppColors.error),
                    ),
                  ),
                const AppFormFieldGap(height: 12),
                if (_subjectOptions.isNotEmpty)
                  AppDropdownField<String>(
                    label: 'Subject',
                    value: selectedSubject,
                    prefixIconData: Icons.menu_book_outlined,
                    items: [for (final s in _subjectOptions) DropdownMenuItem(value: s, child: Text(s))],
                    onChanged: (v) => setState(() {
                      selectedSubject = v;
                      selectedClass = null;
                      subjectCtrl.text = v ?? '';
                      classCtrl.clear();
                    }),
                  )
                else
                  AppTextField(
                    label: 'Subject',
                    controller: subjectCtrl,
                    prefixIconData: Icons.menu_book_outlined,
                    onChanged: (v) => selectedSubject = v,
                  ),
                const AppFormFieldGap(height: 12),
                if (_classOptions.isNotEmpty)
                  AppDropdownField<String>(
                    label: 'Class',
                    value: selectedClass,
                    prefixIconData: Icons.class_outlined,
                    items: [for (final c in _classOptions) DropdownMenuItem(value: c, child: Text(c))],
                    onChanged: (v) => setState(() {
                      selectedClass = v;
                      classCtrl.text = v ?? '';
                    }),
                  )
                else
                  AppTextField(
                    label: 'Class',
                    controller: classCtrl,
                    prefixIconData: Icons.class_outlined,
                    onChanged: (v) => selectedClass = v,
                  ),
                const AppFormFieldGap(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        label: 'Start time',
                        controller: startCtrl,
                        prefixIconData: Icons.schedule_outlined,
                        hintText: '08:00',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AppTextField(
                        label: 'End time',
                        controller: endCtrl,
                        prefixIconData: Icons.schedule_outlined,
                        hintText: '09:00',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: saving ? null : _save,
                  icon: saving
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.save_outlined),
                  label: const Text('Save class time'),
                ),
              ],
            ),
          ),
          ],
          const SizedBox(height: 20),
          Text(
            isAdmin(session.role) ? 'Scheduled slots' : 'Your class times',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          if (periods.isEmpty)
            EmptyView(
              title: 'No class times yet',
              detail: isAdmin(session.role)
                  ? 'Use the form above to add the first slot.'
                  : 'When an administrator assigns your subject times, they appear here.',
            )
          else
            for (final row in periods)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: SchoolTheme.teal.withValues(alpha: 0.12),
                    child: const Icon(Icons.schedule, color: SchoolTheme.teal),
                  ),
                  title: Text('${row['subjectName']} · ${row['className']}'),
                  subtitle: Text(
                    '${row['teacherName'] ?? 'Teacher'}\n${_clock(row['startTime'])} – ${_clock(row['endTime'])}',
                  ),
                  isThreeLine: true,
                  trailing: isAdmin(session.role)
                      ? IconButton(
                          tooltip: 'Remove',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _delete(row['id'].toString()),
                        )
                      : null,
                ),
              ),
          if (isAdmin(session.role)) ...[
            const SizedBox(height: 20),
            classTimetableCard(context, dashData),
          ],
        ],
      ),
    );
  }
}

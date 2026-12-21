import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../widgets.dart';
import 'school_theme.dart';

/// School manage · Classes — assign each student to a class/section (stored by student user id).
class SchoolClassesPage extends ConsumerStatefulWidget {
  const SchoolClassesPage({super.key});

  @override
  ConsumerState<SchoolClassesPage> createState() => _SchoolClassesPageState();
}

class _SchoolClassesPageState extends ConsumerState<SchoolClassesPage> {
  List<Map<String, dynamic>> students = [];
  List<Map<String, dynamic>> assignments = [];
  List<String> classSuggestions = [];
  bool loading = true;
  String? error;
  String? selectedStudentId;
  String? selectedClassName;
  final classCtrl = TextEditingController();
  bool saving = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    classCtrl.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = students.isEmpty;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      final results = await Future.wait([
        api.users(role: 'STUDENT'),
        api.schoolStudentClasses(),
        api.studentManagementFilters().catchError((_) => <String, dynamic>{}),
      ]);
      if (!mounted) return;
      final filters = results[2] as Map<String, dynamic>;
      final classes = (filters['classes'] as List? ?? []).map((e) => e.toString()).where((s) => s.isNotEmpty).toList();
      setState(() {
        students = List<Map<String, dynamic>>.from(results[0] as List);
        assignments = List<Map<String, dynamic>>.from(results[1] as List);
        classSuggestions = classes;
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

  Future<void> _save() async {
    final studentId = selectedStudentId;
    final className = (selectedClassName ?? classCtrl.text).trim();
    if (studentId == null || className.isEmpty) {
      showMessage(context, 'Choose a student and enter a class name');
      return;
    }
    setState(() => saving = true);
    try {
      await ref.read(apiProvider).saveStudentClass(studentId, className);
      if (!mounted) return;
      setState(() => saving = false);
      showMessage(context, 'Class saved');
      classCtrl.clear();
      selectedClassName = null;
      selectedStudentId = null;
      await load();
    } catch (err) {
      if (!mounted) return;
      setState(() => saving = false);
      showMessage(context, errorText(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!canSchoolDashboard(ref.watch(sessionProvider).role)) {
      return const EmptyView(title: 'School access only', detail: 'Sign in as school staff.');
    }
    if (loading && students.isEmpty) {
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
            FilledButton(onPressed: load, child: const Text('Retry')),
            const SizedBox(height: 16),
          ],
          Text(
            'Assign students to classes (e.g. Class 10-A). Each row is stored with the student login id for reports and attendance.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey.shade700),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Assign class', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  if (students.isEmpty)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text('No student accounts yet. Register students from Admissions first.'),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () => context.push('${SchoolTheme.managePrefix}/admission'),
                          icon: const Icon(Icons.person_add_alt_1_outlined),
                          label: const Text('New admission'),
                        ),
                      ],
                    )
                  else ...[
                    AppDropdownField<String>(
                      label: 'Student',
                      value: selectedStudentId,
                      prefixIconData: Icons.person_outline,
                      items: [
                        for (final s in students)
                          DropdownMenuItem(
                            value: s['id'].toString(),
                            child: Text(s['fullName']?.toString() ?? s['email']?.toString() ?? 'Student'),
                          ),
                      ],
                      onChanged: (id) async {
                        setState(() => selectedStudentId = id);
                        if (id == null) return;
                        try {
                          final row = await ref.read(apiProvider).studentClass(id);
                          if (mounted && row != null) {
                            final name = row['className']?.toString() ?? '';
                            classCtrl.text = name;
                            selectedClassName = name.isEmpty ? null : name;
                          }
                        } catch (_) {}
                      },
                    ),
                    const AppFormFieldGap(height: 12),
                    if (classSuggestions.isNotEmpty)
                      AppDropdownField<String>(
                        label: 'Class name',
                        value: selectedClassName,
                        prefixIconData: Icons.class_outlined,
                        items: [
                          for (final c in classSuggestions) DropdownMenuItem(value: c, child: Text(c)),
                        ],
                        onChanged: (v) => setState(() {
                          selectedClassName = v;
                          classCtrl.text = v ?? '';
                        }),
                      )
                    else
                      AppTextField(
                        label: 'Class name',
                        controller: classCtrl,
                        prefixIconData: Icons.class_outlined,
                        hintText: 'e.g. Class 10-A',
                        onChanged: (v) => selectedClassName = v,
                      ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: saving ? null : _save,
                      icon: saving
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.save_outlined),
                      label: const Text('Save assignment'),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text('Current assignments', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (assignments.isEmpty)
            const EmptyView(title: 'No class assignments yet', detail: 'Use the form above to assign the first student.')
          else
            for (final row in assignments)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: SchoolTheme.primaryBlue.withValues(alpha: 0.1),
                    child: const Icon(Icons.class_outlined, color: SchoolTheme.primaryBlue),
                  ),
                  title: Text(row['studentName']?.toString() ?? 'Student'),
                  subtitle: Text(row['className']?.toString() ?? ''),
                  trailing: IconButton(
                    tooltip: 'Edit',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () {
                      setState(() {
                        selectedStudentId = row['studentId']?.toString();
                        final name = row['className']?.toString() ?? '';
                        classCtrl.text = name;
                        selectedClassName = name.isEmpty ? null : name;
                      });
                    },
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

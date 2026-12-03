import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../widgets.dart';
import 'school_theme.dart';

class SchoolHomeworkPage extends ConsumerStatefulWidget {
  const SchoolHomeworkPage({super.key});

  @override
  ConsumerState<SchoolHomeworkPage> createState() => _SchoolHomeworkPageState();
}

class _SchoolHomeworkPageState extends ConsumerState<SchoolHomeworkPage> {
  List<Map<String, dynamic>> items = [];
  List<Map<String, dynamic>> catalogClasses = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = items.isEmpty;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      final rows = await api.schoolHomework();
      var classes = <Map<String, dynamic>>[];
      try {
        classes = await api.classCatalogClasses();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        items = rows;
        catalogClasses = classes;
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

  Future<void> _create() async {
    if (catalogClasses.isEmpty) {
      showMessage(context, 'Create a class first');
      return;
    }
    final title = TextEditingController();
    final instructions = TextEditingController();
    String? classId = catalogClasses.first['id']?.toString();
    List<Map<String, dynamic>> sections = [];
    String? sectionId;
    if (classId != null) {
      try {
        sections = await ref.read(apiProvider).classCatalogSections(classId);
      } catch (_) {}
    }
    if (!mounted) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('New homework'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppTextField(label: 'Title', controller: title, isRequired: true),
                const AppFormFieldGap(),
                AppDropdownField<String>(
                  label: 'Class',
                  value: classId,
                  items: [
                    for (final row in catalogClasses)
                      DropdownMenuItem(value: row['id'].toString(), child: Text(row['name']?.toString() ?? 'Class')),
                  ],
                  onChanged: (value) async {
                    classId = value;
                    sectionId = null;
                    if (value == null) return;
                    try {
                      sections = await ref.read(apiProvider).classCatalogSections(value);
                    } catch (_) {
                      sections = [];
                    }
                    setLocal(() {});
                  },
                ),
                const AppFormFieldGap(),
                AppDropdownField<String>(
                  label: 'Section',
                  value: sectionId ?? '',
                  items: [
                    const DropdownMenuItem(value: '', child: Text('All sections')),
                    for (final row in sections)
                      DropdownMenuItem(value: row['id'].toString(), child: Text(row['name']?.toString() ?? 'Section')),
                  ],
                  onChanged: (value) => setLocal(() => sectionId = (value == null || value.isEmpty) ? null : value),
                ),
                const AppFormFieldGap(),
                AppTextField(label: 'Instructions', controller: instructions, maxLines: 3, minLines: 2),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Assign')),
          ],
        ),
      ),
    );
    if (saved != true || title.text.trim().isEmpty || classId == null) return;
    try {
      await ref.read(apiProvider).createSchoolHomework({
        'classId': classId,
        if (sectionId != null) 'sectionId': sectionId,
        'title': title.text.trim(),
        'instructions': instructions.text.trim(),
        'dueAt': DateTime.now().add(const Duration(days: 3)).toUtc().toIso8601String(),
      });
      await load();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> _submit(Map<String, dynamic> item) async {
    final answer = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(item['title']?.toString() ?? 'Submit homework'),
        content: AppTextField(label: 'Your answer', controller: answer, maxLines: 5, minLines: 3),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Submit')),
        ],
      ),
    );
    if (ok != true || answer.text.trim().isEmpty) return;
    try {
      await ref.read(apiProvider).submitSchoolHomework(item['id'].toString(), answer.text.trim());
      await load();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> _review(Map<String, dynamic> item) async {
    try {
      final rows = await ref.read(apiProvider).schoolHomeworkSubmissions(item['id'].toString());
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Submissions · ${item['title']}'),
          content: SizedBox(
            width: 480,
            height: 360,
            child: rows.isEmpty
                ? const Text('No submissions yet')
                : ListView(
                    children: [
                      for (final row in rows)
                        ListTile(
                          title: Text(row['studentName']?.toString() ?? 'Student'),
                          subtitle: Text('${row['status']} · ${row['answerText'] ?? ''}'),
                          trailing: TextButton(
                            onPressed: () async {
                              Navigator.pop(ctx);
                              final marks = TextEditingController(text: '10');
                              final remarks = TextEditingController();
                              final grade = await showDialog<bool>(
                                context: context,
                                builder: (gctx) => AlertDialog(
                                  title: Text('Grade ${row['studentName']}'),
                                  content: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      AppTextField(label: 'Marks', controller: marks, keyboardType: TextInputType.number),
                                      const AppFormFieldGap(),
                                      AppTextField(label: 'Remarks', controller: remarks),
                                    ],
                                  ),
                                  actions: [
                                    TextButton(onPressed: () => Navigator.pop(gctx, false), child: const Text('Cancel')),
                                    FilledButton(onPressed: () => Navigator.pop(gctx, true), child: const Text('Save')),
                                  ],
                                ),
                              );
                              if (grade == true) {
                                await ref.read(apiProvider).gradeSchoolHomework(
                                      item['id'].toString(),
                                      row['studentUserId'].toString(),
                                      int.tryParse(marks.text.trim()) ?? 0,
                                      remarks.text.trim(),
                                    );
                                await load();
                              }
                            },
                            child: const Text('Grade'),
                          ),
                        ),
                    ],
                  ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
        ),
      );
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(sessionProvider).role;
    final staff = isAdmin(role) || role == 'TEACHER';
    return ColoredBox(
      color: SchoolTheme.pageBg,
      child: RefreshIndicator(
        onRefresh: load,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                Expanded(child: Text('Homework', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800))),
                if (staff) FilledButton.icon(onPressed: _create, icon: const Icon(Icons.add), label: const Text('Assign')),
              ],
            ),
            const SizedBox(height: 8),
            const Text('Assigned by class and section. Students submit here; teachers grade from the same list.'),
            if (error != null) ...[
              const SizedBox(height: 12),
              Text(error!, style: const TextStyle(color: AppColors.error)),
            ],
            const SizedBox(height: 16),
            if (loading && items.isEmpty)
              const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()))
            else if (items.isEmpty)
              const EmptyView(title: 'No homework yet', detail: 'Teachers can assign work to a class or section.')
            else
              for (final item in items)
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    title: Text(item['title']?.toString() ?? 'Homework'),
                    subtitle: Text(
                      '${item['className'] ?? ''} · ${item['sectionName'] ?? ''} · ${item['myStatus'] ?? item['status'] ?? ''}'
                      '${item['dueAt'] != null ? ' · due ${formatWhen(item['dueAt'])}' : ''}',
                    ),
                    trailing: role == 'STUDENT'
                        ? TextButton(
                            onPressed: item['myStatus'] == 'SUBMITTED' || item['myStatus'] == 'GRADED' ? null : () => _submit(item),
                            child: Text(item['myStatus'] == 'GRADED' ? 'Marks ${item['myMarks'] ?? ''}' : 'Submit'),
                          )
                        : TextButton(onPressed: () => _review(item), child: Text('${item['submittedCount'] ?? 0} submitted')),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

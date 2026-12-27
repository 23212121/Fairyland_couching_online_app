import 'package:flutter/material.dart';

class TeacherMultiSelect extends StatelessWidget {
  const TeacherMultiSelect({
    super.key,
    required this.teachers,
    required this.selectedIds,
    required this.onChanged,
    this.label = 'Teachers',
    this.helperText = 'Select one or more teachers for this course',
  });

  final List<Map<String, dynamic>> teachers;
  final Set<String> selectedIds;
  final ValueChanged<Set<String>> onChanged;
  final String label;
  final String helperText;

  String _name(Map<String, dynamic> teacher) {
    return (teacher['fullName'] ?? teacher['name'] ?? teacher['email'] ?? 'Teacher').toString();
  }

  String get _summary {
    if (selectedIds.isEmpty) return 'Select teachers';
    final names = [
      for (final teacher in teachers)
        if (selectedIds.contains(teacher['id']?.toString())) _name(teacher),
    ];
    if (names.isEmpty) return '${selectedIds.length} selected';
    return names.join(', ');
  }

  Future<void> _open(BuildContext context) async {
    final draft = {...selectedIds};
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(label),
          content: SizedBox(
            width: 420,
            child: teachers.isEmpty
                ? const Text('No teachers available yet.')
                : ListView(
                    shrinkWrap: true,
                    children: [
                      for (final teacher in teachers)
                        CheckboxListTile(
                          value: draft.contains(teacher['id']?.toString()),
                          title: Text(_name(teacher)),
                          controlAffinity: ListTileControlAffinity.leading,
                          onChanged: (checked) {
                            final id = teacher['id']?.toString();
                            if (id == null || id.isEmpty) return;
                            setLocal(() {
                              if (checked == true) {
                                draft.add(id);
                              } else {
                                draft.remove(id);
                              }
                            });
                          },
                        ),
                    ],
                  ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Done')),
          ],
        ),
      ),
    );
    if (saved == true) onChanged(draft);
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _open(context),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          helperText: helperText,
          border: const OutlineInputBorder(),
          suffixIcon: const Icon(Icons.arrow_drop_down),
        ),
        child: Text(_summary, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}

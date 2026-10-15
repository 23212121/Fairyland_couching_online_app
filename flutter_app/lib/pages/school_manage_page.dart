import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart';
import '../format.dart';
import '../widgets.dart';

class SchoolManagePage extends ConsumerStatefulWidget {
  const SchoolManagePage({super.key, required this.kind});

  final String kind;

  @override
  ConsumerState<SchoolManagePage> createState() => _SchoolManagePageState();
}

class _SchoolManagePageState extends ConsumerState<SchoolManagePage> {
  List<Map<String, dynamic>> people = [];
  Map<String, dynamic>? person;
  String section = '';
  List<Map<String, dynamic>> rows = [];
  Map<String, dynamic>? classRow;
  bool loadingPeople = true;
  bool loadingSection = false;
  String? error;

  bool get teacher => widget.kind != 'student';

  @override
  void initState() {
    super.initState();
    loadPeople();
  }

  @override
  void didUpdateWidget(SchoolManagePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.kind != widget.kind) {
      person = null;
      section = '';
      rows = [];
      classRow = null;
      loadPeople();
    }
  }

  Future<void> loadPeople() async {
    setState(() {
      loadingPeople = true;
      error = null;
    });
    try {
      final loaded = await ref.read(apiProvider).users(role: teacher ? 'TEACHER' : 'STUDENT');
      if (!mounted) return;
      setState(() {
        people = loaded;
        loadingPeople = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        loadingPeople = false;
        error = errorText(err);
      });
    }
  }

  Future<void> openSection(String next) async {
    setState(() {
      section = next;
      loadingSection = next != 'hrm';
      error = null;
    });
    if (next == 'hrm' || person == null) return;
    final id = person!['id'].toString();
    final api = ref.read(apiProvider);
    try {
      List<Map<String, dynamic>> loaded = [];
      Map<String, dynamic>? loadedClass;
      switch (next) {
        case 'subject':
          loaded = await api.teacherSubjects(id);
        case 'time':
          loaded = await api.classPeriods(id);
        case 'attendance':
          loaded = await api.personAttendance(id);
        case 'performance':
          loaded = await api.personPerformance(id);
        case 'inbox':
          loaded = await api.notifications(userId: id);
        case 'salary':
          loaded = await api.personSalary(id);
        case 'class':
          loadedClass = await api.studentClass(id);
        case 'fees':
          loaded = await api.studentFees(id);
      }
      if (!mounted) return;
      setState(() {
        rows = loaded;
        classRow = loadedClass;
        loadingSection = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        loadingSection = false;
        error = errorText(err);
      });
    }
  }

  Future<void> add() async {
    final saved = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _EntryDialog(section: section, className: classRow?['className']?.toString()),
    );
    if (saved == null || person == null) return;
    final id = person!['id'].toString();
    final api = ref.read(apiProvider);
    try {
      switch (section) {
        case 'subject':
          await api.addTeacherSubject(id, saved['subjectName'] as String, saved['className'] as String);
        case 'time':
          await api.addClassPeriod(id, saved['subjectName'] as String, saved['className'] as String, saved['startTime'] as String, saved['endTime'] as String);
        case 'attendance':
          await api.markAttendance(id, saved['day'] as String, saved['present'] == true);
        case 'performance':
          await api.addPerformance(id, saved['note'] as String, saved['rating'] as int);
        case 'salary':
          await api.saveSalary(id, saved['month'] as String, saved['amount'] as num, saved['paid'] == true);
        case 'class':
          await api.saveStudentClass(id, saved['className'] as String);
        case 'fees':
          await api.saveStudentFee(id, saved['month'] as String, saved['amount'] as num, saved['paid'] == true);
      }
      await openSection(section);
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> remove(String id) async {
    final api = ref.read(apiProvider);
    try {
      if (section == 'subject') {
        await api.deleteTeacherSubject(id);
      } else {
        await api.deleteClassPeriod(id);
      }
      await openSection(section);
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = teacher ? 'Teacher' : 'Student';
    final hrm = teacher && (section == 'hrm' || section == 'attendance' || section == 'performance' || section == 'inbox' || section == 'salary');
    return Scaffold(
      appBar: AppBar(title: Text('School manage · $title')),
      floatingActionButton: _canAdd
          ? FloatingActionButton.extended(onPressed: add, icon: const Icon(Icons.add), label: Text(section == 'class' ? 'Set class' : 'Add'))
          : null,
      body: loadingPeople
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                DropdownButtonFormField<String>(
                  key: ValueKey(person?['id']?.toString() ?? 'none'),
                  initialValue: person?['id']?.toString(),
                  decoration: InputDecoration(labelText: title),
                  items: [
                    for (final item in people)
                      DropdownMenuItem(value: item['id'].toString(), child: Text(item['fullName']?.toString() ?? 'Unnamed')),
                  ],
                  onChanged: (id) {
                    Map<String, dynamic>? chosen;
                    for (final item in people) {
                      if (item['id']?.toString() == id) chosen = item;
                    }
                    setState(() {
                      person = chosen;
                      section = '';
                      rows = [];
                      classRow = null;
                      error = null;
                    });
                  },
                ),
                if (people.isEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text('Add a $title from People, then choose them here.')),
                if (person != null) ...[
                  const SizedBox(height: 16),
                  Card(
                    child: ListTile(
                      title: Text(person!['fullName']?.toString() ?? title),
                      subtitle: Text('${person!['email'] ?? ''}\n${person!['phone'] ?? 'No phone'}'),
                      isThreeLine: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (hrm)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(onPressed: () => setState(() => section = ''), child: const Text('Teacher options')),
                    ),
                  _OptionRow(
                    labels: hrm ? const ['Attendance', 'Performance', 'Inbox', 'Salary'] : (teacher ? const ['HRM', 'Subject', 'Classes time'] : const ['Class', 'Attendance', 'Fees']),
                    selected: _selectedLabel(hrm),
                    onPick: (label) => openSection(_sectionFor(label)),
                  ),
                  const SizedBox(height: 16),
                  if (error != null) EmptyView(title: error!),
                  if (loadingSection) const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
                  if (!loadingSection && error == null) ..._content(),
                ],
              ],
            ),
    );
  }

  bool get _canAdd => person != null && const {'subject', 'time', 'attendance', 'performance', 'salary', 'class', 'fees'}.contains(section);

  String _selectedLabel(bool hrm) {
    if (hrm && section == 'hrm') return '';
    return switch (section) {
      'subject' => 'Subject',
      'time' => 'Classes time',
      'attendance' => 'Attendance',
      'performance' => 'Performance',
      'inbox' => 'Inbox',
      'salary' => 'Salary',
      'class' => 'Class',
      'fees' => 'Fees',
      _ => '',
    };
  }

  String _sectionFor(String label) {
    return switch (label) {
      'HRM' => 'hrm',
      'Subject' => 'subject',
      'Classes time' => 'time',
      'Attendance' => 'attendance',
      'Performance' => 'performance',
      'Inbox' => 'inbox',
      'Salary' => 'salary',
      'Class' => 'class',
      'Fees' => 'fees',
      _ => '',
    };
  }

  List<Widget> _content() {
    if (section.isEmpty || section == 'hrm') return const [];
    if (section == 'class') {
      final name = classRow?['className']?.toString();
      if (name == null || name.isEmpty) return [const EmptyView(title: 'No class saved yet')];
      return [ListTile(leading: const Icon(Icons.class_outlined), title: Text(name), subtitle: const Text('Standard'))];
    }
    if (rows.isEmpty) return [EmptyView(title: _emptyTitle())];
    return [
      for (final row in rows)
        Card(
          child: ListTile(
            title: Text(_title(row)),
            subtitle: Text(_subtitle(row)),
            trailing: section == 'subject' || section == 'time' ? IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => remove(row['id'].toString())) : null,
          ),
        ),
    ];
  }

  String _emptyTitle() {
    return switch (section) {
      'subject' => 'No subjects yet',
      'time' => 'No class times yet',
      'attendance' => 'No attendance yet',
      'performance' => 'No performance notes yet',
      'inbox' => 'No messages yet',
      'salary' => 'No salary records yet',
      'fees' => 'No fee records yet',
      _ => 'Nothing here yet',
    };
  }

  String _title(Map<String, dynamic> row) {
    return switch (section) {
      'subject' => '${row['subjectName']} · ${row['className']}',
      'time' => '${row['subjectName']}, ${_clock(row['startTime'])} to ${_clock(row['endTime'])}, ${row['className']}',
      'attendance' => '${row['day']} · ${row['present'] == true ? 'Present' : 'Absent'}',
      'performance' => 'Rating ${row['rating']}',
      'inbox' => row['title']?.toString() ?? 'Message',
      'salary' || 'fees' => '${row['month']} · ${money(row['amount'])}',
      _ => '',
    };
  }

  String _subtitle(Map<String, dynamic> row) {
    return switch (section) {
      'performance' => '${row['note'] ?? ''}\n${formatWhen(row['createdAt'])}',
      'inbox' => '${row['body'] ?? ''}\n${formatWhen(row['createdAt'])}',
      'salary' || 'fees' => row['paid'] == true ? 'Paid' : 'Unpaid',
      'attendance' => row['day']?.toString() == _today() ? 'Today' : 'Recent day',
      _ => '',
    };
  }

  String _clock(dynamic value) {
    final text = value?.toString() ?? '';
    return text.length >= 5 ? text.substring(0, 5) : text;
  }

  String _today() {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({required this.labels, required this.selected, required this.onPick});

  final List<String> labels;
  final String selected;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - 16) / 3;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final label in labels)
              SizedBox(
                width: width,
                child: selected == label
                    ? FilledButton(onPressed: () => onPick(label), child: Text(label, textAlign: TextAlign.center))
                    : OutlinedButton(onPressed: () => onPick(label), child: Text(label, textAlign: TextAlign.center)),
              ),
          ],
        );
      },
    );
  }
}

class _EntryDialog extends StatefulWidget {
  const _EntryDialog({required this.section, this.className});

  final String section;
  final String? className;

  @override
  State<_EntryDialog> createState() => _EntryDialogState();
}

class _EntryDialogState extends State<_EntryDialog> {
  late final TextEditingController first;
  late final TextEditingController second;
  late final TextEditingController third;
  late final TextEditingController fourth;
  bool flag = true;
  int rating = 4;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final day = '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final month = '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}';
    first = TextEditingController(text: widget.section == 'attendance' ? day : (widget.section == 'salary' || widget.section == 'fees' ? month : (widget.section == 'class' ? widget.className ?? '' : '')));
    second = TextEditingController();
    third = TextEditingController(text: widget.section == 'time' ? '08:00' : '');
    fourth = TextEditingController(text: widget.section == 'time' ? '09:00' : '');
  }

  @override
  void dispose() {
    first.dispose();
    second.dispose();
    third.dispose();
    fourth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_heading()),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(controller: first, decoration: InputDecoration(labelText: _firstLabel())),
          if (widget.section == 'subject' || widget.section == 'time') TextField(controller: second, decoration: const InputDecoration(labelText: 'Class')),
          if (widget.section == 'time') TextField(controller: third, decoration: const InputDecoration(labelText: 'Start time')),
          if (widget.section == 'time') TextField(controller: fourth, decoration: const InputDecoration(labelText: 'End time')),
          if (widget.section == 'performance')
            DropdownButtonFormField<int>(
              key: ValueKey(rating),
              initialValue: rating,
              decoration: const InputDecoration(labelText: 'Rating'),
              items: [for (var value = 1; value <= 5; value++) DropdownMenuItem(value: value, child: Text('$value'))],
              onChanged: (value) => setState(() => rating = value ?? rating),
            ),
          if (widget.section == 'attendance' || widget.section == 'salary' || widget.section == 'fees')
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(widget.section == 'attendance' ? 'Present' : 'Paid'),
              value: flag,
              onChanged: (value) => setState(() => flag = value),
            ),
          if (widget.section == 'salary' || widget.section == 'fees') TextField(controller: second, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amount')),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }

  String _heading() {
    return switch (widget.section) {
      'subject' => 'Add subject',
      'time' => 'Add class time',
      'attendance' => 'Mark attendance',
      'performance' => 'Add performance',
      'salary' => 'Save salary',
      'class' => 'Set class',
      'fees' => 'Save fees',
      _ => 'Save',
    };
  }

  String _firstLabel() {
    return switch (widget.section) {
      'subject' || 'time' => 'Subject',
      'attendance' => 'Date',
      'performance' => 'Note',
      'salary' || 'fees' => 'Month',
      'class' => 'Class',
      _ => 'Name',
    };
  }

  void _save() {
    final subject = first.text.trim();
    final extra = second.text.trim();
    if (subject.isEmpty || ((widget.section == 'subject' || widget.section == 'time') && extra.isEmpty)) return;
    if (widget.section == 'time' && (third.text.trim().isEmpty || fourth.text.trim().isEmpty)) return;
    if ((widget.section == 'salary' || widget.section == 'fees') && ((num.tryParse(extra) ?? -1) < 0)) return;
    Navigator.pop(context, switch (widget.section) {
      'subject' => {'subjectName': subject, 'className': extra},
      'time' => {'subjectName': subject, 'className': extra, 'startTime': third.text.trim(), 'endTime': fourth.text.trim()},
      'attendance' => {'day': subject, 'present': flag},
      'performance' => {'note': subject, 'rating': rating},
      'salary' || 'fees' => {'month': subject, 'amount': num.tryParse(extra) ?? -1, 'paid': flag},
      'class' => {'className': subject},
      _ => null,
    });
  }
}

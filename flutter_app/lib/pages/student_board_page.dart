import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../widgets.dart';

class StudentBoardPage extends ConsumerStatefulWidget {
  const StudentBoardPage({super.key});

  @override
  ConsumerState<StudentBoardPage> createState() => _StudentBoardPageState();
}

class _StudentBoardPageState extends ConsumerState<StudentBoardPage> {
  List<Map<String, dynamic>> rows = [];
  Map<String, dynamic> options = {};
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
      final api = ref.read(apiProvider);
      final loaded = await api.registrations();
      Map<String, dynamic> loadedOptions = {};
      if (isAdmin(ref.read(sessionProvider).role)) {
        loadedOptions = await api.registrationOptions();
      }
      if (!mounted) return;
      setState(() {
        rows = loaded;
        options = loadedOptions;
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

  Future<void> edit(Map<String, dynamic> row) async {
    final saved = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _EditStudentDialog(row: row, options: options),
    );
    if (saved == null) return;
    try {
      await ref.read(apiProvider).updateRegistration(row['id'].toString(), saved);
      if (mounted) showMessage(context, 'Student updated');
      await load();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> remove(Map<String, dynamic> row) async {
    final name = row['fullName']?.toString() ?? 'this student';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete student'),
        content: Text('Delete $name from the board? Their sign-in will be turned off.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(apiProvider).deleteRegistration(row['id'].toString());
      if (mounted) showMessage(context, 'Student deleted');
      await load();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  void chat(Map<String, dynamic> row) {
    final userId = row['userId']?.toString();
    if (userId == null || userId.isEmpty) {
      showMessage(context, 'This student has no login to chat with');
      return;
    }
    context.push('/menu/helpdesk/chat', extra: {'userId': userId, 'name': row['fullName']?.toString() ?? 'Student', 'direct': true});
  }

  @override
  Widget build(BuildContext context) {
    final admin = isAdmin(ref.watch(sessionProvider).role);
    return Scaffold(
      appBar: AppBar(title: const Text('Student board')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: error!)
              : rows.isEmpty
                  ? const EmptyView(title: 'No students yet', detail: 'Admit a student, then their row appears here.')
                  : SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SingleChildScrollView(
                        child: DataTable(
                          columns: const [
                            DataColumn(label: Text('Student ID')),
                            DataColumn(label: Text('Name')),
                            DataColumn(label: Text('Class')),
                            DataColumn(label: Text('Board')),
                            DataColumn(label: Text('Mobile')),
                            DataColumn(label: Text('Parent')),
                            DataColumn(label: Text('Session')),
                            DataColumn(label: Text('Action')),
                          ],
                          rows: [
                            for (final row in rows)
                              DataRow(cells: [
                                DataCell(Text(row['studentCode']?.toString() ?? '')),
                                DataCell(Text(row['fullName']?.toString() ?? '')),
                                DataCell(Text(row['className']?.toString() ?? '')),
                                DataCell(Text(row['board']?.toString() ?? '')),
                                DataCell(Text(row['phone']?.toString() ?? '')),
                                DataCell(Text(row['parentName']?.toString() ?? '')),
                                DataCell(Text(row['academicSession']?.toString() ?? '')),
                                DataCell(
                                  PopupMenuButton<String>(
                                    tooltip: 'Action',
                                    onSelected: (value) {
                                      if (value == 'edit') edit(row);
                                      if (value == 'delete') remove(row);
                                      if (value == 'chat') chat(row);
                                    },
                                    itemBuilder: (context) => [
                                      if (admin) const PopupMenuItem(value: 'edit', child: Text('Edit')),
                                      if (admin) const PopupMenuItem(value: 'delete', child: Text('Delete')),
                                      const PopupMenuItem(value: 'chat', child: Text('Chat')),
                                    ],
                                    child: const Padding(
                                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                      child: Text('Action'),
                                    ),
                                  ),
                                ),
                              ]),
                          ],
                        ),
                      ),
                    ),
    );
  }
}

class _EditStudentDialog extends StatefulWidget {
  const _EditStudentDialog({required this.row, required this.options});

  final Map<String, dynamic> row;
  final Map<String, dynamic> options;

  @override
  State<_EditStudentDialog> createState() => _EditStudentDialogState();
}

class _EditStudentDialogState extends State<_EditStudentDialog> {
  late final TextEditingController name;
  late final TextEditingController phone;
  late final TextEditingController parent;
  late final TextEditingController parentPhone;
  late String className;
  String? board;
  late String session;
  late String enrollment;
  late String account;

  @override
  void initState() {
    super.initState();
    final row = widget.row;
    name = TextEditingController(text: row['fullName']?.toString() ?? '');
    phone = TextEditingController(text: row['phone']?.toString() ?? '');
    parent = TextEditingController(text: row['parentName']?.toString() ?? '');
    parentPhone = TextEditingController(text: row['parentPhone']?.toString() ?? '');
    className = row['className']?.toString() ?? 'Class 12';
    board = row['board']?.toString();
    session = row['academicSession']?.toString() ?? '2026-27';
    enrollment = row['enrollmentStatus']?.toString() ?? 'ACTIVE';
    account = row['accountStatus']?.toString() ?? 'ACTIVE';
  }

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    parent.dispose();
    parentPhone.dispose();
    super.dispose();
  }

  List<String> _strings(String key) {
    final value = widget.options[key];
    if (value is! List) return const [];
    return [for (final item in value) item.toString()];
  }

  @override
  Widget build(BuildContext context) {
    final classes = _strings('classes');
    final boards = _strings('boards');
    final sessions = _strings('sessions');
    final enrollments = _strings('enrollmentStatuses');
    final accounts = _strings('accountStatuses');
    return AlertDialog(
      title: const Text('Edit student'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
              const SizedBox(height: 8),
              TextField(controller: phone, decoration: const InputDecoration(labelText: 'Mobile')),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                key: ValueKey('class-$className'),
                initialValue: classes.contains(className) ? className : null,
                decoration: const InputDecoration(labelText: 'Class'),
                items: [for (final item in classes) DropdownMenuItem(value: item, child: Text(item))],
                onChanged: (value) => setState(() => className = value ?? className),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String?>(
                key: ValueKey('board-$board'),
                initialValue: boards.contains(board) ? board : null,
                decoration: const InputDecoration(labelText: 'Board'),
                items: [for (final item in boards) DropdownMenuItem(value: item, child: Text(item))],
                onChanged: (value) => setState(() => board = value),
              ),
              const SizedBox(height: 8),
              TextField(controller: parent, decoration: const InputDecoration(labelText: 'Parent name')),
              const SizedBox(height: 8),
              TextField(controller: parentPhone, decoration: const InputDecoration(labelText: 'Parent mobile')),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                key: ValueKey('session-$session'),
                initialValue: sessions.contains(session) ? session : null,
                decoration: const InputDecoration(labelText: 'Session'),
                items: [for (final item in sessions) DropdownMenuItem(value: item, child: Text(item))],
                onChanged: (value) => setState(() => session = value ?? session),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                key: ValueKey('enrollment-$enrollment'),
                initialValue: enrollments.contains(enrollment) ? enrollment : null,
                decoration: const InputDecoration(labelText: 'Enrollment'),
                items: [for (final item in enrollments) DropdownMenuItem(value: item, child: Text(item))],
                onChanged: (value) => setState(() => enrollment = value ?? enrollment),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                key: ValueKey('account-$account'),
                initialValue: accounts.contains(account) ? account : null,
                decoration: const InputDecoration(labelText: 'Account'),
                items: [for (final item in accounts) DropdownMenuItem(value: item, child: Text(item))],
                onChanged: (value) => setState(() => account = value ?? account),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: () => Navigator.pop(context, {
            'fullName': name.text.trim(),
            'phone': phone.text.trim(),
            'className': className,
            'board': board,
            'parentName': parent.text.trim(),
            'parentPhone': parentPhone.text.trim(),
            'academicSession': session,
            'enrollmentStatus': enrollment,
            'accountStatus': account,
          }),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

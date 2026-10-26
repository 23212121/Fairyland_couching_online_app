import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../widgets.dart';

class StudentBoardPage extends ConsumerStatefulWidget {
  const StudentBoardPage({super.key, this.embeddedInSchoolManage = false});

  final bool embeddedInSchoolManage;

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
      final role = ref.read(sessionProvider).role;
      if (isAdmin(role) || role == 'TEACHER') {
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

  Future<void> addStudent() async {
    await context.push('/school/admission?from=board');
    if (mounted) await load();
  }

  Future<void> openMap(Map<String, dynamic> row) async {
    final link = row['mapLocationLink']?.toString().trim() ?? '';
    if (link.isEmpty) {
      showMessage(context, 'No map link saved for this student');
      return;
    }
    final uri = Uri.tryParse(link);
    if (uri == null || !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) showMessage(context, 'Could not open the map link');
    }
  }

  Future<void> copyMapLink(Map<String, dynamic> row) async {
    final link = row['mapLocationLink']?.toString().trim() ?? '';
    if (link.isEmpty) {
      showMessage(context, 'No map link saved for this student');
      return;
    }
    await Clipboard.setData(ClipboardData(text: link));
    if (mounted) showMessage(context, 'Map link copied for technician / lab');
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(sessionProvider).role;
    final admin = isAdmin(role);
    final canManage = admin || role == 'TEACHER';
    final body = loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: error!)
              : rows.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const EmptyView(title: 'No students yet', detail: 'Register a student to see them listed here with a system ID.'),
                            if (canManage) ...[
                              const SizedBox(height: 16),
                              FilledButton.icon(onPressed: addStudent, icon: const Icon(Icons.add), label: const Text('Add student')),
                            ],
                          ],
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SingleChildScrollView(
                        child: DataTable(
                          columns: const [
                            DataColumn(label: Text('System student ID')),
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
                                      if (value == 'map') openMap(row);
                                      if (value == 'copyMap') copyMapLink(row);
                                    },
                                    itemBuilder: (context) => [
                                      if (admin) const PopupMenuItem(value: 'edit', child: Text('Edit')),
                                      if (admin) const PopupMenuItem(value: 'delete', child: Text('Delete')),
                                      if ((row['mapLocationLink']?.toString().trim().isNotEmpty ?? false)) ...[
                                        const PopupMenuItem(value: 'map', child: Text('Open map link')),
                                        const PopupMenuItem(value: 'copyMap', child: Text('Copy map link for lab')),
                                      ],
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
                    );

    if (widget.embeddedInSchoolManage) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: canManage
            ? FloatingActionButton(tooltip: 'Add student', onPressed: addStudent, child: const Icon(Icons.add))
            : null,
        body: body,
      );
    }

    return Scaffold(
      appBar: fairylandAppBar(
        context,
        title: 'Students',
        actions: [
          if (canManage) ...[
            IconButton(tooltip: 'Add student', icon: const Icon(Icons.add), onPressed: addStudent),
            PopupMenuButton<String>(
              tooltip: 'More options',
              icon: const Icon(Icons.more_vert),
              onSelected: (value) {
                if (value == 'add') addStudent();
              },
              itemBuilder: (context) => const [PopupMenuItem(value: 'add', child: Text('Add student'))],
            ),
          ],
        ],
      ),
      floatingActionButton: canManage
          ? FloatingActionButton(tooltip: 'Add student', onPressed: addStudent, child: const Icon(Icons.add))
          : null,
      body: body,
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
    final code = widget.row['studentCode']?.toString() ?? '';
    return AlertDialog(
      title: const Text('Edit student'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (code.isNotEmpty)
                InputDecorator(
                  decoration: appInputDecoration(label: 'System student ID').applyDefaults(Theme.of(context).inputDecorationTheme),
                  child: SelectableText(code),
                ),
              if (code.isNotEmpty) const SizedBox(height: 8),
              AppTextField(label: 'Name', controller: name, prefixIconData: Icons.person_outline),
              const AppFormFieldGap(height: 12),
              AppTextField(label: 'Mobile', controller: phone, keyboardType: TextInputType.phone, prefixIconData: Icons.phone_outlined),
              const AppFormFieldGap(height: 12),
              AppDropdownField<String>(
                label: 'Class',
                value: classes.contains(className) ? className : null,
                prefixIconData: Icons.class_outlined,
                items: [for (final item in classes) DropdownMenuItem(value: item, child: Text(item))],
                onChanged: (value) => setState(() => className = value ?? className),
              ),
              const AppFormFieldGap(height: 12),
              AppDropdownField<String?>(
                label: 'Board',
                value: boards.contains(board) ? board : null,
                prefixIconData: Icons.dashboard_outlined,
                items: [for (final item in boards) DropdownMenuItem(value: item, child: Text(item))],
                onChanged: (value) => setState(() => board = value),
              ),
              const AppFormFieldGap(height: 12),
              AppTextField(label: 'Parent name', controller: parent, prefixIconData: Icons.family_restroom_outlined),
              const AppFormFieldGap(height: 12),
              AppTextField(label: 'Parent mobile', controller: parentPhone, keyboardType: TextInputType.phone, prefixIconData: Icons.phone_in_talk_outlined),
              const AppFormFieldGap(height: 12),
              AppDropdownField<String>(
                label: 'Session',
                value: sessions.contains(session) ? session : null,
                prefixIconData: Icons.date_range_outlined,
                items: [for (final item in sessions) DropdownMenuItem(value: item, child: Text(item))],
                onChanged: (value) => setState(() => session = value ?? session),
              ),
              const AppFormFieldGap(height: 12),
              AppDropdownField<String>(
                label: 'Enrollment',
                value: enrollments.contains(enrollment) ? enrollment : null,
                prefixIconData: Icons.how_to_reg_outlined,
                items: [for (final item in enrollments) DropdownMenuItem(value: item, child: Text(item))],
                onChanged: (value) => setState(() => enrollment = value ?? enrollment),
              ),
              const AppFormFieldGap(height: 12),
              AppDropdownField<String>(
                label: 'Account',
                value: accounts.contains(account) ? account : null,
                prefixIconData: Icons.verified_user_outlined,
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

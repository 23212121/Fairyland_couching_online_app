import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../widgets.dart';

/// Admin page to activate or deactivate student and teacher accounts.
class UserAccessPage extends ConsumerStatefulWidget {
  const UserAccessPage({super.key});

  @override
  ConsumerState<UserAccessPage> createState() => _UserAccessPageState();
}

class _UserAccessPageState extends ConsumerState<UserAccessPage> {
  List<Map<String, dynamic>> students = [];
  List<Map<String, dynamic>> teachers = [];
  bool loading = true;
  String? error;
  String? savingId;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = students.isEmpty && teachers.isEmpty;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      final results = await Future.wait([
        api.users(role: 'STUDENT'),
        api.users(role: 'TEACHER'),
      ]);
      if (!mounted) return;
      setState(() {
        students = _sorted(results[0]);
        teachers = _sorted(results[1]);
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

  List<Map<String, dynamic>> _sorted(List<Map<String, dynamic>> rows) {
    final copy = [...rows];
    copy.sort((a, b) => (a['fullName']?.toString() ?? '').toLowerCase().compareTo((b['fullName']?.toString() ?? '').toLowerCase()));
    return copy;
  }

  String _value(Map<String, dynamic> row, String field) {
    switch (field) {
      case 'name':
        return row['fullName']?.toString() ?? '';
      case 'id':
        return row['publicId']?.toString() ?? '';
      case 'email':
        return row['email']?.toString() ?? '';
      case 'phone':
        return row['phone']?.toString() ?? '';
      case 'status':
        return row['active'] == true ? 'Active' : 'Deactivated';
      default:
        return '';
    }
  }

  Future<void> _toggle(Map<String, dynamic> person, bool active) async {
    final id = person['id']?.toString();
    if (id == null || id.isEmpty) return;
    final name = person['fullName']?.toString() ?? 'this account';
    if (!active) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Deactivate account'),
          content: Text('$name will not be able to sign in until the account is activated again.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Deactivate')),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    setState(() => savingId = id);
    try {
      await ref.read(apiProvider).setUserActive(id, active);
      if (!mounted) return;
      setState(() {
        person['active'] = active;
        savingId = null;
      });
      showMessage(context, active ? '$name is active' : '$name is deactivated');
    } catch (err) {
      if (!mounted) return;
      setState(() => savingId = null);
      showMessage(context, errorText(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(sessionProvider).role;
    if (!isAdmin(role)) {
      return Scaffold(
        appBar: fairylandAppBar(context, title: 'Account access'),
        body: const EmptyView(title: 'Only an administrator can activate or deactivate accounts'),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: fairylandAppBar(
        context,
        title: 'Account access',
        actions: [
          IconButton(tooltip: 'Refresh', onPressed: load, icon: const Icon(Icons.refresh_outlined)),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: 'Could not load accounts', detail: error)
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  children: [
                    Text(
                      'Turn a student or teacher account on or off. A deactivated account cannot sign in.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: const Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 16),
                    _accountTable('Students', students),
                    const SizedBox(height: 20),
                    _accountTable('Teachers', teachers),
                  ],
                ),
    );
  }

  Widget _accountTable(String title, List<Map<String, dynamic>> rows) {
    final activeCount = rows.where((row) => row['active'] == true).length;
    final currentUserId = ref.read(sessionProvider).userId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('$title · $activeCount active · ${rows.length} total', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        const SizedBox(height: 8),
        CoachRecordTable(
          rows: rows,
          valueFor: _value,
          empty: 'No matching accounts',
          minWidth: 980,
          columns: const [
            CoachTableColumn(label: 'Name', field: 'name', flex: 3),
            CoachTableColumn(label: 'ID', field: 'id', flex: 2),
            CoachTableColumn(label: 'Email', field: 'email', flex: 3),
            CoachTableColumn(label: 'Phone', field: 'phone', flex: 2),
            CoachTableColumn(label: 'Status', field: 'status', flex: 2),
          ],
          actions: (person) {
            final id = person['id']?.toString();
            final locked = currentUserId != null && currentUserId == id;
            if (savingId == id) {
              return const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2));
            }
            return Align(
              alignment: Alignment.centerLeft,
              child: Switch(
                value: person['active'] == true,
                onChanged: locked ? null : (value) => _toggle(person, value),
              ),
            );
          },
        ),
      ],
    );
  }
}

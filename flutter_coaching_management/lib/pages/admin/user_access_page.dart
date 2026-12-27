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
  final searchCtrl = TextEditingController();
  List<Map<String, dynamic>> students = [];
  List<Map<String, dynamic>> teachers = [];
  bool loading = true;
  String? error;
  String? savingId;

  @override
  void initState() {
    super.initState();
    searchCtrl.addListener(() => setState(() {}));
    load();
  }

  @override
  void dispose() {
    searchCtrl.dispose();
    super.dispose();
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

  List<Map<String, dynamic>> _filtered(List<Map<String, dynamic>> rows) {
    final q = searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return rows;
    return [
      for (final row in rows)
        if (_matches(row, q)) row,
    ];
  }

  bool _matches(Map<String, dynamic> row, String q) {
    final hay = [
      row['fullName'],
      row['email'],
      row['phone'],
      row['publicId'],
      row['studentType'],
    ].map((v) => v?.toString().toLowerCase() ?? '').join(' ');
    return hay.contains(q);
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

    final studentRows = _filtered(students);
    final teacherRows = _filtered(teachers);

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
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 980;
                    final lists = [
                      _AccountList(
                        title: 'Students',
                        icon: Icons.school_outlined,
                        rows: studentRows,
                        total: students.length,
                        savingId: savingId,
                        currentUserId: ref.read(sessionProvider).userId,
                        onToggle: _toggle,
                      ),
                      _AccountList(
                        title: 'Teachers',
                        icon: Icons.groups_outlined,
                        rows: teacherRows,
                        total: teachers.length,
                        savingId: savingId,
                        currentUserId: ref.read(sessionProvider).userId,
                        onToggle: _toggle,
                      ),
                    ];
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                      children: [
                        Text(
                          'Turn a student or teacher account on or off. A deactivated account cannot sign in.',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: const Color(0xFF64748B)),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: searchCtrl,
                          decoration: const InputDecoration(
                            hintText: 'Search by name, email, phone, or ID',
                            prefixIcon: Icon(Icons.search),
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (wide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: lists[0]),
                              const SizedBox(width: 16),
                              Expanded(child: lists[1]),
                            ],
                          )
                        else ...[
                          lists[0],
                          const SizedBox(height: 16),
                          lists[1],
                        ],
                      ],
                    );
                  },
                ),
    );
  }
}

class _AccountList extends StatelessWidget {
  const _AccountList({
    required this.title,
    required this.icon,
    required this.rows,
    required this.total,
    required this.savingId,
    required this.currentUserId,
    required this.onToggle,
  });

  final String title;
  final IconData icon;
  final List<Map<String, dynamic>> rows;
  final int total;
  final String? savingId;
  final String? currentUserId;
  final Future<void> Function(Map<String, dynamic> person, bool active) onToggle;

  @override
  Widget build(BuildContext context) {
    final activeCount = rows.where((row) => row['active'] == true).length;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                children: [
                  Icon(icon, color: const Color(0xFF0E6B56)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                  ),
                  Text(
                    '$activeCount active · ${rows.length} shown · $total total',
                    style: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            if (rows.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text('No matching accounts', style: TextStyle(color: Color(0xFF64748B))),
              )
            else
              for (final person in rows) _AccountTile(
                person: person,
                saving: savingId == person['id']?.toString(),
                locked: currentUserId != null && currentUserId == person['id']?.toString(),
                onToggle: onToggle,
              ),
          ],
        ),
      ),
    );
  }
}

class _AccountTile extends StatelessWidget {
  const _AccountTile({
    required this.person,
    required this.saving,
    required this.locked,
    required this.onToggle,
  });

  final Map<String, dynamic> person;
  final bool saving;
  final bool locked;
  final Future<void> Function(Map<String, dynamic> person, bool active) onToggle;

  @override
  Widget build(BuildContext context) {
    final active = person['active'] == true;
    final name = person['fullName']?.toString() ?? 'Account';
    final email = person['email']?.toString() ?? '';
    final publicId = person['publicId']?.toString() ?? '';
    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
      title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(
        [
          if (publicId.isNotEmpty) publicId,
          if (email.isNotEmpty) email,
          active ? 'Active' : 'Deactivated',
        ].join(' · '),
      ),
      trailing: saving
          ? const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2))
          : Switch(
              value: active,
              onChanged: locked ? null : (value) => onToggle(person, value),
            ),
    );
  }
}

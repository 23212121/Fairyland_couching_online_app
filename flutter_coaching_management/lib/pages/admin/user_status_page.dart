import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../widgets.dart';

/// Admin list of teacher and student accounts with active / inactive status.
class UserStatusPage extends ConsumerStatefulWidget {
  const UserStatusPage({super.key});

  @override
  ConsumerState<UserStatusPage> createState() => _UserStatusPageState();
}

class _UserStatusPageState extends ConsumerState<UserStatusPage> {
  final nameCtrl = TextEditingController();
  List<Map<String, dynamic>> users = [];
  bool loading = true;
  String? error;
  String statusFilter = 'ALL';
  String typeFilter = 'ALL';

  @override
  void initState() {
    super.initState();
    nameCtrl.addListener(() => setState(() {}));
    load();
  }

  @override
  void dispose() {
    nameCtrl.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = users.isEmpty;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      final results = await Future.wait([
        api.users(role: 'STUDENT'),
        api.users(role: 'TEACHER'),
      ]);
      if (!mounted) return;
      final rows = [...results[0], ...results[1]];
      rows.sort((a, b) => (a['fullName']?.toString() ?? '').toLowerCase().compareTo((b['fullName']?.toString() ?? '').toLowerCase()));
      setState(() {
        users = rows;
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

  List<Map<String, dynamic>> get _filtered {
    final name = nameCtrl.text.trim().toLowerCase();
    return [
      for (final user in users)
        if (_matches(user, name)) user,
    ];
  }

  bool _matches(Map<String, dynamic> user, String name) {
    final role = user['role']?.toString() ?? '';
    final active = user['active'] == true;
    if (typeFilter == 'TEACHER' && role != 'TEACHER') return false;
    if (typeFilter == 'STUDENT' && role != 'STUDENT') return false;
    if (statusFilter == 'ACTIVE' && !active) return false;
    if (statusFilter == 'INACTIVE' && active) return false;
    if (name.isEmpty) return true;
    final hay = [
      user['fullName'],
      user['email'],
      user['phone'],
      user['publicId'],
    ].map((v) => v?.toString().toLowerCase() ?? '').join(' ');
    return hay.contains(name);
  }

  void _resetFilters() {
    setState(() {
      statusFilter = 'ALL';
      typeFilter = 'ALL';
      nameCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(sessionProvider).role;
    if (!isAdmin(role)) {
      return Scaffold(
        appBar: fairylandAppBar(context, title: 'Check User status'),
        body: const EmptyView(title: 'Only an administrator can check user status'),
      );
    }

    final rows = _filtered;
    final activeCount = rows.where((user) => user['active'] == true).length;
    final inactiveCount = rows.length - activeCount;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: fairylandAppBar(
        context,
        title: 'Check User status',
        actions: [
          IconButton(tooltip: 'Refresh', onPressed: load, icon: const Icon(Icons.refresh_outlined)),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: 'Could not load users', detail: error)
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  children: [
                    Text(
                      'Teachers and students, with active and inactive accounts.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: const Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final stacked = constraints.maxWidth < 820;
                        final nameField = TextField(
                          controller: nameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Name',
                            hintText: 'Filter by name, email, phone, or ID',
                            prefixIcon: Icon(Icons.search),
                          ),
                        );
                        final statusField = AppDropdownField<String>(
                          label: 'Status',
                          value: statusFilter,
                          items: const [
                            DropdownMenuItem(value: 'ALL', child: Text('All statuses')),
                            DropdownMenuItem(value: 'ACTIVE', child: Text('Active')),
                            DropdownMenuItem(value: 'INACTIVE', child: Text('Inactive')),
                          ],
                          onChanged: (value) => setState(() => statusFilter = value ?? 'ALL'),
                        );
                        final typeField = AppDropdownField<String>(
                          label: 'Type',
                          value: typeFilter,
                          items: const [
                            DropdownMenuItem(value: 'ALL', child: Text('All types')),
                            DropdownMenuItem(value: 'TEACHER', child: Text('Teacher')),
                            DropdownMenuItem(value: 'STUDENT', child: Text('Student')),
                          ],
                          onChanged: (value) => setState(() => typeFilter = value ?? 'ALL'),
                        );
                        final reset = SizedBox(
                          height: 56,
                          child: OutlinedButton(
                            onPressed: _resetFilters,
                            child: const Text('Reset filters'),
                          ),
                        );
                        if (stacked) {
                          return Column(
                            children: [
                              nameField,
                              const SizedBox(height: 12),
                              statusField,
                              const SizedBox(height: 12),
                              typeField,
                              const SizedBox(height: 12),
                              SizedBox(width: double.infinity, child: reset),
                            ],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 2, child: nameField),
                            const SizedBox(width: 12),
                            Expanded(child: statusField),
                            const SizedBox(width: 12),
                            Expanded(child: typeField),
                            const SizedBox(width: 12),
                            reset,
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _CountChip(label: 'Shown', value: '${rows.length}'),
                        _CountChip(label: 'Active', value: '$activeCount', color: const Color(0xFF0E6B56)),
                        _CountChip(label: 'Inactive', value: '$inactiveCount', color: const Color(0xFFB45309)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE5E7EB)),
                        ),
                        child: rows.isEmpty
                            ? const Padding(
                                padding: EdgeInsets.all(24),
                                child: Text('No users match these filters', style: TextStyle(color: Color(0xFF64748B))),
                              )
                            : Column(
                                children: [
                                  for (var i = 0; i < rows.length; i++) ...[
                                    _UserStatusTile(user: rows[i]),
                                    if (i < rows.length - 1) const Divider(height: 1),
                                  ],
                                ],
                              ),
                      ),
                    ),
                  ],
                ),
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip({required this.label, required this.value, this.color = const Color(0xFF334155)});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Text('$label: $value', style: TextStyle(color: color, fontWeight: FontWeight.w700)),
    );
  }
}

class _UserStatusTile extends StatelessWidget {
  const _UserStatusTile({required this.user});

  final Map<String, dynamic> user;

  @override
  Widget build(BuildContext context) {
    final active = user['active'] == true;
    final role = user['role']?.toString() ?? '';
    final typeLabel = role == 'TEACHER' ? 'Teacher' : 'Student';
    final name = user['fullName']?.toString() ?? 'Account';
    final email = user['email']?.toString() ?? '';
    final publicId = user['publicId']?.toString() ?? '';
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: CircleAvatar(
        backgroundColor: role == 'TEACHER' ? const Color(0xFFE0F2FE) : const Color(0xFFECFDF5),
        child: Icon(
          role == 'TEACHER' ? Icons.groups_outlined : Icons.school_outlined,
          color: role == 'TEACHER' ? const Color(0xFF0369A1) : const Color(0xFF0E6B56),
        ),
      ),
      title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(
        [
          typeLabel,
          if (publicId.isNotEmpty) publicId,
          if (email.isNotEmpty) email,
        ].join(' · '),
      ),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active ? const Color(0xFFDCFCE7) : const Color(0xFFFFEDD5),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          active ? 'Active' : 'Inactive',
          style: TextStyle(
            color: active ? const Color(0xFF166534) : const Color(0xFF9A3412),
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

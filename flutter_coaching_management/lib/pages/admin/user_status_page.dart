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
  List<Map<String, dynamic>> users = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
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

  String _value(Map<String, dynamic> user, String field) {
    switch (field) {
      case 'name':
        return user['fullName']?.toString() ?? '';
      case 'type':
        return user['role']?.toString() == 'TEACHER' ? 'Teacher' : 'Student';
      case 'id':
        return user['publicId']?.toString() ?? '';
      case 'email':
        return user['email']?.toString() ?? '';
      case 'phone':
        return user['phone']?.toString() ?? '';
      case 'status':
        return user['active'] == true ? 'Active' : 'Inactive';
      default:
        return '';
    }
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

    final activeCount = users.where((user) => user['active'] == true).length;
    final inactiveCount = users.length - activeCount;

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
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _CountChip(label: 'Shown', value: '${users.length}'),
                        _CountChip(label: 'Active', value: '$activeCount', color: const Color(0xFF0E6B56)),
                        _CountChip(label: 'Inactive', value: '$inactiveCount', color: const Color(0xFFB45309)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    CoachRecordTable(
                      rows: users,
                      valueFor: _value,
                      empty: 'No users match these filters',
                      minWidth: 980,
                      columns: const [
                        CoachTableColumn(label: 'Name', field: 'name', flex: 3),
                        CoachTableColumn(label: 'Type', field: 'type', flex: 2),
                        CoachTableColumn(label: 'ID', field: 'id', flex: 2),
                        CoachTableColumn(label: 'Email', field: 'email', flex: 3),
                        CoachTableColumn(label: 'Phone', field: 'phone', flex: 2),
                        CoachTableColumn(label: 'Status', field: 'status', flex: 2),
                      ],
                      cellFor: (user, field) {
                        if (field != 'status') {
                          final text = _value(user, field);
                          return Text(text.isEmpty ? '—' : text, overflow: TextOverflow.ellipsis);
                        }
                        final active = user['active'] == true;
                        return Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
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
                      },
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

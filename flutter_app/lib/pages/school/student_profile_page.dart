import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../widgets.dart';
import 'school_theme.dart';

class StudentProfilePage extends ConsumerStatefulWidget {
  const StudentProfilePage({super.key, this.studentId, this.userId});

  final String? studentId;
  final String? userId;

  @override
  ConsumerState<StudentProfilePage> createState() => _StudentProfilePageState();
}

class _StudentProfilePageState extends ConsumerState<StudentProfilePage> with SingleTickerProviderStateMixin {
  Map<String, dynamic>? profile;
  bool loading = true;
  String? error;
  late final TabController tabs;

  @override
  void initState() {
    super.initState();
    tabs = TabController(length: 5, vsync: this);
    load();
  }

  @override
  void dispose() {
    tabs.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = profile == null;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      final data = widget.studentId != null && widget.studentId!.isNotEmpty
          ? await api.studentProfile(widget.studentId!)
          : await api.studentProfileByUser(widget.userId ?? '');
      if (!mounted) return;
      setState(() {
        profile = data;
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

  Future<void> _status(String status) async {
    try {
      final id = profile?['id']?.toString() ?? widget.studentId;
      if (id == null || id.isEmpty) return;
      final data = await ref.read(apiProvider).updateStudentStatus(id, status);
      if (!mounted) return;
      setState(() => profile = data);
      showMessage(context, 'Status updated to $status');
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = isAdmin(ref.watch(sessionProvider).role);
    if (loading && profile == null) {
      return const ColoredBox(color: SchoolTheme.pageBg, child: Center(child: CircularProgressIndicator()));
    }
    if (error != null && profile == null) {
      return ColoredBox(color: SchoolTheme.pageBg, child: EmptyView(title: error!, detail: 'Student profile could not be loaded.'));
    }
    final p = profile!;
    return ColoredBox(
      color: SchoolTheme.pageBg,
      child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(p['fullName']?.toString() ?? 'Student', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              Text('${p['studentCode'] ?? ''} · ${p['catalogClassName'] ?? p['className'] ?? '—'} ${p['catalogSectionName'] ?? p['section'] ?? ''}'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Chip(label: Text(p['enrollmentStatus']?.toString() ?? '—')),
                  Chip(label: Text(p['paymentStatus']?.toString() ?? '—')),
                  Chip(label: Text('Attendance ${p['attendancePercent'] ?? 0}%')),
                ],
              ),
              if (admin)
                Align(
                  alignment: Alignment.centerLeft,
                  child: PopupMenuButton<String>(
                    onSelected: _status,
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'ACTIVE', child: Text('Mark active')),
                      PopupMenuItem(value: 'WITHDRAWN', child: Text('Withdraw')),
                      PopupMenuItem(value: 'ALUMNI', child: Text('Move to alumni')),
                    ],
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text('Change status', style: TextStyle(color: SchoolTheme.primaryBlue, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Material(
          color: Colors.transparent,
          child: TabBar(
            controller: tabs,
            isScrollable: true,
            tabs: const [
              Tab(text: 'Personal'),
              Tab(text: 'Academic'),
              Tab(text: 'Attendance'),
              Tab(text: 'Fees'),
              Tab(text: 'Remarks'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: tabs,
            children: [
              _list([
                _kv('Email', p['email']),
                _kv('Phone', p['phone']),
                _kv('Gender', p['gender']),
                _kv('Date of birth', p['dateOfBirth']),
                _kv('Address', p['address']),
                _kv('City', p['city']),
                _kv('Parent', p['parentName']),
                _kv('Parent phone', p['parentPhone']),
              ]),
              _list([
                _kv('Class', p['catalogClassName'] ?? p['className']),
                _kv('Section', p['catalogSectionName'] ?? p['section']),
                _kv('Session', p['academicSession']),
                _kv('Enrollment', p['enrollmentStatus']),
                _kv('Account', p['accountStatus']),
              ]),
              _history(p['attendance'] as List? ?? [], (row) => '${row['day']} · ${row['present'] == true ? 'Present' : 'Absent'}'),
              _history(p['fees'] as List? ?? [], (row) => '${row['month']} · ${money(row['amount'])} · ${row['paid'] == true ? 'Paid' : 'Due'}'),
              _history(p['performance'] as List? ?? [], (row) => row['note']?.toString() ?? ''),
            ],
          ),
        ),
      ],
      ),
    );
  }

  Widget _list(List<Widget> children) {
    return ListView(padding: const EdgeInsets.all(20), children: children);
  }

  Widget _kv(String label, dynamic value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Color(0xFF64748B), fontSize: 12)),
          Text(value?.toString().isNotEmpty == true ? value.toString() : '—', style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _history(List raw, String Function(Map<String, dynamic>) label) {
    final rows = [for (final item in raw) if (item is Map) Map<String, dynamic>.from(item)];
    if (rows.isEmpty) {
      return const EmptyView(title: 'Nothing recorded yet');
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: rows.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) => ListTile(title: Text(label(rows[i]))),
    );
  }
}

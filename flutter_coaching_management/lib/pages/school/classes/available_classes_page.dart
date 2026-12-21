import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../api.dart';
import '../../../format.dart';
import '../../../session.dart';
import '../../../widgets.dart';
import '../school_theme.dart';

class AvailableClassesPage extends ConsumerStatefulWidget {
  const AvailableClassesPage({super.key});

  @override
  ConsumerState<AvailableClassesPage> createState() => _AvailableClassesPageState();
}

class _AvailableClassesPageState extends ConsumerState<AvailableClassesPage> {
  List<Map<String, dynamic>> rows = [];
  List<Map<String, dynamic>> mine = [];
  Map<String, dynamic> settings = {};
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
      final available = await api.availableClasses();
      var requests = <Map<String, dynamic>>[];
      var cfg = <String, dynamic>{};
      try {
        requests = await api.assignmentRequests();
      } catch (_) {}
      try {
        cfg = await api.assignmentSettings();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        rows = available;
        mine = requests;
        settings = cfg;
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

  Future<void> _request(Map<String, dynamic> row) async {
    try {
      final result = await ref.read(apiProvider).requestAvailableClass({
        'className': row['className'],
        'sectionName': row['sectionName'],
        'subjectName': row['subjectName'],
        'startTime': row['suggestedStart'] ?? '09:00',
        'endTime': row['suggestedEnd'] ?? '10:00',
        'days': 'MON,TUE,WED,THU,FRI',
      });
      if (!mounted) return;
      final status = result['status']?.toString();
      showMessage(
        context,
        status == 'APPROVED' ? 'Class assigned to you.' : 'Request sent to admin for approval.',
      );
      await load();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    if (!canSchoolDashboard(session.role)) {
      return const EmptyView(title: 'School access only', detail: 'Sign in as a teacher or administrator.');
    }
    if (loading && rows.isEmpty) return const Center(child: CircularProgressIndicator());
    final eligible = rows.where((row) => row['eligible'] != false).toList();
    return ColoredBox(
      color: const Color(0xFFF8FAFC),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
        children: [
          Text('Available classes', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: SchoolTheme.navy)),
          const SizedBox(height: 4),
          Text(
            settings['requireAdminApproval'] == false
                ? 'If the slot is free and you are eligible, the class is assigned immediately.'
                : 'Request a class that needs a teacher. Admin approval is required by default.',
            style: const TextStyle(color: Color(0xFF64748B)),
          ),
          if (error != null) ...[const SizedBox(height: 8), Text(error!, style: const TextStyle(color: AppColors.error))],
          if (mine.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('Your requests', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            for (final row in mine)
              Card(
                child: ListTile(
                  title: Text('${row['subjectName']} · ${row['className']} ${row['sectionName'] ?? ''}'),
                  subtitle: Text('${row['startTime']}–${row['endTime']}'),
                  trailing: Text(row['status']?.toString() ?? ''),
                ),
              ),
          ],
          const SizedBox(height: 16),
          if (eligible.isEmpty)
            const Card(child: ListTile(title: Text('No open classes'), subtitle: Text('Every subject currently has a teacher, or none match your eligibility.')))
          else
            for (final row in eligible)
              Card(
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.class_outlined)),
                  title: Text('${row['subjectName']}'),
                  subtitle: Text('${row['className']} · Section ${row['sectionName'] ?? ''}'),
                  trailing: FilledButton(
                    onPressed: settings['allowSelfAssign'] == false ? null : () => _request(row),
                    child: Text(settings['requireAdminApproval'] == false ? 'Self assign' : 'Request'),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

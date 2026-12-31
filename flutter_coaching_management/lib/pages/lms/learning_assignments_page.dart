import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api.dart';
import '../../format.dart';
import '../../theme/coach_layout.dart';
import '../../widgets.dart';

class LearningAssignmentsPage extends ConsumerStatefulWidget {
  const LearningAssignmentsPage({super.key});

  @override
  ConsumerState<LearningAssignmentsPage> createState() => _LearningAssignmentsPageState();
}

class _LearningAssignmentsPageState extends ConsumerState<LearningAssignmentsPage> {
  List<Map<String, dynamic>> assignments = [];
  List<Map<String, dynamic>> plans = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = assignments.isEmpty;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      final a = await api.lmsAssignments();
      final p = await api.lmsPlans();
      if (!mounted) return;
      setState(() {
        assignments = a;
        plans = p.where((row) => row['status'] == 'PUBLISHED').toList();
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

  Future<void> createAssignment() async {
    final titleCtrl = TextEditingController();
    final sectionCtrl = TextEditingController();
    String? planId = plans.isNotEmpty ? plans.first['id']?.toString() : null;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('New assignment'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title')),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: planId,
                decoration: const InputDecoration(labelText: 'Learning plan'),
                items: [
                  for (final plan in plans)
                    DropdownMenuItem(value: plan['id'].toString(), child: Text(plan['title']?.toString() ?? '')),
                ],
                onChanged: (v) => setLocal(() => planId = v),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: sectionCtrl,
                decoration: const InputDecoration(
                  labelText: 'Batch section ID (optional)',
                  helperText: 'Published assignments sync active students from this batch',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create')),
          ],
        ),
      ),
    );
    if (ok != true || titleCtrl.text.trim().isEmpty || planId == null) return;
    await ref.read(apiProvider).lmsCreateAssignment({
      'title': titleCtrl.text.trim(),
      'planId': planId,
      if (sectionCtrl.text.trim().isNotEmpty) 'sectionId': sectionCtrl.text.trim(),
    });
    await load();
  }

  Future<void> publish(Map<String, dynamic> row) async {
    await ref.read(apiProvider).lmsPublishAssignment(row['id'].toString());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Assignment published — students see it under My Learning')),
    );
    await load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: coachingAlignedAppBar(
        context,
        AppBar(
          automaticallyImplyLeading: false,
          leading: coachingAppBarLeading(context),
          title: const Text('Learning assignments'),
          actions: [
            IconButton(onPressed: plans.isEmpty ? null : createAssignment, icon: const Icon(Icons.add)),
          ],
        ),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: error!)
              : RefreshIndicator(
                  onRefresh: load,
                  child: ListView(
                    padding: CoachLayout.pagePadding(context),
                    children: [
                      if (plans.isEmpty)
                        const Text('Publish a learning plan before creating assignments.'),
                      for (final row in assignments)
                        Card(
                          child: ListTile(
                            title: Text(row['title']?.toString() ?? ''),
                            subtitle: Text('${row['status']} · plan ${row['planTitle']}'),
                            trailing: row['status'] != 'PUBLISHED'
                                ? FilledButton(onPressed: () => publish(row), child: const Text('Publish'))
                                : const Icon(Icons.check_circle_outline, color: Colors.green),
                          ),
                        ),
                    ],
                  ),
                ),
    );
  }
}
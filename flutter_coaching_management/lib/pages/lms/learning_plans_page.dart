import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api.dart';
import '../../format.dart';
import '../../theme/coach_layout.dart';
import '../../widgets.dart';

class LearningPlansPage extends ConsumerStatefulWidget {
  const LearningPlansPage({super.key});

  @override
  ConsumerState<LearningPlansPage> createState() => _LearningPlansPageState();
}

class _LearningPlansPageState extends ConsumerState<LearningPlansPage> {
  List<Map<String, dynamic>> plans = [];
  List<Map<String, dynamic>> library = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = plans.isEmpty;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      final planRows = await api.lmsPlans();
      final libRows = await api.lmsContentLibrary(status: 'APPROVED');
      if (!mounted) return;
      setState(() {
        plans = planRows;
        library = libRows;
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

  Future<void> createPlan() async {
    final titleCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New learning plan'),
        content: TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create')),
        ],
      ),
    );
    if (ok != true || titleCtrl.text.trim().isEmpty) return;
    await ref.read(apiProvider).lmsCreatePlan({'title': titleCtrl.text.trim()});
    await load();
  }

  Future<void> editItems(Map<String, dynamic> plan) async {
    final detail = await ref.read(apiProvider).lmsPlanDetail(plan['id'].toString());
    final existing = (detail['items'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final selected = <String, bool>{};
    for (final row in existing) {
      final libId = row['contentLibraryId'];
      if (libId != null) selected[libId.toString()] = true;
    }

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('Sequence · ${plan['title']}'),
          content: SizedBox(
            width: CoachLayout.dialogMaxWidth(context),
            height: CoachLayout.isPhone(context) ? 300 : 360,
            child: library.isEmpty
                ? const Text('Approve library videos first.')
                : ListView(
                    children: [
                      for (final item in library)
                        CheckboxListTile(
                          value: selected[item['id'].toString()] ?? false,
                          onChanged: (v) => setLocal(() => selected[item['id'].toString()] = v == true),
                          title: Text(item['title']?.toString() ?? ''),
                        ),
                    ],
                  ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save order')),
          ],
        ),
      ),
    );
    if (saved != true) return;
    var seq = 1;
    final items = <Map<String, dynamic>>[];
    for (final item in library) {
      final id = item['id'].toString();
      if (selected[id] == true) {
        items.add({
          'sequenceNo': seq++,
          'contentLibraryId': id,
          'itemType': 'VIDEO',
          'title': item['title'],
          'mandatory': true,
        });
      }
    }
    await ref.read(apiProvider).lmsReplacePlanItems(plan['id'].toString(), items);
    await load();
  }

  Future<void> publish(Map<String, dynamic> plan) async {
    await ref.read(apiProvider).lmsPublishPlan(plan['id'].toString());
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
          title: const Text('Learning plans'),
          actions: [
            IconButton(onPressed: createPlan, icon: const Icon(Icons.add)),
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
                      for (final plan in plans)
                        Card(
                          child: ListTile(
                            title: Text(plan['title']?.toString() ?? ''),
                            subtitle: Text('${plan['status']} · ${plan['itemCount']} items'),
                            trailing: Wrap(
                              spacing: 4,
                              children: [
                                TextButton(onPressed: () => editItems(plan), child: const Text('Items')),
                                if (plan['status'] != 'PUBLISHED')
                                  FilledButton.tonal(onPressed: () => publish(plan), child: const Text('Publish')),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
    );
  }
}
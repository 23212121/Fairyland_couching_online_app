import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../widgets.dart';
import 'batch_content_tree_panel.dart';

/// Pick a batch, then browse Batch → Subject → Topic for uploads.
class CoachingContentLibraryPage extends ConsumerStatefulWidget {
  const CoachingContentLibraryPage({super.key});

  @override
  ConsumerState<CoachingContentLibraryPage> createState() => _CoachingContentLibraryPageState();
}

class _CoachingContentLibraryPageState extends ConsumerState<CoachingContentLibraryPage> {
  List<Map<String, dynamic>> batches = [];
  String? sectionId;
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final rows = await ref.read(apiProvider).myClassCatalogBatches();
      if (!mounted) return;
      setState(() {
        batches = rows;
        sectionId ??= rows.isNotEmpty ? rows.first['id']?.toString() : null;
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

  Map<String, dynamic>? get _batch {
    for (final b in batches) {
      if (b['id']?.toString() == sectionId) return b;
    }
    return null;
  }

  String _label(Map<String, dynamic> b) {
    final d = b['displayName']?.toString();
    if (d != null && d.isNotEmpty) return d;
    return b['name']?.toString() ?? 'Batch';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: coachingAlignedAppBar(
        context,
        AppBar(
          automaticallyImplyLeading: false,
          leading: coachingAppBarLeading(context),
          title: const Text('Content library'),
          actions: [
            TextButton(
              onPressed: () => context.push('/lms/content-library'),
              child: const Text('All drafts'),
            ),
          ],
        ),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? Center(child: EmptyView(title: error!))
              : batches.isEmpty
                  ? const Center(child: Text('Create a batch first under Batch Management.'))
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          width: 260,
                          child: Material(
                            color: Colors.white,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.all(16),
                                  child: Text('Batches', style: TextStyle(fontWeight: FontWeight.w800)),
                                ),
                                Expanded(
                                  child: ListView(
                                    children: [
                                      for (final b in batches)
                                        ListTile(
                                          selected: b['id']?.toString() == sectionId,
                                          title: Text(_label(b)),
                                          subtitle: Text('${b['className'] ?? ''}'),
                                          onTap: () => setState(() => sectionId = b['id']?.toString()),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: _batch == null
                                ? const SizedBox.shrink()
                                : BatchContentTreePanel(
                                    classId: _batch!['classId'].toString(),
                                    sectionId: sectionId!,
                                    batchLabel: _label(_batch!),
                                  ),
                          ),
                        ),
                      ],
                    ),
    );
  }
}
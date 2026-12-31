import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../theme/coach_layout.dart';
import '../../widgets.dart';
import '../../widgets/mobile_toolbar.dart';

class ContentLibraryPage extends ConsumerStatefulWidget {
  const ContentLibraryPage({super.key});

  @override
  ConsumerState<ContentLibraryPage> createState() => _ContentLibraryPageState();
}

class _ContentLibraryPageState extends ConsumerState<ContentLibraryPage> {
  List<Map<String, dynamic>> items = [];
  bool loading = true;
  String? error;
  String statusFilter = '';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = items.isEmpty;
      error = null;
    });
    try {
      final rows = await ref.read(apiProvider).lmsContentLibrary(status: statusFilter.isEmpty ? null : statusFilter);
      if (!mounted) return;
      setState(() {
        items = rows;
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

  Future<void> approve(String id) async {
    await ref.read(apiProvider).lmsUpdateContentLibrary(id, {'status': 'APPROVED'});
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
          title: const Text('Content library'),
          actions: [
            AdaptiveToolbarAction(
              label: 'Upload draft',
              icon: Icons.cloud_upload_outlined,
              onPressed: () => context.push('/lms/content-library/upload'),
            ),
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
                      Wrap(
                        spacing: 8,
                        children: [
                          ChoiceChip(
                            label: const Text('All'),
                            selected: statusFilter.isEmpty,
                            onSelected: (_) => setState(() {
                              statusFilter = '';
                              load();
                            }),
                          ),
                          ChoiceChip(
                            label: const Text('Draft'),
                            selected: statusFilter == 'DRAFT',
                            onSelected: (_) => setState(() {
                              statusFilter = 'DRAFT';
                              load();
                            }),
                          ),
                          ChoiceChip(
                            label: const Text('Approved'),
                            selected: statusFilter == 'APPROVED',
                            onSelected: (_) => setState(() {
                              statusFilter = 'APPROVED';
                              load();
                            }),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (items.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 48),
                          child: Text('No library items yet. Upload stays off student menus until you publish an assignment.'),
                        )
                      else
                        CoachRecordTable(
                          rows: items,
                          minWidth: 820,
                          empty: 'No library items match these filters',
                          valueFor: (item, field) {
                            switch (field) {
                              case 'title':
                                return item['title']?.toString() ?? '';
                              case 'status':
                                return item['status']?.toString() ?? '';
                              case 'size':
                                return formatBytes((item['sizeBytes'] as num?)?.toInt() ?? 0);
                              default:
                                return '';
                            }
                          },
                          columns: const [
                            CoachTableColumn(label: 'Title', field: 'title', flex: 4),
                            CoachTableColumn(label: 'Status', field: 'status', flex: 2),
                            CoachTableColumn(label: 'Size', field: 'size', flex: 2),
                          ],
                          actions: (item) => item['status'] == 'DRAFT'
                              ? TextButton(onPressed: () => approve(item['id'].toString()), child: const Text('Approve'))
                              : const SizedBox.shrink(),
                        ),
                    ],
                  ),
                ),
    );
  }
}
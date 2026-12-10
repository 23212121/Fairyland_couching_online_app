import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../widgets.dart';
import 'quizzes_hub_page.dart';
import 'student_home_dashboard.dart';

class TestsPage extends ConsumerStatefulWidget {
  const TestsPage({super.key, this.embeddedInStudentShell = false});

  final bool embeddedInStudentShell;

  @override
  ConsumerState<TestsPage> createState() => _TestsPageState();
}

class _TestsPageState extends ConsumerState<TestsPage> {
  List<Map<String, dynamic>> rows = [];
  String? filter;
  bool loading = true;
  String? error;

  bool get staff {
    final role = ref.read(sessionProvider).role;
    return isAdmin(role) || role == 'TEACHER';
  }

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
      final loaded = await api.tests(status: filter);
      if (!mounted) return;
      setState(() {
        rows = loaded;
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

  bool _firstOfClass(List<Map<String, dynamic>> all, Map<String, dynamic> row) {
    final name = row['className']?.toString() ?? '';
    for (final item in all) {
      if ((item['className']?.toString() ?? '') == name) return item['id'] == row['id'];
    }
    return false;
  }

  void _openStudent(BuildContext context, Map<String, dynamic> row) {
    final status = row['myStatus']?.toString();
    final id = row['id'].toString();
    if (status == 'EVALUATED' || status == 'SUBMITTED') {
      context.push('/tests/$id/results');
      return;
    }
    if (row['status'] == 'PUBLISHED') context.push('/tests/$id');
  }

  Future<void> give(Map<String, dynamic> row) async {
    final id = row['id'].toString();
    final menuId = row['menuId']?.toString();
    final className = row['className']?.toString() ?? '';
    try {
      final api = ref.read(apiProvider);
      if (menuId != null && className.isNotEmpty) {
        await api.giveTest(id, menuId, className);
      } else if (row['status'] == 'DRAFT') {
        await api.publishTest(id);
      }
      if (mounted) context.go('/tests/give');
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> run(Future<void> Function() action) async {
    try {
      await action();
      await load();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    final body = loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: error!)
              : Column(
                  children: [
                    if (staff)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                        child: Wrap(
                          spacing: 8,
                          children: [
                            for (final item in [null, 'DRAFT', 'PUBLISHED', 'CLOSED'])
                              ChoiceChip(
                                label: Text(item == null ? 'All' : item[0] + item.substring(1).toLowerCase()),
                                selected: filter == item,
                                onSelected: (_) {
                                  setState(() => filter = item);
                                  load();
                                },
                              ),
                          ],
                        ),
                      ),
                    Expanded(
                      child: rows.isEmpty
                          ? EmptyView(
                              title: staff ? 'No tests yet' : 'No test for your class',
                              detail: staff ? 'Create a test for a class, then publish it. Students open it from Start test.' : 'When a teacher publishes a test for your class, it shows here.',
                            )
                          : ListView(
                              children: [
                                for (final row in rows) ...[
                                  if (_firstOfClass(rows, row))
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                                      child: Text(row['className']?.toString() ?? 'Class', style: Theme.of(context).textTheme.titleSmall),
                                    ),
                                  ListTile(
                                    title: Text(row['name']?.toString() ?? 'Test'),
                                    subtitle: Text('${row['className'] ?? row['courseTitle'] ?? ''} · ${row['subjectTitle'] ?? ''}\n${row['questionCount']} questions · ${row['totalMarks']} marks · ${row['status']}'),
                                    isThreeLine: true,
                                    onTap: staff ? null : () => _openStudent(context, row),
                                    trailing: staff ? _StaffMenu(row: row, onRun: run, onReload: load) : _StudentAction(row: row),
                                  ),
                                  if (staff && row['status'] != 'CLOSED')
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: Padding(
                                        padding: const EdgeInsets.only(left: 8),
                                        child: TextButton(onPressed: () => give(row), child: const Text('Give test')),
                                      ),
                                    ),
                                ],
                              ],
                            ),
                    ),
                  ],
                );

    if (!staff) {
      final tabs = DefaultTabController(
        length: 2,
        child: Column(
          children: [
            const TabBar(
              labelColor: StudentCoachColors.header,
              unselectedLabelColor: Color(0xFF64748B),
              indicatorColor: StudentCoachColors.header,
              tabs: [
                Tab(text: 'Tests'),
                Tab(text: 'Quizzes'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  body,
                  const QuizzesHubPage(embedded: true),
                ],
              ),
            ),
          ],
        ),
      );
      if (widget.embeddedInStudentShell) {
        return ColoredBox(color: StudentCoachColors.pageBg, child: tabs);
      }
      return Scaffold(
        appBar: fairylandAppBar(context, title: 'Tests & Exams'),
        body: ColoredBox(color: StudentCoachColors.pageBg, child: tabs),
      );
    }

    if (widget.embeddedInStudentShell) {
      return ColoredBox(
        color: const Color(0xFFF8FAFC),
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: TextButton.icon(
                  onPressed: () async {
                    await context.push('/tests/new');
                    await load();
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('New test'),
                ),
              ),
            ),
            Expanded(child: body),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: fairylandAppBar(
        context,
        title: staff ? 'Create Test' : 'Start test',
        actions: [
          if (staff) IconButton(tooltip: 'New test', onPressed: () async {
            await context.push('/tests/new');
            await load();
          }, icon: const Icon(Icons.add)),
        ],
      ),
      body: body,
    );
  }
}

class _StudentAction extends StatelessWidget {
  const _StudentAction({required this.row});
  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    final status = row['myStatus']?.toString();
    final id = row['id'].toString();
    if (status == 'EVALUATED' || status == 'SUBMITTED') {
      return TextButton(onPressed: () => context.push('/tests/$id/results'), child: const Text('Result'));
    }
    if (row['status'] != 'PUBLISHED') return const SizedBox.shrink();
    return TextButton(onPressed: () => context.push('/tests/$id'), child: Text(status == 'IN_PROGRESS' ? 'Resume' : 'Start test'));
  }
}

class _StaffMenu extends StatelessWidget {
  const _StaffMenu({required this.row, required this.onRun, required this.onReload});
  final Map<String, dynamic> row;
  final Future<void> Function(Future<void> Function()) onRun;
  final Future<void> Function() onReload;

  @override
  Widget build(BuildContext context) {
    final id = row['id'].toString();
    final status = row['status']?.toString();
    return PopupMenuButton<String>(
      onSelected: (action) async {
        final api = ProviderScope.containerOf(context).read(apiProvider);
        switch (action) {
          case 'edit':
            await context.push('/tests/$id/edit');
            await onReload();
          case 'results':
            context.push('/tests/$id/results');
          case 'publish':
            await onRun(() => api.publishTest(id));
          case 'unpublish':
            await onRun(() => api.unpublishTest(id));
          case 'close':
            await onRun(() => api.closeTest(id));
          case 'duplicate':
            await onRun(() => api.duplicateTest(id));
          case 'delete':
            await onRun(() => api.deleteTest(id));
        }
      },
      itemBuilder: (context) => [
        if (status == 'DRAFT') const PopupMenuItem(value: 'edit', child: Text('Edit')),
        const PopupMenuItem(value: 'results', child: Text('View results')),
        if (status == 'DRAFT') const PopupMenuItem(value: 'publish', child: Text('Publish')),
        if (status == 'PUBLISHED') const PopupMenuItem(value: 'unpublish', child: Text('Unpublish')),
        if (status == 'PUBLISHED') const PopupMenuItem(value: 'close', child: Text('Close')),
        const PopupMenuItem(value: 'duplicate', child: Text('Duplicate')),
        if (status == 'DRAFT') const PopupMenuItem(value: 'delete', child: Text('Delete')),
      ],
    );
  }
}

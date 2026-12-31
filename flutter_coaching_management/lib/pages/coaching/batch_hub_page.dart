import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../widgets.dart';
import '../school/classes/batch_assign_dialog.dart';
import '../school/classes/classes_pages.dart';
import '../school/classes/classes_subjects_page.dart';
import '../school/classes/subject_chapters_studio_page.dart';
import 'batch_content_tree_panel.dart';

/// One batch — overview, subjects, teachers, students, content, live, tests.
class BatchHubPage extends ConsumerStatefulWidget {
  const BatchHubPage({super.key, required this.sectionId, this.classId, this.initialTab});

  final String sectionId;
  final String? classId;
  final String? initialTab;

  @override
  ConsumerState<BatchHubPage> createState() => _BatchHubPageState();
}

class _BatchHubPageState extends ConsumerState<BatchHubPage> with SingleTickerProviderStateMixin, ClassCatalogLoader {
  late TabController tabs;
  Map<String, dynamic>? batch;
  List<Map<String, dynamic>> studentUsers = [];
  bool loading = true;
  String? error;

  int _tabIndex() {
    return switch (widget.initialTab) {
      'subjects' => 1,
      'teachers' => 2,
      'students' => 3,
      'content' => 4,
      'live' => 5,
      'tests' => 6,
      _ => 0,
    };
  }

  @override
  void initState() {
    super.initState();
    tabs = TabController(length: 7, vsync: this, initialIndex: _tabIndex().clamp(0, 6));
    _load();
  }

  @override
  void dispose() {
    tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      loading = batch == null;
      error = null;
    });
    try {
      await loadCatalogBase();
      final rows = await ref.read(apiProvider).myClassCatalogBatches();
      Map<String, dynamic>? found;
      for (final b in rows) {
        if (b['id']?.toString() == widget.sectionId) {
          found = b;
          break;
        }
      }
      if (catalogAdmin) {
        loadStudentAccounts(ref.read(apiProvider), schoolWide: true).then((users) {
          if (mounted) setState(() => studentUsers = users);
        }).catchError((_) {});
      }
      if (!mounted) return;
      setState(() {
        batch = found;
        loading = false;
        error = found == null ? 'Batch not found' : null;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        loading = false;
      });
    }
  }

  String _batchLabel(Map<String, dynamic> b) {
    final d = b['displayName']?.toString();
    if (d != null && d.isNotEmpty) return d;
    return b['name']?.toString() ?? 'Batch';
  }

  String get _classId => batch?['classId']?.toString() ?? widget.classId ?? '';

  List<Map<String, dynamic>> get _programs => catalogClasses;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (error != null || batch == null) {
      return Scaffold(
        appBar: coachingAlignedAppBar(
          context,
          AppBar(
            automaticallyImplyLeading: false,
            leading: coachingAppBarLeading(context),
            title: const Text('Batch'),
          ),
        ),
        body: Center(child: EmptyView(title: error ?? 'Not found')),
      );
    }
    final b = batch!;
    final label = _batchLabel(b);
    final subjects = (b['subjects'] as List? ?? []).length;
    final students = (b['studentCount'] as num?)?.toInt() ?? 0;
    final status = b['status']?.toString() ?? 'ACTIVE';

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: coachingAlignedAppBar(
        context,
        AppBar(
        automaticallyImplyLeading: false,
        leading: coachingAppBarLeading(context),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            Text(
              '${b['className'] ?? ''} · ${b['academicYear'] ?? ''}',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ],
        ),
        bottom: TabBar(
          controller: tabs,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Overview'),
            Tab(text: 'Subjects'),
            Tab(text: 'Teachers'),
            Tab(text: 'Students'),
            Tab(text: 'Content'),
            Tab(text: 'Live classes'),
            Tab(text: 'Tests'),
          ],
        ),
      ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Chip(
                  label: Text(status.toUpperCase()),
                  backgroundColor: status.toUpperCase() == 'ACTIVE' ? const Color(0xFFDCFCE7) : const Color(0xFFF1F5F9),
                ),
                Chip(label: Text('$students students')),
                Chip(label: Text('$subjects subjects')),
                if (catalogAdmin)
                  ActionChip(
                    avatar: const Icon(Icons.group_add_outlined, size: 18),
                    label: const Text('Assign batch'),
                    onPressed: () async {
                      final ok = await showBatchAssignDialog(
                        context: context,
                        ref: ref,
                        sectionId: widget.sectionId,
                        batchLabel: label,
                        teachers: teachers,
                        students: studentUsers,
                      );
                      if (ok) await _load();
                    },
                  ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: tabs,
              children: [
                _overviewTab(b),
                _subjectsTab(),
                _teachersTab(b),
                _studentsTab(),
                BatchContentTreePanel(
                  classId: _classId,
                  sectionId: widget.sectionId,
                  batchLabel: label,
                ),
                _liveTab(),
                _testsTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _overviewTab(Map<String, dynamic> b) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Batch workflow', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                const SizedBox(height: 12),
                const _StepLine('1', 'Subjects & topics', 'Define Mathematics, Physics, chapters under each.'),
                const _StepLine('2', 'Teachers & students', 'Assign who teaches and who learns in this batch.'),
                const _StepLine('3', 'Content', 'Upload videos and notes under the correct topic.'),
                const _StepLine('4', 'Visibility', 'Assigned teachers and students see this content automatically.'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            title: const Text('Schedule'),
            subtitle: Text([
              b['scheduleSummary'],
              b['scheduleDays'],
              b['description'],
            ].whereType<String>().where((s) => s.isNotEmpty).join(' · ')),
          ),
        ),
      ],
    );
  }

  Widget _subjectsTab() {
    if (_classId.isEmpty) {
      return const Center(child: Text('Missing program for this batch.'));
    }
    if (!catalogAdmin) {
      return const ClassesSubjectsPage();
    }
    return SubjectChaptersStudioPage(
      programs: _programs,
      teachers: teachers,
      initialProgramId: _classId,
    );
  }

  Widget _teachersTab(Map<String, dynamic> b) {
    final lines = (b['subjects'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Subject teachers in this batch', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        if (lines.isEmpty)
          const Text('No subject teachers yet. Use Assign batch or Subject Management.')
        else
          for (final s in lines)
            Card(
              child: ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(s['subjectName']?.toString() ?? 'Subject'),
                subtitle: Text(s['teacherName']?.toString() ?? 'No teacher'),
              ),
            ),
      ],
    );
  }

  Widget _studentsTab() {
    final cid = _classId;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Enroll and manage students for this batch', textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: cid.isEmpty
                  ? null
                  : () => context.push(
                        '/coaching/students?classId=$cid&sectionId=${widget.sectionId}',
                      ),
              child: const Text('Open student enrollment'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _liveTab() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.videocam_outlined, size: 48, color: Color(0xFF2563EB)),
            const SizedBox(height: 12),
            const Text('Schedule live classes for this batch', textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => context.push(
                Uri(
                  path: '/admin/schedule-class',
                  queryParameters: {
                    if (widget.classId != null) 'classId': widget.classId!,
                    'sectionId': widget.sectionId,
                  },
                ).toString(),
              ),
              child: const Text('Open live class scheduler'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _testsTab() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.fact_check_outlined, size: 48, color: Color(0xFF2563EB)),
            const SizedBox(height: 12),
            const Text('Create tests and assign to batches or subjects', textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: () => context.push('/tests'), child: const Text('Tests & assignments')),
          ],
        ),
      ),
    );
  }
}

class _StepLine extends StatelessWidget {
  const _StepLine(this.n, this.title, this.detail);
  final String n;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(radius: 14, child: Text(n, style: const TextStyle(fontSize: 12))),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(detail, style: const TextStyle(color: Color(0xFF64748B), fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
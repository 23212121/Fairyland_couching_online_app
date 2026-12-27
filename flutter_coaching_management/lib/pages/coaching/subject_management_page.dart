import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../widgets.dart';

class SubjectManagementPage extends ConsumerStatefulWidget {
  const SubjectManagementPage({super.key});

  @override
  ConsumerState<SubjectManagementPage> createState() => _SubjectManagementPageState();
}

class _SubjectManagementPageState extends ConsumerState<SubjectManagementPage> {
  final search = TextEditingController();
  List<Map<String, dynamic>> subjects = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = subjects.isEmpty;
      error = null;
    });
    try {
      final rows = await ref.read(apiProvider).managedCourseSubjects();
      if (!mounted) return;
      setState(() {
        subjects = rows;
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

  List<Map<String, dynamic>> get filtered {
    final q = search.text.trim().toLowerCase();
    if (q.isEmpty) return subjects;
    return subjects.where((row) {
      final hay = [row['title'], row['courseTitle'], row['code']].whereType<String>().join(' ').toLowerCase();
      return hay.contains(q);
    }).toList();
  }

  Map<String, List<Map<String, dynamic>>> get grouped {
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final row in filtered) {
      final course = row['courseTitle']?.toString() ?? 'Course';
      groups.putIfAbsent(course, () => []).add(row);
    }
    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final admin = isAdmin(ref.watch(sessionProvider).role);
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: fairylandAppBar(context, title: 'Subject Management'),
      floatingActionButton: admin
          ? FloatingActionButton.extended(
              onPressed: () async {
                await context.push('/coaching/manage-subjects/new');
                if (mounted) await load();
              },
              icon: const Icon(Icons.add),
              label: const Text('Create Subject'),
            )
          : null,
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: error!)
              : RefreshIndicator(
                  onRefresh: load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Subject Management',
                              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          if (admin)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFFDBEAFE),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text('Admin', style: TextStyle(color: Color(0xFF1D4ED8), fontWeight: FontWeight.w700)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        admin
                            ? 'All subjects grouped by course.'
                            : 'Subjects assigned to you, grouped by course.',
                        style: const TextStyle(color: Color(0xFF64748B)),
                      ),
                      const SizedBox(height: 16),
                      AppTextField(
                        label: 'Search subject or course',
                        hintText: 'Search subject or course...',
                        controller: search,
                        prefixIconData: Icons.search,
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 16),
                      if (grouped.isEmpty)
                        const EmptyView(title: 'No subjects yet', detail: 'Create a subject under a course to get started.')
                      else
                        for (final entry in grouped.entries) ...[
                          Padding(
                            padding: const EdgeInsets.only(top: 8, bottom: 8),
                            child: Text(entry.key, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                          ),
                          for (final subject in entry.value) _subjectCard(context, subject, admin),
                        ],
                    ],
                  ),
                ),
    );
  }

  Widget _subjectCard(BuildContext context, Map<String, dynamic> subject, bool admin) {
    final imageUrl = subject['imageUrl']?.toString();
    final active = subject['active'] != false;
    final chapters = subject['chapterCount'] ?? 0;
    final code = subject['code']?.toString();
    final subtitle = [
      if (code != null && code.isNotEmpty) code,
      '$chapters Chapters',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () async {
            await context.push('/coaching/manage-subjects/${subject['id']}');
            if (mounted) await load();
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 56,
                    height: 56,
                    child: imageUrl != null && imageUrl.isNotEmpty
                        ? Image.network(imageUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _placeholder())
                        : _placeholder(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(subject['title']?.toString() ?? 'Subject', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      const SizedBox(height: 4),
                      Text(subtitle, style: const TextStyle(color: Color(0xFF64748B))),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: active ? const Color(0xFFDCFCE7) : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    active ? 'Active' : 'Inactive',
                    style: TextStyle(
                      color: active ? const Color(0xFF15803D) : const Color(0xFF64748B),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (admin) const Icon(Icons.chevron_right, color: Color(0xFF94A3B8)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _placeholder() {
    return Container(
      color: const Color(0xFFEFF6FF),
      child: const Icon(Icons.menu_book_outlined, color: Color(0xFF2563EB)),
    );
  }
}

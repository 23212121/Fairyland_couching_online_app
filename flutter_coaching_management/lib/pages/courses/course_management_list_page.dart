import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../theme/coach_layout.dart';
import '../../widgets.dart';

class CourseManagementListPage extends ConsumerStatefulWidget {
  const CourseManagementListPage({super.key});

  @override
  ConsumerState<CourseManagementListPage> createState() => _CourseManagementListPageState();
}

class _CourseManagementListPageState extends ConsumerState<CourseManagementListPage> {
  final search = TextEditingController();
  List<Map<String, dynamic>> courses = [];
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
      loading = courses.isEmpty;
      error = null;
    });
    try {
      final rows = await ref.read(apiProvider).courseManagementList();
      if (!mounted) return;
      setState(() {
        courses = rows;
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
    if (q.isEmpty) return courses;
    return courses.where((c) {
      final hay = [
        c['title'],
        c['description'],
        c['subjectName'],
        c['teacherName'],
        c['batchName'],
      ].whereType<String>().join(' ').toLowerCase();
      return hay.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final isAdminRole = isAdmin(session.role);
    final title = isAdminRole ? 'All courses' : 'My courses';

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: fairylandAppBar(context, title: 'Course management'),
      body: RefreshIndicator(
        onRefresh: load,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(
              isAdminRole
                  ? 'Review and manage every coaching course.'
                  : 'Courses assigned to you only.',
              style: const TextStyle(color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Search courses',
              controller: search,
              prefixIconData: Icons.search,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 20),
            if (loading)
              const Center(child: Padding(padding: EdgeInsets.all(48), child: CircularProgressIndicator()))
            else if (error != null)
              EmptyView(title: error!)
            else if (filtered.isEmpty)
              const EmptyView(title: 'No courses', detail: 'Create a catalog course or ask admin for assignment.')
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final cross = constraints.maxWidth > 1100 ? 3 : (constraints.maxWidth > 700 ? 2 : 1);
                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: cross,
                      mainAxisSpacing: 16,
                      crossAxisSpacing: 16,
                      mainAxisExtent: 300,
                    ),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) => _CourseCard(
                      course: filtered[index],
                      onTap: () => context.push('/coaching/courses/${filtered[index]['id']}'),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({required this.course, required this.onTap});

  final Map<String, dynamic> course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status = course['status']?.toString() ?? 'Inactive';
    final active = status.toLowerCase() == 'active';
    final banner = course['bannerUrl']?.toString();
    final desc = course['description']?.toString() ?? '';
    final shortDesc = desc.length > 100 ? '${desc.substring(0, 97)}...' : desc;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: CoachLayout.courseBannerHeight,
              child: banner != null && banner.isNotEmpty
                  ? Image.network(banner, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _thumbFallback())
                  : _thumbFallback(),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: active ? const Color(0xFFDCFCE7) : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            status,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: active ? const Color(0xFF15803D) : const Color(0xFF64748B),
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (course['subjectName'] != null)
                          Flexible(
                            child: Text(
                              course['subjectName'].toString(),
                              style: const TextStyle(fontSize: 11, color: Color(0xFF6366F1), fontWeight: FontWeight.w600),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      course['title']?.toString() ?? 'Course',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, height: 1.2),
                    ),
                    if (shortDesc.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(shortDesc, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF64748B), fontSize: 12)),
                    ],
                    const Spacer(),
                    Text(
                      'By ${course['teacherName'] ?? 'Faculty'}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      children: [
                        _chip(Icons.menu_book_outlined, '${course['chapterCount'] ?? 0} ch'),
                        _chip(Icons.play_circle_outline, '${course['videoCount'] ?? 0} videos'),
                        _chip(Icons.people_outline, '${course['studentCount'] ?? 0} students'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _thumbFallback() {
    return Container(
      color: const Color(0xFFE0E7FF),
      child: const Center(child: Icon(Icons.school_outlined, size: 48, color: Color(0xFF4F46E5))),
    );
  }

  Widget _chip(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: const Color(0xFF64748B)),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
      ],
    );
  }
}
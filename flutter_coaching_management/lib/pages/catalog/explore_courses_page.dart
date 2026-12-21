import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../theme/student_coach_theme.dart';
import '../../widgets.dart';

class ExploreCoursesPage extends ConsumerStatefulWidget {
  const ExploreCoursesPage({super.key, this.embedded = false});

  final bool embedded;

  @override
  ConsumerState<ExploreCoursesPage> createState() => _ExploreCoursesPageState();
}

class _ExploreCoursesPageState extends ConsumerState<ExploreCoursesPage> {
  List<Map<String, dynamic>> subjects = [];
  List<Map<String, dynamic>> courses = [];
  String? subjectId;
  final search = TextEditingController();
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
      final api = ref.read(apiProvider);
      final subjectRows = await api.catalogSubjects();
      final courseRows = await api.catalogExplore(subjectId: subjectId, q: search.text);
      if (!mounted) return;
      setState(() {
        subjects = subjectRows;
        courses = courseRows;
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

  String _heading() {
    if (subjectId == null) return 'Popular courses';
    for (final subject in subjects) {
      if (subject['id']?.toString() == subjectId) {
        return '${subject['title']} courses';
      }
    }
    return 'Courses';
  }

  @override
  Widget build(BuildContext context) {
    final body = ColoredBox(
      color: StudentCoachColors.pageBg,
      child: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: error!)
              : RefreshIndicator(
                  onRefresh: load,
                  child: ListView(
                    padding: CoachLayout.pagePadding(context),
                    children: [
                      Text('Explore Courses', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 12),
                      TextField(
                        controller: search,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          hintText: 'Search History, Rajasthan, Geography...',
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(borderSide: BorderSide.none, borderRadius: BorderRadius.all(Radius.circular(14))),
                        ),
                        onSubmitted: (_) => load(),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ChoiceChip(
                            label: const Text('All'),
                            selected: subjectId == null,
                            onSelected: (_) {
                              setState(() => subjectId = null);
                              load();
                            },
                          ),
                          for (final subject in subjects)
                            ChoiceChip(
                              label: Text(subject['title']?.toString() ?? 'Subject'),
                              selected: subjectId == subject['id']?.toString(),
                              onSelected: (_) {
                                setState(() => subjectId = subject['id']?.toString());
                                load();
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Text(
                        _heading(),
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 12),
                      if (courses.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 32),
                          child: Text('No courses in this subject yet. Teachers will publish courses here for purchase.', textAlign: TextAlign.center),
                        )
                      else
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final cols = CoachLayout.courseColumns(context);
                            if (cols == 1) {
                              return Column(
                                children: [
                                  for (final course in courses)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 12),
                                      child: _CourseCard(course: course),
                                    ),
                                ],
                              );
                            }
                            final gap = 12.0;
                            final width = (constraints.maxWidth - gap * (cols - 1)) / cols;
                            return Wrap(
                              spacing: gap,
                              runSpacing: gap,
                              children: [
                                for (final course in courses)
                                  SizedBox(width: width, child: _CourseCard(course: course)),
                              ],
                            );
                          },
                        ),
                    ],
                  ),
                ),
    );
    if (widget.embedded) return body;
    return Scaffold(appBar: fairylandAppBar(context, title: 'Explore Courses'), body: body);
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({required this.course});
  final Map<String, dynamic> course;

  @override
  Widget build(BuildContext context) {
    final banner = course['bannerUrl']?.toString();
    final days = course['validityDays'];
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push('/content/course/${course['id']}'),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Builder(
            builder: (context) {
              final stacked = CoachLayout.isPhone(context);
              final thumb = ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: banner == null || banner.isEmpty
                    ? Container(
                        width: stacked ? double.infinity : 92,
                        height: stacked ? 120 : 72,
                        color: const Color(0xFFE2E8F0),
                        child: const Icon(Icons.menu_book_outlined),
                      )
                    : Image.network(
                        banner,
                        width: stacked ? double.infinity : 92,
                        height: stacked ? 120 : 72,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          width: stacked ? double.infinity : 92,
                          height: stacked ? 120 : 72,
                          color: const Color(0xFFE2E8F0),
                        ),
                      ),
              );
              final info = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(course['title']?.toString() ?? 'Course', style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(
                    '${course['videoCount'] ?? 0} Videos · ${course['chapterCount'] ?? 0} Chapters · ${course['free'] == true ? 'Free' : money(course['priceInr'])}',
                    style: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: [
                      if (days != null)
                        Chip(
                          visualDensity: VisualDensity.compact,
                          label: Text('$days Days Validity', style: const TextStyle(fontSize: 11, color: Color(0xFF15803D))),
                          backgroundColor: const Color(0xFFDCFCE7),
                          side: BorderSide.none,
                        ),
                      if (course['enrolled'] == true)
                        const Chip(
                          visualDensity: VisualDensity.compact,
                          label: Text('Purchased', style: TextStyle(fontSize: 11)),
                          side: BorderSide.none,
                        ),
                    ],
                  ),
                  TextButton(
                    onPressed: () => context.push('/content/course/${course['id']}'),
                    child: const Text('View course details →'),
                  ),
                ],
              );
              if (stacked) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    thumb,
                    const SizedBox(height: 10),
                    info,
                  ],
                );
              }
              return Row(
                children: [
                  thumb,
                  const SizedBox(width: 12),
                  Expanded(child: info),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api.dart';
import '../../theme/student_coach_theme.dart';
import '../../widgets.dart';
import 'student_course_cards.dart';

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
  String priceFilter = 'all';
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

  bool _purchased(Map<String, dynamic> course) =>
      course['enrolled'] == true || course['access'] == 'ACTIVE' || course['access'] == 'NOT_STARTED';

  List<Map<String, dynamic>> get _visibleCourses {
    return courses.where((course) {
      final price = (course['priceInr'] as num?)?.toDouble() ?? 0;
      final free = course['free'] == true || price <= 0;
      return switch (priceFilter) {
        'free' => free,
        'paid' => !free,
        'under999' => !free && price <= 999,
        _ => true,
      };
    }).toList();
  }

  List<Map<String, dynamic>> get _purchasedMatches => _visibleCourses.where(_purchased).toList();

  List<Map<String, dynamic>> get _availableCourses => _visibleCourses.where((course) => !_purchased(course)).toList();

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
                          hintText: 'Search by course, subject, class or teacher',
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
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final option in const [
                            ('all', 'All prices'),
                            ('free', 'Free'),
                            ('paid', 'Paid'),
                            ('under999', 'Under ₹999'),
                          ])
                            ChoiceChip(
                              label: Text(option.$2),
                              selected: priceFilter == option.$1,
                              onSelected: (_) => setState(() => priceFilter = option.$1),
                            ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      if (_purchasedMatches.isNotEmpty) ...[
                        Text('Already purchased', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 12),
                        for (final course in _purchasedMatches)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: PurchasedCourseCard(course: course),
                          ),
                        const SizedBox(height: 8),
                      ],
                      Text(
                        _heading(),
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 12),
                      if (_availableCourses.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 32),
                          child: Text('No courses match this search. Try another name, subject, class or teacher.', textAlign: TextAlign.center),
                        )
                      else
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final cols = CoachLayout.courseColumns(context);
                            if (cols == 1) {
                              return Column(
                                children: [
                                  for (final course in _availableCourses)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 12),
                                      child: ExploreCourseCard(course: course),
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
                                for (final course in _availableCourses)
                                  SizedBox(width: width, child: ExploreCourseCard(course: course)),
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

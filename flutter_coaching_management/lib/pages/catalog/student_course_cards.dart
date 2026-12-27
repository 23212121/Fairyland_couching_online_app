import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../format.dart';
import '../../theme/coach_layout.dart';

class CourseBanner extends StatelessWidget {
  const CourseBanner({super.key, required this.url, this.icon = Icons.menu_book_outlined, this.height});

  final String? url;
  final IconData icon;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final bannerHeight = height ?? (CoachLayout.isPhone(context) ? 180.0 : 220.0);
    final fallback = Container(
      color: const Color(0xFFE2E8F0),
      child: Icon(icon, size: 42, color: const Color(0xFF64748B)),
    );
    return SizedBox(
      height: bannerHeight,
      width: double.infinity,
      child: url == null || url!.isEmpty
          ? fallback
          : Image.network(
              url!,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => fallback,
            ),
    );
  }
}

class CourseGrid extends StatelessWidget {
  const CourseGrid({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = CoachLayout.courseColumns(context);
        if (cols == 1) {
          return Column(
            children: [
              for (final child in children)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: child,
                ),
            ],
          );
        }
        const gap = 12.0;
        final width = (constraints.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }
}

class PurchasedCourseCard extends StatelessWidget {
  const PurchasedCourseCard({super.key, required this.course, this.compact = false});

  final Map<String, dynamic> course;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final banner = course['bannerUrl']?.toString();
    final progress = (course['progressPercent'] as num?)?.toInt() ?? 0;
    final watched = (course['completedVideos'] as num?)?.toInt();
    final totalVideos = (course['videoCount'] as num?)?.toInt();
    final access = course['access']?.toString();
    final canLearn = access == null || access == 'ACTIVE';
    final dense = compact || CoachLayout.courseColumns(context) > 1;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/content/course/${course['id']}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CourseBanner(url: banner, height: dense ? 96 : null),
            Padding(
              padding: EdgeInsets.fromLTRB(dense ? 10 : 16, dense ? 10 : 14, dense ? 10 : 16, dense ? 12 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    course['title']?.toString() ?? 'Course',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: dense ? 14 : 18, color: const Color(0xFF0F172A)),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(20)),
                    child: const Text('Purchased', style: TextStyle(color: Color(0xFF15803D), fontWeight: FontWeight.w700, fontSize: 12)),
                  ),
                  if (!dense) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Teacher: ${course['teacherName'] ?? 'Faculty'}',
                      style: const TextStyle(color: Color(0xFF475569)),
                    ),
                  ],
                  const SizedBox(height: 10),
                  LinearProgressIndicator(
                    value: (progress / 100).clamp(0, 1),
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(8),
                    backgroundColor: const Color(0xFFE2E8F0),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    watched != null && totalVideos != null
                        ? '$progress% complete · $watched of $totalVideos videos'
                        : '$progress% complete',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: dense ? 40 : 46,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0F172A),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                      ),
                      onPressed: canLearn ? () => context.push('/content/course/${course['id']}') : null,
                      child: Text(canLearn ? (dense ? 'Continue' : 'Continue Learning') : (access == 'NOT_STARTED' ? 'Starts soon' : 'Access ended')),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ExploreCourseCard extends StatelessWidget {
  const ExploreCourseCard({super.key, required this.course, this.compact = false});

  final Map<String, dynamic> course;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final banner = course['bannerUrl']?.toString();
    final purchased = course['enrolled'] == true || course['access'] == 'ACTIVE';
    final dense = compact || CoachLayout.courseColumns(context) > 1;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/content/course/${course['id']}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CourseBanner(url: banner, icon: Icons.play_lesson_outlined, height: dense ? 96 : null),
            Padding(
              padding: EdgeInsets.fromLTRB(dense ? 10 : 16, dense ? 10 : 14, dense ? 10 : 16, dense ? 12 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    course['title']?.toString() ?? 'Course',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: dense ? 14 : 17),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${course['catalogSubjectTitle'] ?? 'Course'} · Online',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    course['free'] == true ? 'Free' : money(course['priceInr']),
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: dense ? 14 : 16),
                  ),
                  const SizedBox(height: 12),
                  if (purchased)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(20)),
                      child: const Text('Purchased', style: TextStyle(color: Color(0xFF15803D), fontWeight: FontWeight.w700, fontSize: 12)),
                    )
                  else
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => context.push('/content/course/${course['id']}'),
                        child: Text(dense ? 'View & Buy' : 'View Details & Buy'),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

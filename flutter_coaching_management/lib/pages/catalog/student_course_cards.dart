import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../format.dart';
import '../../theme/coach_layout.dart';

class CourseBanner extends StatelessWidget {
  const CourseBanner({super.key, required this.url, this.icon = Icons.menu_book_outlined});

  final String? url;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final height = CoachLayout.isPhone(context) ? 180.0 : 220.0;
    final fallback = Container(
      color: const Color(0xFFE2E8F0),
      child: Icon(icon, size: 42, color: const Color(0xFF64748B)),
    );
    return SizedBox(
      height: height,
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

class PurchasedCourseCard extends StatelessWidget {
  const PurchasedCourseCard({super.key, required this.course});

  final Map<String, dynamic> course;

  @override
  Widget build(BuildContext context) {
    final banner = course['bannerUrl']?.toString();
    final progress = (course['progressPercent'] as num?)?.toInt() ?? 0;
    final access = course['access']?.toString();
    final canLearn = access == null || access == 'ACTIVE';
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/content/course/${course['id']}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CourseBanner(url: banner),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    course['title']?.toString() ?? 'Course',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: Color(0xFF0F172A)),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(20)),
                    child: const Text('Purchased', style: TextStyle(color: Color(0xFF15803D), fontWeight: FontWeight.w700, fontSize: 12)),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Teacher: ${course['teacherName'] ?? 'Faculty'}',
                    style: const TextStyle(color: Color(0xFF475569)),
                  ),
                  const SizedBox(height: 10),
                  LinearProgressIndicator(
                    value: (progress / 100).clamp(0, 1),
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(8),
                    backgroundColor: const Color(0xFFE2E8F0),
                  ),
                  const SizedBox(height: 4),
                  Text('$progress% complete', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0F172A),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                      ),
                      onPressed: canLearn ? () => context.push('/content/course/${course['id']}') : null,
                      child: Text(canLearn ? 'Continue Learning' : (access == 'NOT_STARTED' ? 'Starts soon' : 'Access ended')),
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
  const ExploreCourseCard({super.key, required this.course});

  final Map<String, dynamic> course;

  @override
  Widget build(BuildContext context) {
    final banner = course['bannerUrl']?.toString();
    final purchased = course['enrolled'] == true || course['access'] == 'ACTIVE';
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/content/course/${course['id']}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CourseBanner(url: banner, icon: Icons.play_lesson_outlined),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    course['title']?.toString() ?? 'Course',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${course['catalogSubjectTitle'] ?? 'Course'} · Online',
                    style: const TextStyle(color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    course['free'] == true ? 'Free' : money(course['priceInr']),
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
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
                        child: const Text('View Details & Buy'),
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

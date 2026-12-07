import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../widgets.dart';
import 'coaching_checkout.dart';

class CoachingMarketplacePage extends ConsumerStatefulWidget {
  const CoachingMarketplacePage({super.key});

  @override
  ConsumerState<CoachingMarketplacePage> createState() => _CoachingMarketplacePageState();
}

class _CoachingMarketplacePageState extends ConsumerState<CoachingMarketplacePage> with SingleTickerProviderStateMixin {
  late final TabController tabs = TabController(length: 6, vsync: this);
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
    tabs.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = courses.isEmpty;
      error = null;
    });
    try {
      final rows = await ref.read(apiProvider).courses();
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

  List<Map<String, dynamic>> _forTab(int index) {
    return courses.where((course) {
      final tab = (course['marketplaceTab'] ?? '').toString();
      final group = (course['libraryGroup'] ?? '').toString();
      final free = course['free'] == true;
      switch (index) {
        case 1:
          return group == 'PURCHASED' || tab == 'PURCHASED';
        case 2:
          return free || group == 'FREE' || tab == 'FREE';
        case 3:
          return !free && (tab == 'PAID' || group == 'EXPLORE');
        case 4:
          return tab == 'UPCOMING';
        case 5:
          return group == 'EXPIRED' || tab == 'EXPIRED';
        default:
          return true;
      }
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (error != null) return EmptyView(title: error!);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Text('Explore Courses', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
        ),
        TabBar(
          controller: tabs,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          labelColor: const Color(0xFF0F172A),
          unselectedLabelColor: const Color(0xFF64748B),
          indicatorColor: const Color(0xFF0F172A),
          tabs: const [
            Tab(text: 'All Courses'),
            Tab(text: 'My Purchased Courses'),
            Tab(text: 'Free Courses'),
            Tab(text: 'Paid Courses'),
            Tab(text: 'Upcoming Courses'),
            Tab(text: 'Expired Courses'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: tabs,
            children: [
              for (var i = 0; i < 6; i++) _CourseGrid(items: _forTab(i), onChanged: load),
            ],
          ),
        ),
      ],
    );
  }
}

class _CourseGrid extends StatelessWidget {
  const _CourseGrid({required this.items, required this.onChanged});
  final List<Map<String, dynamic>> items;
  final Future<void> Function() onChanged;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const EmptyView(title: 'No courses in this list', detail: 'Published courses that match this filter will appear here.');
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 980;
        return RefreshIndicator(
          onRefresh: onChanged,
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: wide ? 2 : 1,
              mainAxisExtent: 430,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
            ),
            itemCount: items.length,
            itemBuilder: (context, index) => CoachingCourseCard(course: items[index], onChanged: onChanged),
          ),
        );
      },
    );
  }
}

class CoachingCourseCard extends ConsumerWidget {
  const CoachingCourseCard({super.key, required this.course, this.onChanged});
  final Map<String, dynamic> course;
  final Future<void> Function()? onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final free = course['free'] == true;
    final list = course['listPriceInr'] ?? course['priceInr'];
    final payable = course['priceInr'];
    final discount = course['discountAmount'];
    final status = (course['enrollmentStatus'] ?? course['access'] ?? '').toString();
    final action = _actionLabel(course);
    final banner = course['bannerUrl']?.toString() ?? '';
    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0xFFE2E8F0))),
      child: InkWell(
        onTap: () => context.push('/course/${course['id']}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 148,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  banner.isEmpty
                      ? Container(color: const Color(0xFF0F172A), child: const Icon(Icons.menu_book_outlined, color: Colors.white70, size: 48))
                      : Image.network(banner, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: const Color(0xFF0F172A))),
                  Positioned(
                    top: 10,
                    right: 10,
                    child: _badge(free ? 'Free' : 'Paid', free ? const Color(0xFF16A34A) : const Color(0xFF2563EB)),
                  ),
                  if (status.isNotEmpty && status != 'NOT_ENROLLED')
                    Positioned(top: 10, left: 10, child: _badge(_statusLabel(status), const Color(0xFF0F172A))),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(course['title']?.toString() ?? 'Course', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    const SizedBox(height: 4),
                    Text(
                      [course['subjectCode'], course['className'], course['teacherName']].where((item) => (item?.toString() ?? '').isNotEmpty).join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
                    ),
                    const SizedBox(height: 6),
                    Text(course['description']?.toString() ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF475569), height: 1.35)),
                    const Spacer(),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (course['lectureCount'] != null) _chip('${course['lectureCount']} Videos'),
                        if (course['liveClassesPerWeek'] != null) _chip('${course['liveClassesPerWeek']} Live classes/week'),
                        if (course['validityDays'] != null) _chip('${course['validityDays']} days validity'),
                        if (course['durationLabel'] != null) _chip(course['durationLabel'].toString()),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        if (free)
                          const Text('Free', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: Color(0xFF16A34A)))
                        else ...[
                          Text(rupee(payable), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: Color(0xFF0F172A))),
                          if (discount != null && (discount is num ? discount > 0 : true)) ...[
                            const SizedBox(width: 8),
                            Text(rupee(list), style: const TextStyle(decoration: TextDecoration.lineThrough, color: Color(0xFF94A3B8))),
                          ],
                        ],
                        const Spacer(),
                        FilledButton(
                          onPressed: () async {
                            if (action == 'View Details' || action == 'Continue Learning') {
                              context.push('/course/${course['id']}');
                              return;
                            }
                            final changed = await startCoachingCheckout(context, ref, course);
                            if (changed == true) await onChanged?.call();
                          },
                          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0F172A), visualDensity: VisualDensity.compact),
                          child: Text(action),
                        ),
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

  static Widget _chip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
    );
  }

  static Widget _badge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 11)),
    );
  }

  static String _actionLabel(Map<String, dynamic> course) {
    final status = (course['enrollmentStatus'] ?? '').toString();
    final access = (course['access'] ?? '').toString();
    if (status == 'PENDING_VERIFICATION' || status == 'PENDING_PAYMENT') return 'View Details';
    if (access == 'ENDED' || status == 'EXPIRED') return 'Renew Course';
    if (access == 'ACTIVE' || access == 'NOT_STARTED' || course['enrolled'] == true) return 'Continue Learning';
    if (course['free'] == true) return 'Enroll Now';
    return 'Enroll Now';
  }

  static String _statusLabel(String status) {
    return switch (status) {
      'ACTIVE' => 'Active',
      'PENDING_VERIFICATION' => 'Pending verification',
      'PENDING_PAYMENT' => 'Pending payment',
      'EXPIRED' || 'ENDED' => 'Expired',
      'CANCELLED' => 'Cancelled',
      'REFUNDED' => 'Refunded',
      _ => status.replaceAll('_', ' '),
    };
  }
}

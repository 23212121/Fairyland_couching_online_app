import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../format.dart';
import '../../session.dart';
import '../../widgets/sidebar_brand_header.dart';
import '../../widgets/sidebar_nav_tile.dart';
import '../school/school_theme.dart';

class SchoolStudentNav extends ConsumerWidget {
  const SchoolStudentNav({super.key, this.pinnedRail = false, this.collapsed = false});

  final bool pinnedRail;
  final bool collapsed;

  static String titleFor(String path) {
    for (final item in items) {
      final selected = item.path == '/school/student'
          ? path == item.path
          : path == item.path || path.startsWith('${item.path}/');
      if (selected) return item.label;
    }
    return 'Student Portal';
  }

  static const items = <_NavItem>[
    _NavItem('Dashboard', Icons.dashboard_outlined, '/school/student'),
    _NavItem('My Calendar', Icons.calendar_month_outlined, '/school/student/calendar'),
    _NavItem('Timetable', Icons.schedule_outlined, '/school/student/timetable'),
    _NavItem('My Activities', Icons.timeline_outlined, '/school/student/activities'),
    _NavItem('Notifications', Icons.notifications_none_outlined, '/school/student/notifications'),
    _NavItem('Attendance', Icons.event_available_outlined, '/school/student/attendance'),
    _NavItem('Subjects & Learning', Icons.menu_book_outlined, '/school/student/subjects'),
    _NavItem('Homework & Assignments', Icons.assignment_outlined, '/school/student/homework'),
    _NavItem('Examinations & Results', Icons.fact_check_outlined, '/school/student/exams'),
    _NavItem('Achievements', Icons.emoji_events_outlined, '/school/student/achievements'),
    _NavItem('School Events', Icons.celebration_outlined, '/school/student/events'),
    _NavItem('Fees & Payments', Icons.payments_outlined, '/school/student/fees'),
    _NavItem('Messages', Icons.chat_bubble_outline, '/school/student/messages'),
    _NavItem('My Profile', Icons.person_outline, '/school/student/profile'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final location = GoRouterState.of(context).uri.path;
    return ColoredBox(
      color: SchoolTheme.sideBg,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SidebarBrandHeader(
              collapsed: collapsed,
              onTap: () {
                if (!pinnedRail) Navigator.maybePop(context);
                context.go('/school/student');
              },
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(8, 12, 8, 24),
                children: [
                  if (!collapsed) ...[
                    const Padding(
                      padding: EdgeInsets.fromLTRB(8, 2, 8, 16),
                      child: Text('Student Portal', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                    ),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(14)),
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: Colors.white,
                            foregroundColor: SchoolTheme.header,
                            child: Text((session.fullName ?? 'S').substring(0, 1).toUpperCase()),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(session.fullName ?? 'Student', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                                Text(roleLabel(session.role), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(8, 0, 8, 8),
                      child: Text('MAIN MENU', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
                    ),
                  ],
                  for (final item in items)
                    SidebarNavTile(
                      icon: item.icon,
                      label: item.label,
                      iconOnly: collapsed,
                      selected: item.path == '/school/student'
                          ? location == '/school/student'
                          : location == item.path || location.startsWith('${item.path}/'),
                      onTap: () {
                        if (!pinnedRail) Navigator.maybePop(context);
                        context.go(item.path);
                      },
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

class _NavItem {
  const _NavItem(this.label, this.icon, this.path);
  final String label;
  final IconData icon;
  final String path;
}

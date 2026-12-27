import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class CoachingAdminMenuEntry {
  const CoachingAdminMenuEntry({
    required this.title,
    required this.subtitle,
    required this.route,
    this.icon,
  });

  final String title;
  final String subtitle;
  final String route;
  final IconData? icon;
}

const coachingAdminMenuEntries = <CoachingAdminMenuEntry>[
  CoachingAdminMenuEntry(
    title: 'Dashboard',
    subtitle: 'Batch, student, teacher and course statistics',
    route: '/home',
    icon: Icons.dashboard_outlined,
  ),
  CoachingAdminMenuEntry(
    title: 'Batch Management',
    subtitle: 'Create batches and manage all batch activities',
    route: '/coaching/batches',
    icon: Icons.layers_outlined,
  ),
  CoachingAdminMenuEntry(
    title: 'Subject Management',
    subtitle: 'Create and manage subjects and topics (chapters)',
    route: '/coaching/subjects',
    icon: Icons.menu_book_outlined,
  ),
  CoachingAdminMenuEntry(
    title: 'Content Library',
    subtitle: 'Centralized video, PDF and study material by batch',
    route: '/coaching/content-library',
    icon: Icons.video_library_outlined,
  ),
  CoachingAdminMenuEntry(
    title: 'All courses',
    subtitle: 'Every course — chapters, videos, teachers and student counts',
    route: '/coaching/courses',
    icon: Icons.library_books_outlined,
  ),
  CoachingAdminMenuEntry(
    title: 'Teacher Management',
    subtitle: 'Teacher profiles and subject assignments',
    route: '/coaching/teachers',
    icon: Icons.groups_outlined,
  ),
  CoachingAdminMenuEntry(
    title: 'Student Management',
    subtitle: 'Student profiles and batch enrollment',
    route: '/coaching/students',
    icon: Icons.school_outlined,
  ),
  CoachingAdminMenuEntry(
    title: 'Account access',
    subtitle: 'Activate or deactivate student and teacher accounts',
    route: '/admin/user-access',
    icon: Icons.toggle_on_outlined,
  ),
  CoachingAdminMenuEntry(
    title: 'Check User status',
    subtitle: 'See active and inactive teachers and students',
    route: '/admin/user-status',
    icon: Icons.fact_check_outlined,
  ),
  CoachingAdminMenuEntry(
    title: 'Batch Assignments',
    subtitle: 'Manage teachers, students and subjects together',
    route: '/coaching/batches',
    icon: Icons.assignment_ind_outlined,
  ),
  CoachingAdminMenuEntry(
    title: 'Live Classes',
    subtitle: 'Schedule and manage online classes',
    route: '/admin/schedule-class',
    icon: Icons.videocam_outlined,
  ),
  CoachingAdminMenuEntry(
    title: 'All Assignments',
    subtitle: 'View all assignments',
    route: '/coaching/assignments',
    icon: Icons.assignment_outlined,
  ),
  CoachingAdminMenuEntry(
    title: 'Create Assignment',
    subtitle: 'Create and assign to batch, subject and teacher',
    route: '/coaching/assignments/new',
    icon: Icons.note_add_outlined,
  ),
  CoachingAdminMenuEntry(
    title: 'Submissions',
    subtitle: 'Check student submission status',
    route: '/coaching/assignments?view=submissions',
    icon: Icons.inbox_outlined,
  ),
  CoachingAdminMenuEntry(
    title: 'Results',
    subtitle: 'View marks and teacher feedback',
    route: '/coaching/assignments?view=results',
    icon: Icons.grading_outlined,
  ),
  CoachingAdminMenuEntry(
    title: 'Tests & Assignments',
    subtitle: 'Create tests and assign to batches or subjects',
    route: '/tests',
    icon: Icons.fact_check_outlined,
  ),
  CoachingAdminMenuEntry(
    title: 'Fees & Payments',
    subtitle: 'Course fees, payments and purchase history',
    route: '/payments',
    icon: Icons.account_balance_wallet_outlined,
  ),
  CoachingAdminMenuEntry(
    title: 'HRM',
    subtitle: 'Attendance, leave, performance and staff inbox',
    route: '/hrm/attendance',
    icon: Icons.badge_outlined,
  ),
  CoachingAdminMenuEntry(
    title: 'HRM admin',
    subtitle: 'Policies, approvals, holidays and announcements',
    route: '/hrm/manage',
    icon: Icons.admin_panel_settings_outlined,
  ),
];

class CoachingAdminMenuList extends StatelessWidget {
  const CoachingAdminMenuList({super.key, this.header = true});

  final bool header;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          if (header)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Row(
                children: [
                  Icon(Icons.school_outlined, color: Theme.of(context).colorScheme.primary, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Online Coaching Management',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
          for (var i = 0; i < coachingAdminMenuEntries.length; i++) ...[
            CoachingAdminMenuTile(entry: coachingAdminMenuEntries[i]),
            if (i < coachingAdminMenuEntries.length - 1) const Divider(height: 1, indent: 56),
          ],
        ],
      ),
    );
  }
}

class CoachingAdminMenuTile extends StatelessWidget {
  const CoachingAdminMenuTile({super.key, required this.entry});

  final CoachingAdminMenuEntry entry;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      leading: entry.icon == null
          ? null
          : Icon(entry.icon, color: const Color(0xFF2563EB)),
      title: Text(entry.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(entry.subtitle, style: const TextStyle(color: Color(0xFF64748B), fontSize: 13)),
      ),
      trailing: const Icon(Icons.chevron_right, color: Color(0xFF94A3B8)),
      onTap: () => context.go(entry.route),
    );
  }
}
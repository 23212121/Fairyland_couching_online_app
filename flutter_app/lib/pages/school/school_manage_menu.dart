import 'package:flutter/material.dart';

import 'school_theme.dart';

/// Single source for School manage drawer + in-app sidebar (FAIRYLAND menu and management shell).
class SchoolManageMenuItem {
  const SchoolManageMenuItem(this.icon, this.label, this.route);

  final IconData icon;
  final String label;
  final String route;
}

abstract final class SchoolManageMenu {
  static const prefix = SchoolTheme.managePrefix;

  static const defaultRoute = '$prefix/dashboard';

  static const items = <SchoolManageMenuItem>[
    SchoolManageMenuItem(Icons.dashboard_outlined, 'Dashboard', defaultRoute),
    SchoolManageMenuItem(Icons.groups_outlined, 'Students', '$prefix/students'),
    SchoolManageMenuItem(Icons.groups_3_outlined, 'Batches', '$prefix/batches'),
    SchoolManageMenuItem(Icons.badge_outlined, 'Teachers', '$prefix/teachers'),
    SchoolManageMenuItem(Icons.fact_check_outlined, 'Attendance', '$prefix/attendance'),
    SchoolManageMenuItem(Icons.insights_outlined, 'Performance', '$prefix/performance'),
    SchoolManageMenuItem(Icons.event_busy_outlined, 'Leave', '$prefix/leave'),
    SchoolManageMenuItem(Icons.login, 'Clock in', '$prefix/clock-in'),
    SchoolManageMenuItem(Icons.location_on_outlined, 'Clock location', '$prefix/clock-location'),
    SchoolManageMenuItem(Icons.payments_outlined, 'Fees & payments', '$prefix/finance'),
    SchoolManageMenuItem(Icons.class_outlined, 'Classes', '$prefix/classes/dashboard'),
    SchoolManageMenuItem(Icons.assignment_ind_outlined, 'Teacher assignment', '$prefix/classes/assignments'),
    SchoolManageMenuItem(Icons.event_available_outlined, 'Available classes', '$prefix/classes/available'),
    SchoolManageMenuItem(Icons.insights_outlined, 'Class performance', '$prefix/classes/performance'),
    SchoolManageMenuItem(Icons.play_circle_outline, 'Videos', '/menu/videos'),
    SchoolManageMenuItem(Icons.cloud_upload_outlined, 'Upload video', '/menu/upload-video'),
    SchoolManageMenuItem(Icons.quiz_outlined, 'Tests', '/tests'),
    SchoolManageMenuItem(Icons.menu_book_outlined, 'Homework', '$prefix/homework'),
    SchoolManageMenuItem(Icons.event_outlined, 'Events', '$prefix/events'),
    SchoolManageMenuItem(Icons.assignment_outlined, 'Examinations', '$prefix/exams'),
    SchoolManageMenuItem(Icons.person_add_alt_1_outlined, 'Admissions', '$prefix/admissions'),
    SchoolManageMenuItem(Icons.how_to_reg_outlined, 'New admission', '$prefix/admission'),
    SchoolManageMenuItem(Icons.manage_accounts_outlined, 'Student records', '$prefix/records/student'),
    SchoolManageMenuItem(Icons.person_outline, 'Teacher profiles', '$prefix/records/teacher'),
    SchoolManageMenuItem(Icons.person_add_alt_1_outlined, 'Teacher onboard', '$prefix/onboard'),
    SchoolManageMenuItem(Icons.assessment_outlined, 'Reports & modules', '$prefix/modules'),
    SchoolManageMenuItem(Icons.notifications_outlined, 'Notifications', '$prefix/notifications'),
    SchoolManageMenuItem(Icons.settings_outlined, 'Settings', '$prefix/settings'),
    SchoolManageMenuItem(Icons.account_tree_outlined, 'Navigation menus', '$prefix/navigation-menus'),
    SchoolManageMenuItem(Icons.rule_outlined, 'Menu rights', '$prefix/rights'),
  ];

  static const _teacherLabels = {
    'Dashboard',
    'Students',
    'Attendance',
    'Performance',
    'Leave',
    'Clock in',
    'Classes',
    'Available classes',
    'Class performance',
    'Videos',
    'Upload video',
    'Tests',
    'Homework',
    'Events',
    'Notifications',
  };

  static List<SchoolManageMenuItem> visibleItems({required bool admin}) {
    if (admin) return items;
    return items.where((item) => _teacherLabels.contains(item.label)).toList();
  }
}

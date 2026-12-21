import 'package:flutter/material.dart';

import '../school_theme.dart';

class ClassesMenuItem {
  const ClassesMenuItem(this.label, this.route, this.icon);

  final String label;
  final String route;
  final IconData icon;
}

abstract final class ClassesMenu {
  static const prefix = '${SchoolTheme.managePrefix}/classes';

  static bool isClassesPath(String path) => path == prefix || path.startsWith('$prefix/');

  static const items = <ClassesMenuItem>[
    ClassesMenuItem('Dashboard', '$prefix/dashboard', Icons.dashboard_outlined),
    ClassesMenuItem('Manage classes', '$prefix/manage', Icons.view_list_outlined),
    ClassesMenuItem('Batches', '${SchoolTheme.managePrefix}/batches', Icons.groups_3_outlined),
    ClassesMenuItem('Sections', '$prefix/sections', Icons.grid_view_outlined),
    ClassesMenuItem('Subjects', '$prefix/subjects', Icons.menu_book_outlined),
    ClassesMenuItem('Students', '$prefix/students', Icons.groups_outlined),
    ClassesMenuItem('Teachers', '$prefix/teachers', Icons.badge_outlined),
    ClassesMenuItem('Assignments', '$prefix/assignments', Icons.assignment_ind_outlined),
    ClassesMenuItem('Available classes', '$prefix/available', Icons.event_available_outlined),
    ClassesMenuItem('Class performance', '$prefix/performance', Icons.insights_outlined),
    ClassesMenuItem('Timetable', '$prefix/timetable', Icons.calendar_view_week_outlined),
    ClassesMenuItem('Reports', '$prefix/reports', Icons.assessment_outlined),
  ];

  static List<ClassesMenuItem> visibleItems({required bool admin}) {
    if (admin) return items;
    return items
        .where((item) => item.label != 'Teachers' && item.label != 'Reports' && item.label != 'Assignments')
        .toList();
  }
}

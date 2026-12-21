import 'package:flutter/material.dart';

import '../../theme/student_coach_theme.dart';

typedef SubjectVisual = ({IconData icon, Color fg, Color bg});

SubjectVisual subjectVisualFor(String title) {
  final s = title.toLowerCase();
  if (s.contains('math')) {
    return (icon: Icons.calculate_outlined, fg: const Color(0xFF6366F1), bg: const Color(0xFFEEF2FF));
  }
  if (s.contains('sci') || s.contains('phys') || s.contains('chem') || s.contains('bio')) {
    return (icon: Icons.science_outlined, fg: const Color(0xFF059669), bg: const Color(0xFFD1FAE5));
  }
  if (s.contains('english') || s.contains('lang')) {
    return (icon: Icons.menu_book_outlined, fg: const Color(0xFFEA580C), bg: const Color(0xFFFFEDD5));
  }
  if (s.contains('social') || s.contains('hist') || s.contains('geo')) {
    return (icon: Icons.public_outlined, fg: const Color(0xFF2563EB), bg: const Color(0xFFDBEAFE));
  }
  return (icon: Icons.school_outlined, fg: StudentCoachColors.header, bg: const Color(0xFFEEF2FF));
}

String courseGradeLabel(Map<String, dynamic> course) {
  final tag = course['gradeLabel']?.toString();
  if (tag != null && tag.isNotEmpty) return tag;
  final title = course['title']?.toString() ?? '';
  final match = RegExp(r'class\s*\d+', caseSensitive: false).firstMatch(title);
  if (match != null) return match.group(0)!;
  return course['access']?.toString() ?? 'Enrolled';
}

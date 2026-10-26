import 'package:flutter/material.dart';
import '../../session.dart';
import 'school_theme.dart';

class SchoolDashboardHeader extends StatelessWidget {
  const SchoolDashboardHeader({
    super.key,
    required this.session,
    required this.schoolName,
    required this.academicYear,
    required this.selectedDate,
    required this.onPickDate,
    required this.onYearChanged,
    this.onProfile,
  });

  final Session session;
  final String schoolName;
  final String academicYear;
  final DateTime selectedDate;
  final VoidCallback onPickDate;
  final ValueChanged<String?> onYearChanged;
  final VoidCallback? onProfile;

  @override
  Widget build(BuildContext context) {
    final name = session.fullName?.split(' ').first ?? 'Admin';
    final role = session.role == 'TEACHER' ? 'Teacher' : 'Admin';
    final dateLabel = '${selectedDate.day}/${selectedDate.month}/${selectedDate.year}';
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
        boxShadow: const [BoxShadow(color: Color(0x0D000000), blurRadius: 8, offset: Offset(0, 2))],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 900;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(schoolName, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: SchoolTheme.teal, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 4),
                        Text('Welcome Back, $name', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold, color: SchoolTheme.navy)),
                        Text('$role · $dateLabel', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: const Color(0xFF5C6670))),
                      ],
                    ),
                  ),
                  if (!compact) ...[
                    _yearDropdown(),
                    const SizedBox(width: 8),
                    IconButton(onPressed: onPickDate, icon: const Icon(Icons.calendar_today_outlined), tooltip: 'Select date'),
                    IconButton(onPressed: () {}, icon: Badge(label: const Text('3'), child: const Icon(Icons.notifications_outlined))),
                    IconButton(onPressed: onProfile, icon: const Icon(Icons.account_circle_outlined)),
                  ],
                ],
              ),
              if (compact) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _yearDropdown(),
                    OutlinedButton.icon(onPressed: onPickDate, icon: const Icon(Icons.calendar_today_outlined, size: 18), label: const Text('Date')),
                    IconButton(onPressed: () {}, icon: Badge(label: const Text('3'), child: const Icon(Icons.notifications_outlined))),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _yearDropdown() {
    final years = {
      academicYear,
      _shiftYear(academicYear, -1),
      _shiftYear(academicYear, 1),
    }.toList();
    final selected = years.contains(academicYear) ? academicYear : years.first;
    return DropdownButtonHideUnderline(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(8)),
        child: DropdownButton<String>(
          value: selected,
          items: [for (final y in years) DropdownMenuItem(value: y, child: Text('AY $y'))],
          onChanged: onYearChanged,
        ),
      ),
    );
  }

  static String _shiftYear(String year, int delta) {
    final start = int.tryParse(year.split('-').first) ?? DateTime.now().year;
    final next = start + delta;
    return '$next-${(next + 1).toString().substring(2)}';
  }
}

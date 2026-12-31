import 'package:flutter/material.dart';

import '../../theme/student_coach_theme.dart';
import '../../widgets/live_now_dot.dart';

class StudentCourseStatusTiles extends StatelessWidget {
  const StudentCourseStatusTiles({
    super.key,
    required this.liveClassValue,
    required this.liveClassLabel,
    required this.assignmentValue,
    required this.testValue,
    required this.coursePercent,
    required this.onLiveClasses,
    required this.onAssignments,
    required this.onTests,
    required this.onCoursePercent,
    this.liveNow = false,
  });

  final String liveClassValue;
  final String liveClassLabel;
  final bool liveNow;
  final String assignmentValue;
  final String testValue;
  final int coursePercent;
  final VoidCallback onLiveClasses;
  final VoidCallback onAssignments;
  final VoidCallback onTests;
  final VoidCallback onCoursePercent;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: CoachLayout.statColumns(context),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: CoachLayout.statAspect(context) * 0.9,
      children: [
        _StatusTile(
          icon: Icons.videocam_outlined,
          iconBg: StudentCoachColors.join,
          value: liveClassValue,
          label: liveClassLabel,
          onTap: onLiveClasses,
          liveNow: liveNow,
        ),
        _StatusTile(
          icon: Icons.assignment_outlined,
          iconBg: StudentCoachColors.courseBlue,
          value: assignmentValue,
          label: 'Assignments',
          onTap: onAssignments,
        ),
        _StatusTile(
          icon: Icons.insights_outlined,
          iconBg: StudentCoachColors.statTests,
          value: testValue,
          label: 'Tests',
          onTap: onTests,
        ),
        _StatusTile(
          icon: Icons.percent_outlined,
          iconBg: StudentCoachColors.statLive,
          value: '$coursePercent%',
          label: 'Course progress',
          progress: coursePercent / 100,
          onTap: onCoursePercent,
        ),
      ],
    );
  }
}

class _StatusTile extends StatelessWidget {
  const _StatusTile({
    required this.icon,
    required this.iconBg,
    required this.value,
    required this.label,
    required this.onTap,
    this.progress,
    this.liveNow = false,
  });

  final IconData icon;
  final Color iconBg;
  final String value;
  final String label;
  final VoidCallback onTap;
  final double? progress;
  final bool liveNow;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [StudentCoachColors.cardShadow],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.white,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(color: iconBg.withValues(alpha: 0.15), shape: BoxShape.circle),
                      child: Icon(icon, color: liveNow ? const Color(0xFFDC2626) : iconBg, size: 22),
                    ),
                    if (liveNow)
                      const Positioned(
                        right: -2,
                        top: -2,
                        child: LiveNowDot(size: 10),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                FittedBox(
                  child: Text(
                    value,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF1E293B),
                        ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(color: const Color(0xFF64748B), height: 1.2),
                ),
                if (progress != null) ...[
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: progress!.clamp(0, 1),
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(8),
                    backgroundColor: const Color(0xFFE2E8F0),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

int averageCoursePercent(List<Map<String, dynamic>> courses) {
  if (courses.isEmpty) return 0;
  final total = courses.fold<int>(0, (sum, course) => sum + ((course['progressPercent'] as num?)?.toInt() ?? 0));
  return (total / courses.length).round();
}

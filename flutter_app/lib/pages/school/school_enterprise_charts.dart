import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../format.dart';
import 'school_theme.dart';

class DonutSegmentData {
  DonutSegmentData({
    required this.label,
    required this.count,
    required this.percent,
    required this.color,
    this.onTap,
  });

  final String label;
  final int count;
  final int percent;
  final Color color;
  final VoidCallback? onTap;
}

class EnterpriseDonutCard extends StatelessWidget {
  const EnterpriseDonutCard({
    super.key,
    required this.title,
    required this.centerValue,
    required this.centerLabel,
    required this.segments,
    this.headerTrailing,
  });

  final String title;
  final String centerValue;
  final String centerLabel;
  final List<DonutSegmentData> segments;
  final Widget? headerTrailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: const [SchoolTheme.cardShadow],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: SchoolTheme.navy)),
              ),
              if (headerTrailing != null) headerTrailing!,
            ],
          ),
          const SizedBox(height: 12),
          Center(
            child: SizedBox(
              height: 200,
              width: 200,
              child: _InteractiveDonut(
                segments: segments,
                centerChild: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(centerValue, style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold, color: SchoolTheme.navy)),
                    Text(centerLabel, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: const Color(0xFF5C6670))),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          for (final segment in segments)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: InkWell(
                onTap: segment.onTap,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                  child: Row(
                    children: [
                      Container(width: 10, height: 10, decoration: BoxDecoration(color: segment.color, shape: BoxShape.circle)),
                      const SizedBox(width: 8),
                      Expanded(child: Text('${segment.percent}% ${segment.label}', style: const TextStyle(fontWeight: FontWeight.w500))),
                      Text('${segment.count}', style: const TextStyle(fontWeight: FontWeight.w600, color: SchoolTheme.navy)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _EnterpriseDonutPainter extends CustomPainter {
  _EnterpriseDonutPainter({required this.segments});

  final List<DonutSegmentData> segments;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;
    const stroke = 22.0;
    final ring = Rect.fromCircle(center: center, radius: radius - stroke / 2);
    final track = Paint()
      ..color = const Color(0xFFE2E8F0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawArc(ring, 0, 2 * math.pi, false, track);
    var start = -math.pi / 2;
    final total = segments.fold<int>(0, (sum, s) => sum + s.percent);
    if (total <= 0) return;
    for (final segment in segments) {
      if (segment.percent <= 0) continue;
      final sweep = (segment.percent / total) * 2 * math.pi;
      final paint = Paint()
        ..color = segment.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(ring, start, sweep, false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _EnterpriseDonutPainter oldDelegate) => oldDelegate.segments != segments;
}

class _InteractiveDonut extends StatelessWidget {
  const _InteractiveDonut({required this.segments, required this.centerChild});

  final List<DonutSegmentData> segments;
  final Widget centerChild;

  static const _stroke = 22.0;

  DonutSegmentData? _segmentAt(Offset local, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;
    final dx = local.dx - center.dx;
    final dy = local.dy - center.dy;
    final dist = math.sqrt(dx * dx + dy * dy);
    final inner = radius - _stroke - 4;
    final outer = radius + 4;
    if (dist < inner || dist > outer) return null;

    var angle = math.atan2(dy, dx) + math.pi / 2;
    if (angle < 0) angle += 2 * math.pi;
    final fraction = angle / (2 * math.pi);

    final total = segments.fold<int>(0, (sum, s) => sum + s.percent);
    if (total <= 0) return null;
    final target = fraction * total;
    var cumulative = 0;
    for (final segment in segments) {
      if (segment.percent <= 0) continue;
      cumulative += segment.percent;
      if (target <= cumulative) return segment;
    }
    return segments.isNotEmpty ? segments.last : null;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth.isFinite && constraints.maxWidth > 0 ? constraints.maxWidth : 200.0;
        final h = constraints.maxHeight.isFinite && constraints.maxHeight > 0 ? constraints.maxHeight : 200.0;
        final size = Size(w, h);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) {
            final hit = _segmentAt(details.localPosition, size);
            hit?.onTap?.call();
          },
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: size,
                painter: _EnterpriseDonutPainter(segments: segments),
              ),
              centerChild,
            ],
          ),
        );
      },
    );
  }
}

class DashboardStatCard extends StatelessWidget {
  const DashboardStatCard({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.subtitle,
    this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? subtitle;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final accent = color ?? SchoolTheme.teal;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: const [SchoolTheme.cardShadow],
        gradient: LinearGradient(colors: [accent.withValues(alpha: 0.06), Colors.white], begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: accent.withValues(alpha: 0.15),
            child: Icon(icon, color: accent, size: 22),
          ),
          const SizedBox(height: 10),
          Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: const Color(0xFF5C6670))),
          const SizedBox(height: 2),
          Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, color: SchoolTheme.navy)),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(subtitle!, style: TextStyle(fontSize: 12, color: accent, fontWeight: FontWeight.w600)),
          ],
        ],
      ),
    );
  }
}

Map<String, dynamic> attendanceRow(Map<String, dynamic>? data, String key) {
  final row = Map<String, dynamic>.from(data?[key] as Map? ?? {});
  if (row.isEmpty && key == 'studentAttendance') {
    return Map<String, dynamic>.from(data?['attendance'] as Map? ?? {});
  }
  return row;
}

EnterpriseDonutCard teacherAttendanceChart(
  BuildContext context,
  Map<String, dynamic>? data, {
  VoidCallback? onDateTap,
  void Function(String status)? onSegment,
}) {
  final row = attendanceRow(data, 'teacherAttendance');
  final counts = Map<String, dynamic>.from(data?['counts'] as Map? ?? {});
  final enrolled = (row['enrolledStudents'] as num?)?.toInt() ?? (counts['teachers'] as num?)?.toInt() ?? 0;
  VoidCallback? tap(String status) => onSegment != null ? () => onSegment(status) : null;
  return EnterpriseDonutCard(
    title: 'Teacher Attendance',
    centerValue: '$enrolled',
    centerLabel: 'Total Teachers',
    headerTrailing: onDateTap != null ? IconButton(icon: const Icon(Icons.calendar_today_outlined, size: 20), onPressed: onDateTap) : null,
    segments: [
      DonutSegmentData(
        label: 'Present',
        count: (row['presentCount'] as num?)?.toInt() ?? 0,
        percent: (row['presentPercent'] as num?)?.toInt() ?? 0,
        color: SchoolTheme.presentGreen,
        onTap: tap('present'),
      ),
      DonutSegmentData(
        label: 'On Leave',
        count: (row['leaveCount'] as num?)?.toInt() ?? (row['lateCount'] as num?)?.toInt() ?? 0,
        percent: (row['leavePercent'] as num?)?.toInt() ?? (row['latePercent'] as num?)?.toInt() ?? 0,
        color: SchoolTheme.leaveOrange,
        onTap: tap('leave'),
      ),
      DonutSegmentData(
        label: 'Absent',
        count: (row['absentCount'] as num?)?.toInt() ?? 0,
        percent: (row['absentPercent'] as num?)?.toInt() ?? 0,
        color: SchoolTheme.absentRed,
        onTap: tap('absent'),
      ),
      DonutSegmentData(
        label: 'Pending',
        count: (row['pendingCount'] as num?)?.toInt() ?? 0,
        percent: (row['pendingPercent'] as num?)?.toInt() ?? 0,
        color: SchoolTheme.pendingGray,
        onTap: tap('pending'),
      ),
    ],
  );
}

EnterpriseDonutCard studentAttendanceChart(
  BuildContext context,
  Map<String, dynamic>? data, {
  VoidCallback? onClassFilter,
  VoidCallback? onDateTap,
  void Function(String status)? onSegment,
}) {
  final row = attendanceRow(data, 'studentAttendance');
  final counts = Map<String, dynamic>.from(data?['counts'] as Map? ?? {});
  final enrolled = (row['enrolledStudents'] as num?)?.toInt() ?? (counts['students'] as num?)?.toInt() ?? 0;
  VoidCallback? tap(String status) => onSegment != null ? () => onSegment(status) : null;
  return EnterpriseDonutCard(
    title: 'Student Attendance',
    centerValue: '$enrolled',
    centerLabel: 'Total Students',
    headerTrailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onClassFilter != null)
          IconButton(icon: const Icon(Icons.class_outlined, size: 20), tooltip: 'Class filter', onPressed: onClassFilter),
        if (onDateTap != null) IconButton(icon: const Icon(Icons.calendar_today_outlined, size: 20), onPressed: onDateTap),
      ],
    ),
    segments: [
      DonutSegmentData(
        label: 'Present',
        count: (row['presentCount'] as num?)?.toInt() ?? 0,
        percent: (row['presentPercent'] as num?)?.toInt() ?? 0,
        color: SchoolTheme.emerald,
        onTap: tap('present'),
      ),
      DonutSegmentData(
        label: 'Absent',
        count: (row['absentCount'] as num?)?.toInt() ?? 0,
        percent: (row['absentPercent'] as num?)?.toInt() ?? 0,
        color: SchoolTheme.coral,
        onTap: tap('absent'),
      ),
      DonutSegmentData(
        label: 'On Leave',
        count: (row['leaveCount'] as num?)?.toInt() ?? (row['lateCount'] as num?)?.toInt() ?? 0,
        percent: (row['leavePercent'] as num?)?.toInt() ?? (row['latePercent'] as num?)?.toInt() ?? 0,
        color: SchoolTheme.amber,
        onTap: tap('leave'),
      ),
      DonutSegmentData(
        label: 'Pending',
        count: (row['pendingCount'] as num?)?.toInt() ?? 0,
        percent: (row['pendingPercent'] as num?)?.toInt() ?? 0,
        color: SchoolTheme.slate,
        onTap: tap('pending'),
      ),
    ],
  );
}

EnterpriseDonutCard feesDonutChart(BuildContext context, Map<String, dynamic>? data, {void Function(String status)? onSegment}) {
  VoidCallback? tap(String status) => onSegment != null ? () => onSegment(status) : null;
  final row = Map<String, dynamic>.from(data?['fees'] as Map? ?? {});
  final accounts = (row['totalFeeAccounts'] as num?)?.toInt() ?? ((row['fullPaidStudents'] as num?)?.toInt() ?? 0) + ((row['partialPaidStudents'] as num?)?.toInt() ?? 0) + ((row['pendingStudents'] as num?)?.toInt() ?? 0);
  return EnterpriseDonutCard(
    title: 'Fees Collection',
    centerValue: '$accounts',
    centerLabel: 'Fee Accounts',
    segments: [
      DonutSegmentData(
        label: 'Fully Paid',
        count: (row['fullPaidStudents'] as num?)?.toInt() ?? 0,
        percent: (row['fullPaidPercent'] as num?)?.toInt() ?? 0,
        color: SchoolTheme.presentGreen,
        onTap: tap('full'),
      ),
      DonutSegmentData(
        label: 'Partially Paid',
        count: (row['partialPaidStudents'] as num?)?.toInt() ?? 0,
        percent: (row['partialPaidPercent'] as num?)?.toInt() ?? 0,
        color: SchoolTheme.primaryBlue,
        onTap: tap('partial'),
      ),
      DonutSegmentData(
        label: 'Pending Fees',
        count: (row['pendingStudents'] as num?)?.toInt() ?? 0,
        percent: (row['pendingFeesPercent'] as num?)?.toInt() ?? (row['pendingPercent'] as num?)?.toInt() ?? 0,
        color: SchoolTheme.leaveOrange,
        onTap: tap('pending'),
      ),
      DonutSegmentData(
        label: 'Overdue',
        count: (row['overdueStudents'] as num?)?.toInt() ?? 0,
        percent: (row['overdueFeesPercent'] as num?)?.toInt() ?? 0,
        color: SchoolTheme.absentRed,
        onTap: tap('overdue'),
      ),
    ],
  );
}

Widget feesSummaryStrip(BuildContext context, Map<String, dynamic>? data) {
  final row = Map<String, dynamic>.from(data?['fees'] as Map? ?? {});
  final total = (row['totalFees'] as num?)?.toDouble() ?? 0;
  final collected = (row['paid'] as num?)?.toDouble() ?? 0;
  final outstanding = (row['pending'] as num?)?.toDouble() ?? 0;
  final collectionPct = total > 0 ? (collected / total * 100).round() : 0;
  return Wrap(
    spacing: 10,
    runSpacing: 10,
    children: [
      _miniFeeCard('Total due', money(total), Icons.receipt_long_outlined),
      _miniFeeCard('Collected', money(collected), Icons.savings_outlined),
      _miniFeeCard('Outstanding', money(outstanding), Icons.money_off_csred_outlined),
      _miniFeeCard('Collection', '$collectionPct%', Icons.percent_outlined),
    ],
  );
}

Widget _miniFeeCard(String label, String value, IconData icon) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(color: const Color(0xFFF4F6F8), borderRadius: BorderRadius.circular(8)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: SchoolTheme.teal),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF5C6670))),
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold, color: SchoolTheme.navy)),
      ],
    ),
  );
}

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../format.dart';
import '../../theme/app_theme.dart';
import 'school_theme.dart';

class SchoolDashCard extends StatelessWidget {
  const SchoolDashCard({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [SchoolTheme.cardShadow],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: SchoolTheme.navy)),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}

class SchoolDonut extends StatelessWidget {
  const SchoolDonut({
    super.key,
    required this.segments,
    required this.center,
    this.subtitle,
    this.size = 140,
  });

  final List<SchoolDonutSegment> segments;
  final String center;
  final String? subtitle;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: size,
      width: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size),
            painter: _DonutPainter(segments: segments),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(center, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
              if (subtitle != null) Text(subtitle!, style: Theme.of(context).textTheme.labelSmall),
            ],
          ),
        ],
      ),
    );
  }
}

class SchoolDonutSegment {
  SchoolDonutSegment(this.fraction, this.color);
  final double fraction;
  final Color color;
}

class SchoolLegend extends StatelessWidget {
  const SchoolLegend({super.key, required this.label, required this.color, required this.value});

  final String label;
  final Color color;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w500))),
          if (value.isNotEmpty) Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

Map<String, dynamic> schoolBlock(Map<String, dynamic>? data, String key) =>
    Map<String, dynamic>.from(data?[key] as Map? ?? {});

Map<String, dynamic> studentAttendanceBlock(Map<String, dynamic>? data) {
  final s = schoolBlock(data, 'studentAttendance');
  if (s.isNotEmpty) return s;
  return schoolBlock(data, 'attendance');
}

Widget studentAttendanceCard(
  BuildContext context,
  Map<String, dynamic>? data, {
  VoidCallback? onViewReport,
  bool showLateAsUnmarked = true,
}) {
  return _attendanceCircleCard(
    context,
    title: 'Student Attendance',
    row: studentAttendanceBlock(data),
    leaveLabel: showLateAsUnmarked ? 'Not marked' : 'Leave',
    onAction: onViewReport,
    actionLabel: 'View Report',
  );
}

Widget teacherAttendanceCard(BuildContext context, Map<String, dynamic>? data, {VoidCallback? onManage}) {
  return _attendanceCircleCard(
    context,
    title: 'Teacher Attendance',
    row: schoolBlock(data, 'teacherAttendance'),
    leaveLabel: 'Leave',
    onAction: onManage,
    actionLabel: 'Manage',
  );
}

Widget _attendanceCircleCard(
  BuildContext context, {
  required String title,
  required Map<String, dynamic> row,
  required String leaveLabel,
  VoidCallback? onAction,
  String actionLabel = 'View Report',
}) {
  final present = (row['presentPercent'] as num?)?.toInt() ?? 0;
  final absent = (row['absentPercent'] as num?)?.toInt() ?? 0;
  final leave = (row['latePercent'] as num?)?.toInt() ?? 0;
  return SchoolDashCard(
    title: title,
    child: Column(
      children: [
        SchoolDonut(
          center: '$present%',
          size: 150,
          segments: [
            if (present > 0) SchoolDonutSegment(present / 100, SchoolTheme.teal),
            if (absent > 0) SchoolDonutSegment(absent / 100, SchoolTheme.navy),
            if (leave > 0) SchoolDonutSegment(leave / 100, SchoolTheme.orange),
            if (present == 0 && absent == 0 && leave == 0) SchoolDonutSegment(1, Colors.grey.shade300),
          ],
        ),
        const SizedBox(height: 12),
        SchoolLegend(label: '$present% Present', color: SchoolTheme.teal, value: ''),
        SchoolLegend(label: '$absent% Absent', color: SchoolTheme.navy, value: ''),
        SchoolLegend(label: '$leave% $leaveLabel', color: SchoolTheme.orange, value: ''),
        if (onAction != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(onPressed: onAction, child: Text(actionLabel)),
          ),
      ],
    ),
  );
}

Widget feesCollectionCard(BuildContext context, Map<String, dynamic>? data, {VoidCallback? onManage}) {
  final row = schoolBlock(data, 'fees');
  final total = (row['totalFees'] as num?)?.toDouble() ?? 0;
  final paid = (row['paid'] as num?)?.toDouble() ?? 0;
  final due = (row['pending'] as num?)?.toDouble() ?? (row['overdue'] as num?)?.toDouble() ?? 0;
  final fullAmt = (row['fullPaidAmount'] as num?)?.toDouble() ?? paid;
  final partialAmt = (row['partialPaidAmount'] as num?)?.toDouble() ?? 0;
  final pendingAmt = (row['pendingFeesAmount'] as num?)?.toDouble() ?? due;
  final fullPct = (row['fullPaidPercent'] as num?)?.toInt() ?? (total > 0 ? (fullAmt / total * 100).round() : 0);
  final partialPct = (row['partialPaidPercent'] as num?)?.toInt() ?? (total > 0 ? (partialAmt / total * 100).round() : 0);
  final pendingPct = (row['pendingFeesPercent'] as num?)?.toInt() ?? (total > 0 ? (pendingAmt / total * 100).round() : 0);
  return SchoolDashCard(
    title: 'Fees Collection',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SchoolDonut(
              size: 120,
              center: '$fullPct%',
              subtitle: 'full paid',
              segments: [
                if (fullPct > 0) SchoolDonutSegment(fullPct / 100, SchoolTheme.paidGreen),
                if (partialPct > 0) SchoolDonutSegment(partialPct / 100, SchoolTheme.tealLight),
                if (pendingPct > 0) SchoolDonutSegment(pendingPct / 100, SchoolTheme.orange),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: _feeBox('Total Fees', total, const Color(0xFFECECEC), SchoolTheme.navy, Icons.account_balance_wallet_outlined)),
                      const SizedBox(width: 6),
                      Expanded(child: _feeBox('Paid', paid, SchoolTheme.paidGreen.withValues(alpha: 0.25), SchoolTheme.paidGreen, Icons.check_circle_outline)),
                      const SizedBox(width: 6),
                      Expanded(child: _feeBox('Due', due, SchoolTheme.orange.withValues(alpha: 0.22), SchoolTheme.orange, Icons.pending_outlined)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _feeBox('Full paid', fullAmt, SchoolTheme.paidGreen.withValues(alpha: 0.12), SchoolTheme.paidGreen, Icons.payments_outlined),
                  const SizedBox(height: 6),
                  _feeBox('Partial paid', partialAmt, SchoolTheme.tealLight.withValues(alpha: 0.2), SchoolTheme.teal, Icons.payment_outlined),
                  const SizedBox(height: 6),
                  _feeBox('Pending fees', pendingAmt, SchoolTheme.orange.withValues(alpha: 0.15), SchoolTheme.orange, Icons.warning_amber_outlined),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Text('Payment Status', style: TextStyle(fontWeight: FontWeight.w600, color: SchoolTheme.navy)),
        const SizedBox(height: 8),
        _statusBar('Full paid', fullPct / 100, SchoolTheme.paidGreen),
        const SizedBox(height: 6),
        _statusBar('Partial', partialPct / 100, SchoolTheme.teal),
        const SizedBox(height: 6),
        _statusBar('Pending', pendingPct / 100, SchoolTheme.orange),
        if (onManage != null)
          Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: onManage, child: const Text('Manage fees'))),
      ],
    ),
  );
}

Widget examResultsCard(BuildContext context, Map<String, dynamic>? data, {VoidCallback? onManage}) {
  final row = schoolBlock(data, 'exams');
  final avg = (row['averageScorePercent'] as num?)?.toInt() ?? 0;
  final pass = (row['passRatePercent'] as num?)?.toInt() ?? 0;
  final failed = (row['failedPercent'] as num?)?.toInt() ?? 0;
  final bars = (row['recentExams'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  return SchoolDashCard(
    title: 'Exam Results',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _examStat(context, Icons.bar_chart, 'Average Score', '$avg%'),
            _examStat(context, Icons.check_circle_outline, 'Pass Rate', '$pass%'),
            _examStat(context, Icons.cancel_outlined, 'Failed', '$failed%', color: Colors.red.shade700),
          ],
        ),
        const SizedBox(height: 16),
        const Text('Recent Exams', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        SizedBox(
          height: 140,
          child: bars.isEmpty
              ? const Center(child: Text('No exam data yet'))
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: const [
                        Text('100', style: TextStyle(fontSize: 10, color: Color(0xFF5C6670))),
                        Text('50', style: TextStyle(fontSize: 10, color: Color(0xFF5C6670))),
                        Text('0', style: TextStyle(fontSize: 10, color: Color(0xFF5C6670))),
                      ],
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final bar in bars)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        _bar((bar['barOne'] as num?)?.toDouble() ?? 0, SchoolTheme.teal),
                                        const SizedBox(width: 2),
                                        _bar((bar['barTwo'] as num?)?.toDouble() ?? 0, SchoolTheme.tealLight),
                                        const SizedBox(width: 2),
                                        _bar((bar['barThree'] as num?)?.toDouble() ?? 0, SchoolTheme.orange),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(bar['subject']?.toString() ?? '', style: Theme.of(context).textTheme.labelSmall, overflow: TextOverflow.ellipsis),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
        if (onManage != null)
          Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: onManage, child: const Text('Manage exams'))),
      ],
    ),
  );
}

Widget classTimetableCard(BuildContext context, Map<String, dynamic>? data) {
  final rows = (data?['timetable'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  return SchoolDashCard(
    title: 'Class Timetable',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => context.go('${SchoolTheme.managePrefix}/classes/timetable'),
            child: const Text('Manage timetable'),
          ),
        ),
        AppTableScroll(
      child: DataTable(
        headingRowColor: WidgetStateProperty.all(SchoolTheme.teal.withValues(alpha: 0.12)),
        columns: const [
          DataColumn(label: Text('Time')),
          DataColumn(label: Text('Monday')),
          DataColumn(label: Text('Tuesday')),
          DataColumn(label: Text('Wednesday')),
          DataColumn(label: Text('Thursday')),
          DataColumn(label: Text('Friday')),
        ],
        rows: [
          for (final row in rows)
            DataRow(
              color: (row['lunchBreak'] == true) ? WidgetStateProperty.all(SchoolTheme.tealLight.withValues(alpha: 0.2)) : null,
              cells: [
                DataCell(Text(row['timeLabel']?.toString() ?? '')),
                DataCell(Text(row['monday']?.toString() ?? '')),
                DataCell(Text(row['tuesday']?.toString() ?? '')),
                DataCell(Text(row['wednesday']?.toString() ?? '')),
                DataCell(Text(row['thursday']?.toString() ?? '')),
                DataCell(Text(row['friday']?.toString() ?? '')),
              ],
            ),
        ],
      ),
        ),
      ],
    ),
  );
}

Widget schoolSummaryChips(Map<String, dynamic>? data) {
  final counts = schoolBlock(data, 'counts');
  return Wrap(
    spacing: 12,
    runSpacing: 8,
    children: [
      Chip(label: Text('${counts['students'] ?? 0} students'), backgroundColor: Colors.white, side: BorderSide(color: SchoolTheme.teal.withValues(alpha: 0.3))),
      Chip(label: Text('${counts['teachers'] ?? 0} teachers'), backgroundColor: Colors.white, side: BorderSide(color: SchoolTheme.teal.withValues(alpha: 0.3))),
      Chip(label: Text('${counts['admissions'] ?? 0} admissions'), backgroundColor: Colors.white, side: BorderSide(color: SchoolTheme.teal.withValues(alpha: 0.3))),
      Chip(label: Text('${counts['classes'] ?? 0} class records'), backgroundColor: Colors.white, side: BorderSide(color: SchoolTheme.teal.withValues(alpha: 0.3))),
    ],
  );
}

Widget _feeBox(String label, double amount, Color bg, Color fg, IconData icon) {
  return Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: fg),
        const SizedBox(height: 6),
        Text(label, style: TextStyle(fontSize: 12, color: fg)),
        const SizedBox(height: 4),
        Text(money(amount), style: TextStyle(fontWeight: FontWeight.bold, color: fg)),
      ],
    ),
  );
}

Widget _statusBar(String label, double ratio, Color color) {
  return Row(
    children: [
      SizedBox(width: 64, child: Text(label, style: const TextStyle(fontSize: 13))),
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(value: ratio.clamp(0, 1), minHeight: 8, color: color, backgroundColor: Colors.grey.shade200),
        ),
      ),
    ],
  );
}

Widget _examStat(BuildContext context, IconData icon, String label, String value, {Color? color}) {
  return Column(
    children: [
      Icon(icon, color: color ?? SchoolTheme.teal),
      const SizedBox(height: 4),
      Text(label, style: Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.center),
      Text(value, style: TextStyle(fontWeight: FontWeight.bold, color: color ?? SchoolTheme.navy)),
    ],
  );
}

Widget _bar(double percent, Color color) {
  return Expanded(
    child: Container(
      height: 80 * (percent / 100).clamp(0.08, 1.0),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
    ),
  );
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({required this.segments});

  final List<SchoolDonutSegment> segments;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;
    const stroke = 18.0;
    final ring = Rect.fromCircle(center: center, radius: radius - stroke / 2);
    final track = Paint()
      ..color = const Color(0xFFE2E8F0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawArc(ring, 0, 2 * math.pi, false, track);
    var start = -math.pi / 2;
    var drew = false;
    for (final segment in segments) {
      if (segment.fraction <= 0) continue;
      final sweep = segment.fraction * 2 * math.pi;
      if (sweep <= 0) continue;
      final paint = Paint()
        ..color = segment.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(ring, start, sweep, false, paint);
      start += sweep;
      drew = true;
    }
    if (!drew) {
      canvas.drawArc(ring, 0, 2 * math.pi, false, track);
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) => oldDelegate.segments != segments;
}

/// Rows of tiles that do not steal the parent mouse-wheel scroll.
class ResponsiveTileGrid extends StatelessWidget {
  const ResponsiveTileGrid({
    super.key,
    required this.children,
    this.columnsForWidth,
    this.spacing = 12,
  });

  final List<Widget> children;
  final int Function(double width)? columnsForWidth;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite && constraints.maxWidth > 0 ? constraints.maxWidth : 600.0;
        final requested = columnsForWidth?.call(width) ?? (width > 900 ? 4 : width > 520 ? 2 : 1);
        final cols = requested.clamp(1, children.length);
        final rows = <Widget>[];
        for (var i = 0; i < children.length; i += cols) {
          final end = math.min(i + cols, children.length);
          final slice = children.sublist(i, end);
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var j = 0; j < slice.length; j++) ...[
                    if (j > 0) SizedBox(width: spacing),
                    Expanded(child: slice[j]),
                  ],
                  for (var j = slice.length; j < cols; j++) ...[
                    SizedBox(width: spacing),
                    const Expanded(child: SizedBox.shrink()),
                  ],
                ],
              ),
            ),
          );
          if (end < children.length) rows.add(SizedBox(height: spacing));
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
      },
    );
  }
}

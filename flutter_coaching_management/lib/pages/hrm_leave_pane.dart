import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart';
import '../format.dart';
import '../widgets.dart';

class HrmLeavePane extends ConsumerStatefulWidget {
  const HrmLeavePane({super.key, required this.leave, required this.onRefresh, required this.onDate});

  final Map<String, dynamic> leave;
  final Future<void> Function() onRefresh;
  final Future<String?> Function(String current) onDate;

  @override
  ConsumerState<HrmLeavePane> createState() => _HrmLeavePaneState();
}

class _HrmLeavePaneState extends ConsumerState<HrmLeavePane> {
  int subTab = 0;
  String? selectedType;
  String typeFilter = 'All';
  String statusFilter = 'All';
  String search = '';
  int page = 0;
  static const pageSize = 5;

  List<Map<String, dynamic>> get _balances =>
      (widget.leave['balances'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();

  List<Map<String, dynamic>> get _pending =>
      (widget.leave['pending'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();

  List<Map<String, dynamic>> get _history =>
      (widget.leave['history'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();

  List<Map<String, dynamic>> get _allRequests {
    final seen = <String>{};
    final rows = <Map<String, dynamic>>[];
    for (final row in [..._pending, ..._history]) {
      final id = row['id']?.toString() ?? '';
      if (id.isNotEmpty && !seen.add(id)) continue;
      rows.add(row);
    }
    rows.sort((a, b) => (b['createdAt']?.toString() ?? '').compareTo(a['createdAt']?.toString() ?? ''));
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final year = DateTime.now().year;
    return SizedBox.expand(
      child: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1240),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _SubTab(label: 'Summary', selected: subTab == 0, onTap: () => setState(() => subTab = 0)),
                _SubTab(
                  label: 'History',
                  selected: subTab == 1,
                  onTap: () => setState(() {
                    subTab = 1;
                    page = 0;
                  }),
                ),
                if (subTab == 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFFD1D5DB)),
                    ),
                    child: Text('Jan $year - Dec $year', style: const TextStyle(fontSize: 13, color: Color(0xFF374151))),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (subTab == 0) _summary() else _historyView(),
          ],
        ),
      ),
    ),
    );
  }

  Widget _summary() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final pending = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Pending leave requests', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                if (_pending.isEmpty)
                  const _WhiteCard(child: Text('No pending leave requests.'))
                else
                  _WhiteCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (var i = 0; i < _pending.length; i++) ...[
                          if (i > 0) const Divider(height: 1, color: Color(0xFFEEF0F3)),
                          _PendingRow(row: _pending[i], onRefresh: widget.onRefresh),
                        ],
                      ],
                    ),
                  ),
              ],
            );
            final actions = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 36),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF2E7D5B),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                    ),
                    onPressed: () => _openRequest(),
                    child: const Text('Request Leave'),
                  ),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => _openRequest(preferType: 'Compensatory'),
                    child: const Text('Request Credit for Compensatory Off', style: TextStyle(color: Color(0xFF2E7D5B))),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _showPolicy,
                    child: const Text('Leave Policy Explanation', style: TextStyle(color: Color(0xFF2E7D5B))),
                  ),
                ),
              ],
            );
            final width = constraints.maxWidth.isFinite && constraints.maxWidth > 0
                ? constraints.maxWidth
                : MediaQuery.sizeOf(context).width;
            if (width < 920) {
              return Column(children: [pending, const SizedBox(height: 8), actions]);
            }
            return SizedBox(
              width: width,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 7, child: pending),
                  const SizedBox(width: 16),
                  SizedBox(width: 260, child: actions),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 28),
        const Text('My Leave Stats', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final weekly = _StatCard(
              title: 'Weekly Pattern',
              child: _BarChart(values: _weeklyCounts(), labels: const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']),
            );
            final consumed = _StatCard(
              title: 'Consumed Leave Types',
              child: _ConsumedDonut(balances: _balances),
            );
            final monthly = _StatCard(
              title: 'Monthly Stats',
              child: _BarChart(
                values: _monthlyCounts(),
                labels: const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'],
              ),
            );
            final width = constraints.maxWidth.isFinite && constraints.maxWidth > 0
                ? constraints.maxWidth
                : MediaQuery.sizeOf(context).width;
            if (width < 900) {
              return Column(children: [weekly, const SizedBox(height: 12), consumed, const SizedBox(height: 12), monthly]);
            }
            return SizedBox(
              width: width,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: weekly),
                  const SizedBox(width: 12),
                  Expanded(child: consumed),
                  const SizedBox(width: 12),
                  Expanded(flex: 2, child: monthly),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 28),
        const Text('Leave Balances', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final cards = [
              for (final item in _balances)
                _BalanceCard(
                  item: item,
                  onDetails: () => setState(() {
                    selectedType = item['leaveType']?.toString();
                    typeFilter = selectedType ?? 'All';
                    subTab = 1;
                    page = 0;
                  }),
                ),
            ];
            if (cards.isEmpty) {
              return const _WhiteCard(child: Text('Leave types appear after an administrator sets the day counts.'));
            }
            final cols = constraints.maxWidth >= 1100
                ? 4
                : constraints.maxWidth >= 800
                    ? 2
                    : 1;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final card in cards)
                  SizedBox(width: (constraints.maxWidth - (12 * (cols - 1))) / cols, child: card),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _historyView() {
    final selected = _selectedBalance();
    final others = _balances.where((item) => item['leaveType']?.toString() != selected?['leaveType']?.toString()).toList();
    final filtered = _filteredHistory();
    final pages = math.max(1, (filtered.length / pageSize).ceil());
    if (page >= pages) page = 0;
    final start = page * pageSize;
    final slice = filtered.skip(start).take(pageSize).toList();
    final types = ['All', ...{for (final item in _balances) item['leaveType']?.toString() ?? ''}.where((name) => name.isNotEmpty)];
    const statuses = ['All', 'Pending', 'Approved', 'Rejected', 'Cancelled'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (selected != null)
          _WhiteCard(
            child: Row(
              children: [
                _QuotaStat(label: 'AVAILABLE', value: '${selected['available']}', suffix: 'day'),
                Container(width: 1, height: 56, color: const Color(0xFFE5E7EB)),
                _QuotaStat(label: 'CONSUMED', value: '${selected['used']}', suffix: 'day'),
                const Spacer(),
                _QuotaStat(label: 'ANNUAL QUOTA', value: '${selected['quota']}', suffix: ''),
              ],
            ),
          ),
        const SizedBox(height: 16),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('Other Leave Types Available : ', style: TextStyle(color: Color(0xFF6B7280))),
            for (var i = 0; i < others.length; i++) ...[
              if (i > 0) const Text(', '),
              TextButton(
                onPressed: () => setState(() {
                  selectedType = others[i]['leaveType']?.toString();
                  typeFilter = selectedType ?? 'All';
                  page = 0;
                }),
                child: Text(leaveTypeLabel(others[i]['leaveType']?.toString()), style: const TextStyle(color: Color(0xFF2E7D5B))),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        const Text('Leave History', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        _WhiteCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 180,
                    child: InputDecorator(
                      decoration: _filterDecoration('Leave Type'),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          isExpanded: true,
                          isDense: true,
                          value: types.contains(typeFilter) ? typeFilter : 'All',
                          items: [for (final name in types) DropdownMenuItem(value: name, child: Text(name == 'All' ? 'Leave Type' : leaveTypeLabel(name)))],
                          onChanged: (value) => setState(() {
                            typeFilter = value ?? 'All';
                            selectedType = typeFilter == 'All' ? selectedType : typeFilter;
                            page = 0;
                          }),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 160,
                    child: InputDecorator(
                      decoration: _filterDecoration('Status'),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          isExpanded: true,
                          isDense: true,
                          value: statuses.contains(statusFilter) ? statusFilter : 'All',
                          items: [for (final name in statuses) DropdownMenuItem(value: name, child: Text(name == 'All' ? 'Status' : name))],
                          onChanged: (value) => setState(() {
                            statusFilter = value ?? 'All';
                            page = 0;
                          }),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 220,
                    child: AppTextField(
                      compact: true,
                      hintText: 'Search',
                      prefixIconData: Icons.search,
                      onChanged: (value) => setState(() {
                        search = value;
                        page = 0;
                      }),
                    ),
                  ),
                  Text('Total: ${filtered.length}', style: const TextStyle(color: Color(0xFF6B7280), fontSize: 12)),
                ],
              ),
              const SizedBox(height: 12),
              if (slice.isEmpty)
                const Padding(padding: EdgeInsets.all(24), child: Text('No leave recorded yet.'))
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth < 1080) {
                      return Column(
                        children: [
                          for (final row in slice) _HistoryCard(row: row, onRefresh: widget.onRefresh),
                        ],
                      );
                    }
                    return AppTableScroll(
                      minWidth: 1080,
                      child: Column(
                        children: [
                          const _HistoryHeader(),
                          const Divider(height: 1),
                          for (final row in slice) _HistoryRow(row: row, onRefresh: widget.onRefresh),
                        ],
                      ),
                    );
                  },
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text(
                    filtered.isEmpty ? '0 of 0' : '${start + 1} to ${start + slice.length} of ${filtered.length}',
                    style: const TextStyle(color: Color(0xFF6B7280), fontSize: 12),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: page == 0 ? null : () => setState(() => page--),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text('Page ${page + 1} of $pages', style: const TextStyle(fontSize: 12)),
                  IconButton(
                    onPressed: page >= pages - 1 ? null : () => setState(() => page++),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Map<String, dynamic>? _selectedBalance() {
    if (selectedType != null) {
      for (final item in _balances) {
        if (item['leaveType']?.toString() == selectedType) return item;
      }
    }
    return _balances.isEmpty ? null : _balances.first;
  }

  List<Map<String, dynamic>> _filteredHistory() {
    final q = search.trim().toLowerCase();
    return _allRequests.where((row) {
      if (typeFilter != 'All' && row['leaveType']?.toString() != typeFilter) return false;
      if (statusFilter != 'All' && row['status']?.toString() != statusFilter) return false;
      if (q.isEmpty) return true;
      final hay = '${row['leaveType']} ${row['status']} ${row['reason']} ${row['personName']} ${row['approverRemarks']}'.toLowerCase();
      return hay.contains(q);
    }).toList();
  }

  List<double> _weeklyCounts() {
    final counts = List<double>.filled(7, 0);
    for (final row in _allRequests) {
      if (row['status'] == 'Rejected' || row['status'] == 'Cancelled') continue;
      final from = DateTime.tryParse(row['fromDate']?.toString() ?? '');
      final to = DateTime.tryParse(row['toDate']?.toString() ?? '') ?? from;
      if (from == null || to == null) continue;
      for (var d = from; !d.isAfter(to); d = d.add(const Duration(days: 1))) {
        counts[d.weekday - 1] += 1;
      }
    }
    return counts;
  }

  List<double> _monthlyCounts() {
    final year = DateTime.now().year;
    final counts = List<double>.filled(12, 0);
    for (final row in _allRequests) {
      if (row['status'] == 'Rejected' || row['status'] == 'Cancelled') continue;
      final from = DateTime.tryParse(row['fromDate']?.toString() ?? '');
      final to = DateTime.tryParse(row['toDate']?.toString() ?? '') ?? from;
      if (from == null || to == null) continue;
      for (var d = from; !d.isAfter(to); d = d.add(const Duration(days: 1))) {
        if (d.year == year) counts[d.month - 1] += 1;
      }
    }
    return counts;
  }

  Future<void> _openRequest({String? preferType}) async {
    try {
      final saved = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) => _RequestLeaveDialog(balances: _balances, preferType: preferType),
      );
      if (!mounted) return;
      if (saved == true) {
        showMessage(context, 'Leave request submitted. The school administrator will review it.');
        await widget.onRefresh();
      }
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  void _showPolicy() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave Policy Explanation'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Annual leave quotas are set by the administrator and apply to every staff member.'),
              const SizedBox(height: 12),
              for (final item in _balances)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('${leaveTypeLabel(item['leaveType']?.toString())}: ${item['quota']} days a year · ${item['available']} available'),
                ),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
      ),
    );
  }
}

InputDecoration _filterDecoration(String hint) {
  return InputDecoration(
    hintText: hint,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: Color(0xFFD1D5DB))),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: Color(0xFFD1D5DB))),
  );
}

class _SubTab extends StatelessWidget {
  const _SubTab({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: selected ? const Color(0xFF2E7D5B) : const Color(0xFF6B7280))),
          const SizedBox(height: 6),
          Container(height: 2, width: 56, color: selected ? const Color(0xFF2E7D5B) : Colors.transparent),
        ],
      ),
    );
  }
}

class _WhiteCard extends StatelessWidget {
  const _WhiteCard({required this.child, this.padding});

  final Widget child;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      padding: padding ?? const EdgeInsets.all(16),
      child: child,
    );
  }
}

class _PendingRow extends ConsumerWidget {
  const _PendingRow({required this.row, required this.onRefresh});

  final Map<String, dynamic> row;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CircleAvatar(radius: 16, backgroundColor: Color(0xFFE8F5EF), child: Icon(Icons.flight_takeoff, size: 16, color: Color(0xFF2E7D5B))),
              const SizedBox(width: 10),
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('UPCOMING LEAVE', style: TextStyle(fontSize: 11, color: Color(0xFF6B7280), letterSpacing: 0.4)),
                    const SizedBox(height: 4),
                    Text(formatLeaveRange(row['fromDate'], row['toDate']), style: const TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('LEAVE TYPE', style: TextStyle(fontSize: 11, color: Color(0xFF6B7280), letterSpacing: 0.4)),
                    const SizedBox(height: 4),
                    Text(leaveTypeLabel(row['leaveType']?.toString()), style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('REQUESTED ON', style: TextStyle(fontSize: 11, color: Color(0xFF6B7280), letterSpacing: 0.4)),
                    const SizedBox(height: 4),
                    Text(formatLeaveLongDate(row['createdAt']), style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('STATUS', style: TextStyle(fontSize: 11, color: Color(0xFF6B7280), letterSpacing: 0.4)),
                    const SizedBox(height: 4),
                    Text(row['status']?.toString() ?? 'Pending', style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF2E7D5B))),
                    TextButton(
                      onPressed: () => showMessage(context, 'Leave is reviewed by the school administrator.'),
                      style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                      child: const Text('View Approvers', style: TextStyle(color: Color(0xFF2E7D5B), fontSize: 12)),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (value) async {
                  if (value == 'cancel') {
                    try {
                      await ref.read(apiProvider).cancelLeave(row['id'].toString());
                      await onRefresh();
                    } catch (err) {
                      if (context.mounted) showMessage(context, errorText(err));
                    }
                  }
                },
                itemBuilder: (context) => const [PopupMenuItem(value: 'cancel', child: Text('Cancel request'))],
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 42, top: 4),
            child: Text('Leave Note:  ${row['reason'] ?? '—'}', style: const TextStyle(color: Color(0xFF4B5563))),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return _WhiteCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700))),
              const Icon(Icons.info_outline, size: 16, color: Color(0xFF9CA3AF)),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(height: 150, child: child),
        ],
      ),
    );
  }
}

class _BarChart extends StatelessWidget {
  const _BarChart({required this.values, required this.labels});

  final List<double> values;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final max = values.fold<double>(0, math.max);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < values.length; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Column(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: FractionallySizedBox(
                        heightFactor: max <= 0 ? 0.08 : (values[i] / max).clamp(0.08, 1),
                        child: Container(
                          width: 18,
                          decoration: BoxDecoration(color: const Color(0xFF9B8AE0), borderRadius: BorderRadius.circular(2)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(labels[i], style: const TextStyle(fontSize: 10, color: Color(0xFF6B7280))),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _ConsumedDonut extends StatelessWidget {
  const _ConsumedDonut({required this.balances});

  final List<Map<String, dynamic>> balances;

  @override
  Widget build(BuildContext context) {
    final slices = <_Slice>[
      for (final item in balances)
        if (((item['used'] as num?)?.toInt() ?? 0) > 0)
          _Slice(leaveTypeLabel(item['leaveType']?.toString()), (item['used'] as num).toDouble(), _leaveColor('${item['leaveType']}')),
    ];
    final total = slices.fold<double>(0, (sum, item) => sum + item.value);
    final paintSlices = total <= 0
        ? [for (final item in balances) _Slice(leaveTypeLabel(item['leaveType']?.toString()), 1, _leaveColor('${item['leaveType']}'))]
        : slices;
    return Center(
      child: SizedBox(
        width: 120,
        height: 120,
        child: CustomPaint(
          painter: _DonutPainter(slices: paintSlices),
          child: const Center(child: Text('Leave\nTypes', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
        ),
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.item, required this.onDetails});

  final Map<String, dynamic> item;
  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) {
    final quota = (item['quota'] as num?)?.toDouble() ?? 0;
    final used = (item['used'] as num?)?.toDouble() ?? 0;
    final color = _leaveColor('${item['leaveType']}');
    return _WhiteCard(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Text(leaveTypeLabel(item['leaveType']?.toString()), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600))),
              TextButton(onPressed: onDetails, child: const Text('View details', style: TextStyle(color: Color(0xFF2E7D5B), fontSize: 12))),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: 120,
            height: 120,
            child: CustomPaint(
              painter: _RingPainter(percent: quota <= 0 ? 0 : (used / quota).clamp(0, 1), color: color),
              child: Center(child: Text('${item['available']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18))),
            ),
          ),
          const SizedBox(height: 6),
          Text('${item['available']} available · ${item['used']} used of ${item['quota']}', style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
        ],
      ),
    );
  }
}

class _QuotaStat extends StatelessWidget {
  const _QuotaStat({required this.label, required this.value, required this.suffix});

  final String label;
  final String value;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, letterSpacing: 0.6, color: Color(0xFF6B7280))),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
              if (suffix.isNotEmpty) ...[
                const SizedBox(width: 6),
                Text(suffix, style: const TextStyle(color: Color(0xFF6B7280))),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _HistoryHeader extends StatelessWidget {
  const _HistoryHeader();

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF6B7280), letterSpacing: 0.4);
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          SizedBox(width: 150, child: Text('LEAVE DATES', style: style)),
          SizedBox(width: 140, child: Text('LEAVE TYPE', style: style)),
          SizedBox(width: 140, child: Text('STATUS', style: style)),
          SizedBox(width: 130, child: Text('REQUESTED BY', style: style)),
          SizedBox(width: 130, child: Text('ACTION TAKEN ON', style: style)),
          SizedBox(width: 180, child: Text('LEAVE NOTE', style: style)),
          SizedBox(width: 170, child: Text('REJECTION/CANCELLATION REASON', style: style)),
          SizedBox(width: 40, child: Text('ACTIONS', style: style)),
        ],
      ),
    );
  }
}

class _HistoryRow extends ConsumerWidget {
  const _HistoryRow({required this.row, required this.onRefresh});

  final Map<String, dynamic> row;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = row['status']?.toString() ?? '';
    final statusLabel = status == 'PartiallyApproved' ? 'Partially Approved' : status;
    final canCancel = status == 'Pending' || status == 'Approved' || status == 'PartiallyApproved';
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFF3F4F6)))),
      child: Row(
        children: [
          SizedBox(
            width: 150,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(formatLeaveRange(row['fromDate'], row['toDate']), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                if (status == 'PartiallyApproved')
                  Text(
                    'Approved ${row['approvedFromDate']} to ${row['approvedToDate']}',
                    style: const TextStyle(fontSize: 11, color: Color(0xFFB45309)),
                  ),
              ],
            ),
          ),
          SizedBox(
            width: 140,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(leaveTypeLabel(row['leaveType']?.toString()), style: const TextStyle(fontSize: 12)),
                Text('Requested on ${formatLeaveLongDate(row['createdAt'])}', style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280))),
              ],
            ),
          ),
          SizedBox(
            width: 140,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(statusLabel, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: status == 'Cancelled' || status == 'PartiallyApproved' ? const Color(0xFFB45309) : const Color(0xFF2E7D5B))),
                if ((row['approverRemarks']?.toString() ?? '').isNotEmpty)
                  Text(row['approverRemarks'].toString(), style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280))),
              ],
            ),
          ),
          SizedBox(width: 130, child: Text(row['personName']?.toString() ?? '—', style: const TextStyle(fontSize: 12))),
          SizedBox(width: 130, child: Text(status == 'Pending' ? '' : formatLeaveLongDate(row['createdAt']), style: const TextStyle(fontSize: 12))),
          SizedBox(width: 180, child: Text(row['reason']?.toString() ?? '', style: const TextStyle(fontSize: 12), maxLines: 2, overflow: TextOverflow.ellipsis)),
          SizedBox(width: 170, child: Text(status == 'Rejected' || status == 'Cancelled' ? (row['approverRemarks']?.toString() ?? '') : '', style: const TextStyle(fontSize: 12))),
          SizedBox(
            width: 40,
            child: PopupMenuButton<String>(
              onSelected: (value) async {
                if (value == 'cancel' && canCancel) {
                  try {
                    await ref.read(apiProvider).cancelLeave(row['id'].toString());
                    await onRefresh();
                  } catch (err) {
                    if (context.mounted) showMessage(context, errorText(err));
                  }
                }
              },
              itemBuilder: (context) => [
                if (canCancel) const PopupMenuItem(value: 'cancel', child: Text('Cancel')),
                PopupMenuItem(value: 'note', child: Text(row['reason']?.toString().isNotEmpty == true ? row['reason'].toString() : 'No leave note')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryCard extends ConsumerWidget {
  const _HistoryCard({required this.row, required this.onRefresh});

  final Map<String, dynamic> row;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = row['status']?.toString() ?? '';
    final statusLabel = status == 'PartiallyApproved' ? 'Partially Approved' : status;
    final canCancel = status == 'Pending' || status == 'Approved' || status == 'PartiallyApproved';
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(formatLeaveRange(row['fromDate'], row['toDate']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                PopupMenuButton<String>(
                  onSelected: (value) async {
                    if (value == 'cancel' && canCancel) {
                      try {
                        await ref.read(apiProvider).cancelLeave(row['id'].toString());
                        await onRefresh();
                      } catch (err) {
                        if (context.mounted) showMessage(context, errorText(err));
                      }
                    }
                  },
                  itemBuilder: (context) => [
                    if (canCancel) const PopupMenuItem(value: 'cancel', child: Text('Cancel')),
                    PopupMenuItem(value: 'note', child: Text(row['reason']?.toString().isNotEmpty == true ? row['reason'].toString() : 'No leave note')),
                  ],
                ),
              ],
            ),
            Text(leaveTypeLabel(row['leaveType']?.toString()), style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Text('Status: $statusLabel'),
            Text('Requested by: ${row['personName'] ?? '—'}'),
            Text('Requested on: ${formatLeaveLongDate(row['createdAt'])}'),
            if ((row['reason']?.toString() ?? '').isNotEmpty) Text('Note: ${row['reason']}'),
            if (status == 'Rejected' || status == 'Cancelled') Text('Reason: ${row['approverRemarks'] ?? ''}'),
          ],
        ),
      ),
    );
  }
}

class _RequestLeaveDialog extends ConsumerStatefulWidget {
  const _RequestLeaveDialog({required this.balances, this.preferType});

  final List<Map<String, dynamic>> balances;
  final String? preferType;

  @override
  ConsumerState<_RequestLeaveDialog> createState() => _RequestLeaveDialogState();
}

class _RequestLeaveDialogState extends ConsumerState<_RequestLeaveDialog> {
  late String leaveType;
  String fromDate = '';
  String toDate = '';
  String duration = 'FULL';
  String? formError;
  final reason = TextEditingController();
  final contact = TextEditingController();
  final handover = TextEditingController();
  bool saving = false;

  @override
  void initState() {
    super.initState();
    final names = [for (final item in widget.balances) item['leaveType']?.toString() ?? ''].where((name) => name.isNotEmpty).toList();
    leaveType = names.contains(widget.preferType) ? widget.preferType! : (names.isEmpty ? '' : names.first);
  }

  @override
  void dispose() {
    reason.dispose();
    contact.dispose();
    handover.dispose();
    super.dispose();
  }

  int get _workingDays {
    final from = DateTime.tryParse(fromDate);
    final to = DateTime.tryParse(toDate);
    if (from == null || to == null) return 0;
    var count = 0;
    for (var day = from; !day.isAfter(to); day = day.add(const Duration(days: 1))) {
      if (day.weekday == DateTime.saturday || day.weekday == DateTime.sunday) continue;
      count++;
    }
    if (duration != 'FULL' && count > 0) return 1;
    return count;
  }

  Map<String, dynamic>? get _balance {
    for (final item in widget.balances) {
      if (item['leaveType']?.toString() == leaveType) return item;
    }
    return null;
  }

  Future<void> _pickDate({required bool from}) async {
    final current = from ? fromDate : toDate;
    final initial = DateTime.tryParse(current) ?? DateTime.now();
    DateTime? picked;
    try {
      picked = await showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: DateTime(2020),
        lastDate: DateTime(2035),
      );
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
      return;
    }
    if (picked == null || !mounted) return;
    final value =
        '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    setState(() {
      if (from) {
        fromDate = value;
        if (duration != 'FULL' || toDate.isEmpty || (DateTime.tryParse(toDate)?.isBefore(picked!) ?? false)) {
          toDate = value;
        }
      } else {
        toDate = duration == 'FULL' ? value : fromDate.isEmpty ? value : fromDate;
        if (fromDate.isEmpty) fromDate = value;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final names = [for (final item in widget.balances) item['leaveType']?.toString() ?? ''].where((name) => name.isNotEmpty).toList();
    final available = (_balance?['available'] as num?)?.toDouble() ?? 0;
    final needed = duration == 'FULL' ? _workingDays.toDouble() : 0.5;
    return AlertDialog(
      title: Text(widget.preferType == 'Compensatory' ? 'Request compensatory off' : 'Request leave'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (names.isEmpty)
                const Text('Ask an administrator to set leave types and day counts before you apply.')
              else
                AppDropdownField<String>(
                  label: 'Leave type',
                  value: names.contains(leaveType) ? leaveType : names.first,
                  prefixIconData: Icons.beach_access_outlined,
                  items: [
                    for (final item in widget.balances)
                      DropdownMenuItem(value: item['leaveType'].toString(), child: Text('${leaveTypeLabel(item['leaveType']?.toString())} · ${item['available']} of ${item['quota']} left')),
                  ],
                  onChanged: saving ? null : (value) => setState(() => leaveType = value ?? leaveType),
                ),
              const SizedBox(height: 12),
              const Text('Duration', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Color(0xFF64748B))),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  for (final item in const [('FULL', 'Full day'), ('FIRST_HALF', 'First half'), ('SECOND_HALF', 'Second half')])
                    ChoiceChip(
                      label: Text(item.$2),
                      selected: duration == item.$1,
                      onSelected: saving
                          ? null
                          : (_) => setState(() {
                                duration = item.$1;
                                if (duration != 'FULL' && fromDate.isNotEmpty) toDate = fromDate;
                              }),
                    ),
                ],
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_today_outlined),
                title: const Text('From date'),
                subtitle: Text(fromDate.isEmpty ? 'Tap to choose a date' : fromDate),
                enabled: !saving,
                onTap: saving ? null : () => _pickDate(from: true),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_outlined),
                title: const Text('To date'),
                subtitle: Text(toDate.isEmpty ? 'Tap to choose a date' : toDate),
                enabled: !saving && duration == 'FULL',
                onTap: saving || duration != 'FULL' ? null : () => _pickDate(from: false),
              ),
              Text(
                fromDate.isEmpty
                    ? 'Working days are calculated after you pick dates. Weekends are excluded.'
                    : needed == 0
                        ? 'Those dates are weekly offs. Choose working days.'
                        : 'Working days: ${duration == 'FULL' ? _workingDays : '0.5'} · Available: ${available % 1 == 0 ? available.toInt() : available}',
                style: TextStyle(color: needed > available ? const Color(0xFFB42318) : const Color(0xFF64748B), fontSize: 12, fontWeight: FontWeight.w600),
              ),
              if (needed > available)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text('Balance is not enough. Admin can convert this to unpaid leave after review.', style: TextStyle(color: Color(0xFFB42318), fontSize: 12)),
                ),
              const SizedBox(height: 8),
              AppTextField(label: 'Reason', controller: reason, hintText: 'Why you need leave', prefixIconData: Icons.notes_outlined, maxLines: 2),
              const SizedBox(height: 8),
              AppTextField(label: 'Contact during leave', controller: contact, hintText: 'Optional phone or email', prefixIconData: Icons.phone_outlined),
              const SizedBox(height: 8),
              AppTextField(label: 'Handover notes', controller: handover, hintText: 'Optional work handover', prefixIconData: Icons.assignment_outlined, maxLines: 2),
              if (formError != null) ...[
                const SizedBox(height: 12),
                Text(formError!, style: const TextStyle(color: Color(0xFFB42318), fontWeight: FontWeight.w600)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2E7D5B)),
          onPressed: saving || names.isEmpty
              ? null
              : () async {
                  if (leaveType.isEmpty || fromDate.isEmpty || toDate.isEmpty) {
                    setState(() => formError = 'Choose a leave type and both dates.');
                    return;
                  }
                  setState(() {
                    saving = true;
                    formError = null;
                  });
                  try {
                    await ref.read(apiProvider).requestLeave(
                          leaveType,
                          fromDate,
                          toDate,
                          reason.text.trim(),
                          duration: duration,
                          contactDetails: contact.text.trim(),
                          handoverNotes: handover.text.trim(),
                        );
                    if (context.mounted) Navigator.pop(context, true);
                  } catch (err) {
                    if (context.mounted) {
                      setState(() {
                        saving = false;
                        formError = errorText(err);
                      });
                    }
                  }
                },
          child: Text(saving ? 'Submitting...' : 'Submit'),
        ),
      ],
    );
  }
}

class _Slice {
  const _Slice(this.name, this.value, this.color);
  final String name;
  final double value;
  final Color color;
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({required this.slices});

  final List<_Slice> slices;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 8;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final total = slices.fold<double>(0, (sum, item) => sum + item.value);
    var cursor = -math.pi / 2;
    for (final slice in slices) {
      final sweep = (slice.value / (total <= 0 ? 1 : total)) * math.pi * 2;
      final paint = Paint()
        ..color = slice.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14;
      canvas.drawArc(rect, cursor, sweep, false, paint);
      cursor += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) => true;
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.percent, required this.color});

  final double percent;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 10;
    final track = Paint()
      ..color = Color.lerp(color, Colors.white, 0.55)!
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12;
    canvas.drawCircle(center, radius, track);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(Rect.fromCircle(center: center, radius: radius), -math.pi / 2, math.pi * 2 * percent.clamp(0, 1), false, paint);
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) => oldDelegate.percent != percent || oldDelegate.color != color;
}

const _leaveColors = {
  'Casual': Color(0xFFC4B5FD),
  'Sick': Color(0xFFD6D3D1),
  'Earned': Color(0xFF86EFAC),
  'Compensatory': Color(0xFFFDE68A),
  'Paternity': Color(0xFF93C5FD),
  'Maternity': Color(0xFFF9A8D4),
};

Color _leaveColor(String type) {
  return _leaveColors[type] ?? const Color(0xFFA78BFA);
}

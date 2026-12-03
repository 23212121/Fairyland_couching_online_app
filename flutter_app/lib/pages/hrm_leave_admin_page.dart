import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart';
import '../format.dart';
import '../widgets.dart';

class HrmLeaveAdminPane extends ConsumerStatefulWidget {
  const HrmLeaveAdminPane({super.key});

  @override
  ConsumerState<HrmLeaveAdminPane> createState() => _HrmLeaveAdminPaneState();
}

class _HrmLeaveAdminPaneState extends ConsumerState<HrmLeaveAdminPane> {
  bool loading = true;
  String? error;
  bool canOverride = false;
  String search = '';
  String status = 'Pending';
  String? typeFilter;
  String? departmentFilter;
  DateTime? fromFilter;
  DateTime? toFilter;
  List<Map<String, dynamic>> requests = [];
  int pending = 0;
  int approved = 0;
  int partial = 0;
  int cancelled = 0;
  int rejected = 0;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final data = await ref.read(apiProvider).hrmLeaveAdmin();
      if (!mounted) return;
      setState(() {
        canOverride = data['canOverride'] == true;
        pending = (data['pendingCount'] as num?)?.toInt() ?? 0;
        approved = (data['approvedCount'] as num?)?.toInt() ?? 0;
        partial = (data['partiallyApprovedCount'] as num?)?.toInt() ?? 0;
        cancelled = (data['cancelledCount'] as num?)?.toInt() ?? 0;
        rejected = (data['rejectedCount'] as num?)?.toInt() ?? 0;
        requests = (data['requests'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
        loading = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        loading = false;
      });
    }
  }

  List<Map<String, dynamic>> get shown {
    final q = search.trim().toLowerCase();
    return requests.where((row) {
      if (status != 'All' && row['status']?.toString() != status) return false;
      if (typeFilter != null && row['leaveType']?.toString() != typeFilter) return false;
      if (departmentFilter != null && row['department']?.toString() != departmentFilter) return false;
      final from = DateTime.tryParse(row['fromDate']?.toString() ?? '');
      final to = DateTime.tryParse(row['toDate']?.toString() ?? '');
      if (fromFilter != null && to != null && to.isBefore(fromFilter!)) return false;
      if (toFilter != null && from != null && from.isAfter(toFilter!)) return false;
      if (q.isEmpty) return true;
      final hay = '${row['personName']} ${row['department']} ${row['publicCode']} ${row['leaveType']} ${row['reason']}'.toLowerCase();
      return hay.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator());
    if (error != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(error!),
            const SizedBox(height: 12),
            FilledButton(onPressed: load, child: const Text('Retry')),
          ],
        ),
      );
    }
    if (!canOverride) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Text('LEAVE_ADMIN_OVERRIDE is required. Ask a super administrator to grant this HR permission.'),
      );
    }
    final types = {for (final row in requests) row['leaveType']?.toString() ?? ''}.where((name) => name.isNotEmpty).toList();
    final departments = {for (final row in requests) row['department']?.toString() ?? ''}.where((name) => name.isNotEmpty).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Leave Administration', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  const Text('HR Admin Portal - Leave requests', style: TextStyle(color: Color(0xFF6B7280))),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: const Color(0xFFDBEAFE), borderRadius: BorderRadius.circular(20)),
              child: const Text('Admin', style: TextStyle(color: Color(0xFF1D4ED8), fontWeight: FontWeight.w700, fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 720;
            final stats = [
              _Stat(label: 'Pending Requests', value: '$pending'),
              _Stat(label: 'Approved', value: '$approved'),
              _Stat(label: 'Partially Approved', value: '$partial'),
              _Stat(label: 'Cancelled', value: '$cancelled'),
            ];
            if (wide) {
              return Row(children: [for (final item in stats) Expanded(child: item)]);
            }
            return Wrap(spacing: 24, runSpacing: 16, children: stats);
          },
        ),
        const SizedBox(height: 8),
        const Text('HR overrides are recorded in the approval history. Employees and managers are notified.', style: TextStyle(color: Color(0xFF6B7280), fontSize: 13)),
        const SizedBox(height: 20),
        const Text('Manage Requests', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        AppTextField(
          hintText: 'Search employee, department or request ID',
          prefixIconData: Icons.search,
          onChanged: (value) => setState(() => search = value),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final name in const ['Pending', 'Approved', 'PartiallyApproved', 'RevisionRequested', 'CancelRequested', 'Rejected', 'Cancelled', 'All'])
              ChoiceChip(
                label: Text(switch (name) {
                  'PartiallyApproved' => 'Partially Approved',
                  'RevisionRequested' => 'Revision requested',
                  'CancelRequested' => 'Cancel requested',
                  _ => name,
                }),
                selected: status == name,
                selectedColor: const Color(0xFFF3F4F6),
                onSelected: (_) => setState(() => status = name),
              ),
            if (types.isNotEmpty)
              DropdownButton<String?>(
                value: typeFilter,
                hint: const Text('Leave type'),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('All types')),
                  for (final name in types) DropdownMenuItem<String?>(value: name, child: Text(leaveTypeLabel(name))),
                ],
                onChanged: (value) => setState(() => typeFilter = value),
              ),
            if (departments.isNotEmpty)
              DropdownButton<String?>(
                value: departmentFilter,
                hint: const Text('Department'),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('All departments')),
                  for (final name in departments) DropdownMenuItem<String?>(value: name, child: Text(name)),
                ],
                onChanged: (value) => setState(() => departmentFilter = value),
              ),
            ActionChip(
              label: Text(fromFilter == null ? 'From date' : _chipDate(fromFilter!)),
              onPressed: () async {
                final picked = await showDatePicker(context: context, initialDate: fromFilter ?? DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2035));
                if (picked != null) setState(() => fromFilter = picked);
              },
            ),
            ActionChip(
              label: Text(toFilter == null ? 'To date' : _chipDate(toFilter!)),
              onPressed: () async {
                final picked = await showDatePicker(context: context, initialDate: toFilter ?? fromFilter ?? DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2035));
                if (picked != null) setState(() => toFilter = picked);
              },
            ),
            if (fromFilter != null || toFilter != null)
              ActionChip(
                label: const Text('Clear dates'),
                onPressed: () => setState(() {
                  fromFilter = null;
                  toFilter = null;
                }),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (shown.isEmpty) const Text('No leave requests match this view.') else ...[for (final row in shown) _RequestCard(row: row, onRefresh: load)],
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 12, bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Color(0xFF6B7280))),
          const SizedBox(height: 6),
          Text(value, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

class _RequestCard extends ConsumerWidget {
  const _RequestCard({required this.row, required this.onRefresh});

  final Map<String, dynamic> row;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = row['status']?.toString() ?? '';
    final pending = status == 'Pending' || status == 'RevisionRequested';
    final partial = status == 'PartiallyApproved';
    final approved = status == 'Approved' || partial;
    final cancelRequested = status == 'CancelRequested';
    final closed = status == 'Rejected' || status == 'Cancelled';
    final days = (row['days'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const CircleAvatar(radius: 16, backgroundColor: Color(0xFFF3F4F6), child: Icon(Icons.person_outline, size: 18)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(row['personName']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    Text(
                      '${row['publicCode'] ?? ''} · ${row['department'] ?? 'School'}',
                      style: const TextStyle(color: Color(0xFF6B7280), fontSize: 12),
                    ),
                  ],
                ),
              ),
              _StatusBadge(status: status),
            ],
          ),
          const Divider(height: 24),
          Row(
            children: [
              Expanded(child: _Meta(label: 'Leave Type', value: leaveTypeLabel(row['leaveType']?.toString()))),
              Expanded(child: _Meta(label: 'Requested', value: '${row['requestedDays'] ?? leaveDayCount(row['fromDate'], row['toDate'])} days')),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _Meta(label: 'From', value: row['fromDate']?.toString() ?? '')),
              Expanded(child: _Meta(label: 'To', value: row['toDate']?.toString() ?? '')),
            ],
          ),
          if ((row['duration']?.toString() ?? '').isNotEmpty || (row['contactDetails']?.toString() ?? '').isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _Meta(label: 'Duration', value: switch (row['duration']?.toString()) { 'FIRST_HALF' => 'First half', 'SECOND_HALF' => 'Second half', _ => 'Full day' })),
                Expanded(child: _Meta(label: 'Contact', value: row['contactDetails']?.toString() ?? '—')),
              ],
            ),
          ],
          if ((row['handoverNotes']?.toString() ?? '').isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Handover: ${row['handoverNotes']}', style: const TextStyle(fontSize: 12, color: Color(0xFF4B5563))),
          ],
          if (status == 'PartiallyApproved') ...[
            const SizedBox(height: 10),
            Text(
              'Approved ${row['approvedFromDate']} to ${row['approvedToDate']} · remaining dates not approved',
              style: const TextStyle(color: Color(0xFFB45309), fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ],
          if ((row['reason']?.toString() ?? '').isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Reason: ${row['reason']}', style: const TextStyle(color: Color(0xFF4B5563))),
          ],
          if (days.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final day in days)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _dayColor(day['dayStatus']?.toString()),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text('${day['day']} · ${day['dayStatus']}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                  ),
              ],
            ),
          ],
          if ((row['managerStatus']?.toString() ?? '').isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Manager: ${row['managerStatus']} ${row['managerName'] == null ? '' : 'by ${row['managerName']}'}', style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
          ],
          if (row['adminOverride'] == true) ...[
            const SizedBox(height: 4),
            const Text('HR override recorded', style: TextStyle(fontSize: 12, color: Color(0xFF1D4ED8), fontWeight: FontWeight.w600)),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (pending || partial) ...[
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: Colors.black, foregroundColor: Colors.white, minimumSize: const Size(120, 44)),
                  onPressed: () => _run(context, ref, () => ref.read(apiProvider).hrmLeaveAdminApprove(row['id'].toString())),
                  child: const Text('Approve'),
                ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(120, 44)),
                  onPressed: () => _partial(context, ref),
                  child: const Text('Partial'),
                ),
              ],
              if (pending)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFDC2626), side: const BorderSide(color: Color(0xFFFECACA)), minimumSize: const Size(120, 44)),
                  onPressed: () => _reasonAction(context, ref, title: 'Reject leave', action: (remarks) => ref.read(apiProvider).hrmLeaveAdminReject(row['id'].toString(), remarks)),
                  child: const Text('Reject'),
                ),
              if (pending)
                OutlinedButton(
                  onPressed: () => _reasonAction(context, ref, title: 'Request modification', action: (remarks) => ref.read(apiProvider).hrmLeaveAdminRevise(row['id'].toString(), remarks)),
                  child: const Text('Request modification'),
                ),
              if (cancelRequested) ...[
                FilledButton(
                  onPressed: () => _reasonAction(context, ref, title: 'Approve cancellation', action: (remarks) => ref.read(apiProvider).hrmLeaveAdminCancelApproved(row['id'].toString(), remarks)),
                  child: const Text('Approve cancellation'),
                ),
                OutlinedButton(
                  onPressed: () => _reasonAction(context, ref, title: 'Keep leave approved', action: (remarks) => ref.read(apiProvider).hrmLeaveAdminReject(row['id'].toString(), remarks)),
                  child: const Text('Decline cancellation'),
                ),
              ],
              if (approved)
                OutlinedButton(onPressed: () => _reasonAction(context, ref, title: 'Cancel approved leave', action: (remarks) => ref.read(apiProvider).hrmLeaveAdminCancelApproved(row['id'].toString(), remarks)), child: const Text('Cancel')),
              if (pending || approved)
                OutlinedButton(onPressed: () => _edit(context, ref), child: const Text('Edit')),
              if (closed) OutlinedButton(onPressed: () => _reasonAction(context, ref, title: 'Reopen request', action: (remarks) => ref.read(apiProvider).hrmLeaveAdminReopen(row['id'].toString(), remarks)), child: const Text('Reopen')),
              TextButton(onPressed: () => _history(context, ref), child: const Text('History')),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _run(BuildContext context, WidgetRef ref, Future<void> Function() action) async {
    try {
      await action();
      await onRefresh();
    } catch (err) {
      if (context.mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> _reasonAction(BuildContext context, WidgetRef ref, {required String title, required Future<void> Function(String remarks) action}) async {
    final remarks = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: AppTextField(label: 'Reason', controller: remarks, maxLines: 3, prefixIconData: Icons.notes_outlined),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Close')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true) {
      if (!context.mounted) return;
      if (remarks.text.trim().isEmpty) {
        showMessage(context, 'A reason is required');
        return;
      }
      await _run(context, ref, () => action(remarks.text.trim()));
    }
  }

  Future<void> _partial(BuildContext context, WidgetRef ref) async {
    var from = row['fromDate']?.toString() ?? '';
    var to = row['toDate']?.toString() ?? '';
    final remarks = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Partial approval'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Approve only some of the requested dates. Remaining dates stay not approved and the employee is notified.'),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Approved from'),
                  subtitle: Text(from.isEmpty ? 'Required' : from),
                  onTap: () async {
                    final min = DateTime.tryParse(row['fromDate']?.toString() ?? '') ?? DateTime(2020);
                    final max = DateTime.tryParse(row['toDate']?.toString() ?? '') ?? DateTime(2035);
                    final picked = await showDatePicker(context: context, initialDate: DateTime.tryParse(from) ?? min, firstDate: min, lastDate: max);
                    if (picked != null) setLocal(() => from = _iso(picked));
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Approved to'),
                  subtitle: Text(to.isEmpty ? 'Required' : to),
                  onTap: () async {
                    final min = DateTime.tryParse(from.isEmpty ? row['fromDate']?.toString() ?? '' : from) ?? DateTime(2020);
                    final max = DateTime.tryParse(row['toDate']?.toString() ?? '') ?? DateTime(2035);
                    final picked = await showDatePicker(context: context, initialDate: DateTime.tryParse(to) ?? min, firstDate: min, lastDate: max);
                    if (picked != null) setLocal(() => to = _iso(picked));
                  },
                ),
                AppTextField(label: 'Reason for remaining dates', controller: remarks, maxLines: 3, prefixIconData: Icons.notes_outlined),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Close')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Approve selected dates')),
          ],
        ),
      ),
    );
    if (ok == true) {
      if (!context.mounted) return;
      await _run(context, ref, () => ref.read(apiProvider).hrmLeaveAdminPartial(row['id'].toString(), from, to, remarks.text.trim()));
    }
  }

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    var from = row['fromDate']?.toString() ?? '';
    var to = row['toDate']?.toString() ?? '';
    final remarks = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Edit leave dates'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('The previous dates are kept in the audit history.'),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('From'),
                  subtitle: Text(from),
                  onTap: () async {
                    final picked = await showDatePicker(context: context, initialDate: DateTime.tryParse(from) ?? DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2035));
                    if (picked != null) setLocal(() => from = _iso(picked));
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('To'),
                  subtitle: Text(to),
                  onTap: () async {
                    final picked = await showDatePicker(context: context, initialDate: DateTime.tryParse(to) ?? DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2035));
                    if (picked != null) setLocal(() => to = _iso(picked));
                  },
                ),
                AppTextField(label: 'Reason for the correction', controller: remarks, maxLines: 3, prefixIconData: Icons.notes_outlined),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Close')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok == true) {
      if (!context.mounted) return;
      await _run(
        context,
        ref,
        () => ref.read(apiProvider).hrmLeaveAdminEdit(row['id'].toString(), fromDate: from, toDate: to, remarks: remarks.text.trim()),
      );
    }
  }

  Future<void> _history(BuildContext context, WidgetRef ref) async {
    try {
      final detail = await ref.read(apiProvider).hrmLeaveAdminDetail(row['id'].toString());
      final history = (detail['history'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Approval history · ${detail['publicCode'] ?? ''}'),
          content: SizedBox(
            width: 520,
            child: history.isEmpty
                ? const Text('No history yet.')
                : SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final item in history)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text('${item['action']} · ${item['actorName']}'),
                            subtitle: Text(
                              [
                                if (item['adminOverride'] == true) 'HR override',
                                '${item['previousStatus'] ?? '—'} → ${item['newStatus'] ?? '—'}',
                                if (item['newFromDate'] != null) '${item['newFromDate']} to ${item['newToDate']}',
                                item['reason'] ?? '',
                                if (item['notifiedEmployee'] == true) 'Employee notified',
                                if (item['notifiedManager'] == true) 'Manager notified',
                                formatWhen(item['createdAt']),
                              ].where((part) => part.toString().trim().isNotEmpty).join('\n'),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
        ),
      );
    } catch (err) {
      if (context.mounted) showMessage(context, errorText(err));
    }
  }

  Color _dayColor(String? status) {
    switch (status) {
      case 'Approved':
        return const Color(0xFFDCFCE7);
      case 'NotApproved':
        return const Color(0xFFFEE2E2);
      case 'Cancelled':
        return const Color(0xFFFEF3C7);
      default:
        return const Color(0xFFF3F4F6);
    }
  }

  String _iso(DateTime day) => _chipDate(day);
}

String _chipDate(DateTime day) => '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

class _Meta extends StatelessWidget {
  const _Meta({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Color(0xFF6B7280), fontSize: 12)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    Color bg = const Color(0xFFFFEDD5);
    Color fg = const Color(0xFFC2410C);
    var label = status;
    if (status == 'Approved') {
      bg = const Color(0xFFDCFCE7);
      fg = const Color(0xFF15803D);
    } else if (status == 'PartiallyApproved') {
      bg = const Color(0xFFFEF3C7);
      fg = const Color(0xFFB45309);
      label = 'Partially Approved';
    } else if (status == 'Rejected') {
      bg = const Color(0xFFFEE2E2);
      fg = const Color(0xFFB91C1C);
    } else if (status == 'Cancelled') {
      bg = const Color(0xFFF3F4F6);
      fg = const Color(0xFF4B5563);
    } else if (status == 'RevisionRequested') {
      bg = const Color(0xFFE0E7FF);
      fg = const Color(0xFF3730A3);
      label = 'Revision requested';
    } else if (status == 'CancelRequested') {
      bg = const Color(0xFFFEE2E2);
      fg = const Color(0xFF9A3412);
      label = 'Cancel requested';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 12)),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../widgets.dart';

class PaymentsPage extends ConsumerStatefulWidget {
  const PaymentsPage({super.key});

  @override
  ConsumerState<PaymentsPage> createState() => _PaymentsPageState();
}

class _PaymentsPageState extends ConsumerState<PaymentsPage> {
  List<Map<String, dynamic>> rows = [];
  bool loading = true;
  String? error;
  String? actingId;
  final Map<String, String> columnFilters = {};
  final searchCtrl = TextEditingController();
  String query = '';
  String sortField = 'date';
  bool sortAsc = false;

  static const _teal = Color(0xFF0E6B56);
  static const _line = Color(0xFFE5E7EB);
  static const _muted = Color(0xFF64748B);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final admin = isAdmin(ref.read(sessionProvider).role);
      final data = await ref.read(apiProvider).payments(mine: !admin);
      if (!mounted) return;
      setState(() {
        rows = data;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = errorText(e);
        loading = false;
      });
    }
  }

  String _columnValue(Map<String, dynamic> row, String field) {
    switch (field) {
      case 'student':
        return row['studentName']?.toString() ?? '';
      case 'course':
        return row['courseTitle']?.toString() ?? '';
      case 'amount':
        return money(row['amountInr']);
      case 'status':
        return row['status']?.toString() ?? '';
      case 'method':
        return row['method']?.toString() ?? '';
      case 'reference':
        return row['referenceCode']?.toString() ?? '';
      case 'date':
        final when = formatWhen(row['createdAt']);
        return when.contains(',') ? when.split(',').first.trim() : when;
      default:
        return '';
    }
  }

  List<String> _optionsFor(String field) {
    final values = rows.map((row) => _columnValue(row, field)).where((value) => value.isNotEmpty).toSet().toList()..sort();
    return values;
  }

  List<Map<String, dynamic>> get _visible {
    final needle = query.trim().toLowerCase();
    final filtered = rows.where((row) {
      if (needle.isNotEmpty) {
        final haystack = [
          row['studentName'],
          row['studentEmail'],
          row['courseTitle'],
          money(row['amountInr']),
          row['status'],
          row['method'],
          row['referenceCode'],
          formatWhen(row['createdAt']),
        ].join(' ').toLowerCase();
        if (!haystack.contains(needle)) return false;
      }
      for (final entry in columnFilters.entries) {
        if (entry.value != 'ALL' && _columnValue(row, entry.key) != entry.value) return false;
      }
      return true;
    }).toList();

    filtered.sort((a, b) {
      final result = _compare(a, b, sortField);
      return sortAsc ? result : -result;
    });
    return filtered;
  }

  int _compare(Map<String, dynamic> a, Map<String, dynamic> b, String field) {
    switch (field) {
      case 'amount':
        return _num(a['amountInr']).compareTo(_num(b['amountInr']));
      case 'date':
        return _date(a['createdAt']).compareTo(_date(b['createdAt']));
      case 'student':
        return _text(a['studentName']).compareTo(_text(b['studentName']));
      case 'course':
        return _text(a['courseTitle']).compareTo(_text(b['courseTitle']));
      case 'status':
        return _text(a['status']).compareTo(_text(b['status']));
      case 'method':
        return _text(a['method']).compareTo(_text(b['method']));
      case 'reference':
        return _text(a['referenceCode']).compareTo(_text(b['referenceCode']));
      default:
        return 0;
    }
  }

  double _num(dynamic value) => value is num ? value.toDouble() : double.tryParse(value?.toString() ?? '') ?? 0;

  DateTime _date(dynamic value) => DateTime.tryParse(value?.toString() ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);

  String _text(dynamic value) => value?.toString().toLowerCase() ?? '';

  void _toggleSort(String field) {
    setState(() {
      if (sortField == field) {
        sortAsc = !sortAsc;
      } else {
        sortField = field;
        sortAsc = field != 'date' && field != 'amount';
      }
    });
  }

  double _sum(Iterable<Map<String, dynamic>> source) {
    return source.fold<double>(0, (total, row) => total + _num(row['amountInr']));
  }

  Future<void> _act(Map<String, dynamic> row, String action) async {
    final id = row['id']?.toString();
    if (id == null || id.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(action == 'approve' ? 'Approve payment' : 'Reject payment'),
        content: Text(
          action == 'approve'
              ? 'Approve ${money(row['amountInr'])} from ${row['studentName'] ?? 'student'} for ${row['courseTitle'] ?? 'this course'}?'
              : 'Reject the payment from ${row['studentName'] ?? 'student'} for ${row['courseTitle'] ?? 'this course'}?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(action == 'approve' ? 'Approve' : 'Reject')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => actingId = id);
    try {
      final api = ref.read(apiProvider);
      if (action == 'approve') {
        await api.approvePayment(id);
      } else {
        await api.rejectPayment(id);
      }
      if (!mounted) return;
      showMessage(context, action == 'approve' ? 'Payment approved' : 'Payment rejected');
      await _load();
    } catch (e) {
      if (!mounted) return;
      showMessage(context, errorText(e));
    } finally {
      if (mounted) setState(() => actingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = isAdmin(ref.watch(sessionProvider).role);
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8F7),
      appBar: fairylandAppBar(
        context,
        title: 'Fees & Payments',
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: error!, detail: 'Refresh to try again.')
              : rows.isEmpty
                  ? const EmptyView(title: 'No payments yet')
                  : _tableBody(admin),
    );
  }

  Widget _tableBody(bool admin) {
    final visible = _visible;
    final pending = rows.where((row) => row['status'] == 'PENDING').length;
    final captured = rows.where((row) => row['status'] == 'CAPTURED').length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _summaryCard('Payments', '${rows.length}', Icons.receipt_long_outlined, _teal),
            _summaryCard('Pending', '$pending', Icons.hourglass_top_outlined, const Color(0xFFB45309)),
            _summaryCard('Captured', '$captured', Icons.check_circle_outline, const Color(0xFF047857)),
            _summaryCard('Amount', money(_sum(rows)), Icons.payments_outlined, const Color(0xFF1D4ED8)),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          '${visible.length} of ${rows.length} payments',
          style: const TextStyle(color: _muted, fontSize: 13),
        ),
        const SizedBox(height: 8),
        Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _line),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                  child: TextField(
                    controller: searchCtrl,
                    onChanged: (value) => setState(() => query = value),
                    decoration: InputDecoration(
                      hintText: 'Search payments',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                searchCtrl.clear();
                                setState(() => query = '');
                              },
                              icon: const Icon(Icons.close),
                            ),
                      isDense: true,
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: _line)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: _line)),
                    ),
                  ),
                ),
                LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth < 1080) return _paymentsBlocks(visible, admin);
                    return _paymentsTable(visible, admin);
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static const _paymentColumns = [
    ('Student', 'student'),
    ('Course', 'course'),
    ('Amount', 'amount'),
    ('Status', 'status'),
    ('Method', 'method'),
    ('Reference', 'reference'),
    ('Date', 'date'),
  ];

  Widget _paymentsBlocks(List<Map<String, dynamic>> visible, bool admin) {
    final sortLabel = _paymentColumns.where((column) => column.$2 == sortField).map((column) => column.$1).firstOrNull ?? 'Date';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PopupMenuButton<String>(
                tooltip: 'Sort',
                onSelected: (field) => setState(() {
                  if (sortField == field) {
                    sortAsc = !sortAsc;
                  } else {
                    sortField = field;
                    sortAsc = true;
                  }
                }),
                itemBuilder: (context) => [
                  for (final column in _paymentColumns)
                    PopupMenuItem(
                      value: column.$2,
                      child: Text(column.$2 == sortField ? '${column.$1} · ${sortAsc ? 'A to Z' : 'Z to A'}' : column.$1),
                    ),
                ],
                child: _payChip(sortAsc ? Icons.arrow_upward : Icons.arrow_downward, 'Sort: $sortLabel', true),
              ),
              for (final column in _paymentColumns) _payFilter(column.$1, column.$2),
            ],
          ),
        ),
        if (visible.isEmpty)
          const Padding(
            padding: EdgeInsets.all(28),
            child: Text('No payments match these filters', style: TextStyle(color: _muted)),
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Column(
              children: [
                for (var i = 0; i < visible.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  _paymentBlock(visible[i], admin),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _payFilter(String label, String field) {
    final selected = columnFilters[field] ?? 'ALL';
    final filtered = selected != 'ALL';
    return PopupMenuButton<String>(
      tooltip: 'Filter $label',
      initialValue: selected,
      onSelected: (value) => setState(() {
        if (value == 'ALL') {
          columnFilters.remove(field);
        } else {
          columnFilters[field] = value;
        }
      }),
      itemBuilder: (context) => [
        const PopupMenuItem(value: 'ALL', child: Text('All')),
        for (final option in _optionsFor(field))
          PopupMenuItem(
            value: option,
            child: Text(field == 'status' || field == 'method' ? _pretty(option) : option, overflow: TextOverflow.ellipsis),
          ),
      ],
      child: _payChip(
        filtered ? Icons.filter_alt : Icons.filter_alt_outlined,
        filtered ? '$label: ${field == 'status' || field == 'method' ? _pretty(selected) : selected}' : label,
        filtered,
      ),
    );
  }

  Widget _payChip(IconData icon, String label, bool active) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: active ? _teal.withValues(alpha: 0.10) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: active ? _teal.withValues(alpha: 0.35) : _line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: active ? _teal : _muted),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 180),
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: active ? _teal : const Color(0xFF334155)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _paymentBlock(Map<String, dynamic> row, bool admin) {
    final status = row['status']?.toString() ?? '';
    final pending = status == 'PENDING';
    final id = row['id']?.toString();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(row['studentName']?.toString() ?? 'Student', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          if ((row['studentEmail']?.toString() ?? '').isNotEmpty)
            Text(row['studentEmail'].toString(), style: const TextStyle(color: _muted, fontSize: 12)),
          const SizedBox(height: 10),
          _payLine('Course', row['courseTitle']?.toString() ?? 'Course'),
          _payLine('Amount', money(row['amountInr'])),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                const SizedBox(width: 108, child: Text('Status', style: TextStyle(color: _muted, fontSize: 12, fontWeight: FontWeight.w700))),
                _statusChip(status),
              ],
            ),
          ),
          _payLine('Method', _pretty(row['method'])),
          _payLine('Reference', row['referenceCode']?.toString() ?? '—'),
          _payLine('Date', formatWhen(row['createdAt'])),
          if (admin) ...[
            const Divider(height: 16),
            if (actingId == id)
              const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
            else if (pending)
              Wrap(
                spacing: 8,
                children: [
                  TextButton(onPressed: () => _act(row, 'approve'), child: const Text('Approve')),
                  TextButton(onPressed: () => _act(row, 'reject'), child: const Text('Reject')),
                ],
              )
            else
              const Text('—', style: TextStyle(color: _muted)),
          ],
        ],
      ),
    );
  }

  Widget _payLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 108, child: Text(label, style: const TextStyle(color: _muted, fontSize: 12, fontWeight: FontWeight.w700))),
          Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }

  Widget _paymentsTable(List<Map<String, dynamic>> visible, bool admin) {
    return Column(
      children: [
        Container(
          color: _teal.withValues(alpha: 0.08),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              _headerCell('Student', 'student', flex: 3),
              _headerCell('Course', 'course', flex: 3),
              _headerCell('Amount', 'amount', flex: 2),
              _headerCell('Status', 'status', flex: 2),
              _headerCell('Method', 'method', flex: 2),
              _headerCell('Reference', 'reference', flex: 3),
              _headerCell('Date', 'date', flex: 2),
              if (admin) const Expanded(flex: 2, child: Text('Actions', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF134E4A), fontSize: 13))),
            ],
          ),
        ),
        if (visible.isEmpty)
          const Padding(
            padding: EdgeInsets.all(28),
            child: Text('No payments match these filters', style: TextStyle(color: _muted)),
          )
        else
          for (var i = 0; i < visible.length; i++) _paymentRow(visible[i], admin, i.isOdd),
      ],
    );
  }

  Widget _headerCell(String label, String field, {required int flex}) {
    final active = sortField == field;
    final selected = columnFilters[field] ?? 'ALL';
    final filtered = selected != 'ALL';
    return Expanded(
      flex: flex,
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () => _toggleSort(field),
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF134E4A), fontSize: 13),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    active ? (sortAsc ? Icons.arrow_upward : Icons.arrow_downward) : Icons.unfold_more,
                    size: 14,
                    color: active ? _teal : _muted,
                  ),
                ],
              ),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Filter $label',
            initialValue: selected,
            padding: EdgeInsets.zero,
            onSelected: (value) => setState(() {
              if (value == 'ALL') {
                columnFilters.remove(field);
              } else {
                columnFilters[field] = value;
              }
            }),
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'ALL', child: Text('All')),
              for (final option in _optionsFor(field))
                PopupMenuItem(
                  value: option,
                  child: Text(field == 'status' || field == 'method' ? _pretty(option) : option, overflow: TextOverflow.ellipsis),
                ),
            ],
            child: Padding(
              padding: const EdgeInsets.only(left: 2, right: 6),
              child: Icon(
                filtered ? Icons.filter_alt : Icons.filter_alt_outlined,
                size: 16,
                color: filtered ? _teal : _muted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _paymentRow(Map<String, dynamic> row, bool admin, bool striped) {
    final status = row['status']?.toString() ?? '';
    final pending = status == 'PENDING';
    final id = row['id']?.toString();
    final when = formatWhen(row['createdAt']);
    final parts = when.split(', ');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: striped ? const Color(0xFFF8FAF9) : Colors.white,
        border: const Border(top: BorderSide(color: _line)),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(row['studentName']?.toString() ?? 'Student', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(
                  row['studentEmail']?.toString() ?? '',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _muted, fontSize: 12),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(row['courseTitle']?.toString() ?? 'Course', overflow: TextOverflow.ellipsis),
          ),
          Expanded(
            flex: 2,
            child: Text(money(row['amountInr']), style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          Expanded(flex: 2, child: Align(alignment: Alignment.centerLeft, child: _statusChip(status))),
          Expanded(flex: 2, child: Text(_pretty(row['method']), overflow: TextOverflow.ellipsis)),
          Expanded(
            flex: 3,
            child: Text(
              row['referenceCode']?.toString() ?? '—',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(parts.first, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                if (parts.length > 1) Text(parts.sublist(1).join(', '), style: const TextStyle(color: _muted, fontSize: 12)),
              ],
            ),
          ),
          if (admin)
            Expanded(
              flex: 2,
              child: actingId == id
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                  : pending
                      ? Wrap(
                          spacing: 0,
                          children: [
                            TextButton(
                              style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 6)),
                              onPressed: () => _act(row, 'approve'),
                              child: const Text('Approve'),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 6)),
                              onPressed: () => _act(row, 'reject'),
                              child: const Text('Reject'),
                            ),
                          ],
                        )
                      : const Text('—', style: TextStyle(color: _muted)),
            ),
        ],
      ),
    );
  }

  Widget _summaryCard(String label, String value, IconData icon, Color color) {
    return Container(
      width: 180,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _line),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: color)),
                Text(label, style: const TextStyle(color: _muted, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusChip(String status) {
    final color = switch (status) {
      'CAPTURED' => const Color(0xFF047857),
      'PENDING' => const Color(0xFFB45309),
      'FAILED' || 'REJECTED' => const Color(0xFFB91C1C),
      'REFUNDED' => const Color(0xFF1D4ED8),
      _ => _muted,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999)),
      child: Text(_pretty(status), style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
    );
  }

  String _pretty(dynamic value) {
    final text = value?.toString() ?? '';
    if (text.isEmpty) return '—';
    return text.replaceAll('_', ' ');
  }

}

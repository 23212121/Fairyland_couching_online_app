import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../widgets.dart';
import '../widgets/coaching_menu_shell.dart';
import 'hrm_leave_admin_page.dart';
import 'school/school_theme.dart';

class HrmManagePage extends ConsumerStatefulWidget {
  const HrmManagePage({super.key});

  @override
  ConsumerState<HrmManagePage> createState() => _HrmManagePageState();
}

class _HrmManagePageState extends ConsumerState<HrmManagePage> {
  String section = 'dashboard';
  bool loading = true;
  String? error;
  Map<String, dynamic> overview = {};
  Map<String, dynamic> daily = {};
  Map<String, dynamic> monthly = {};
  Map<String, dynamic> calendar = {};
  List<Map<String, dynamic>> corrections = [];
  List<Map<String, dynamic>> policies = [];
  List<Map<String, dynamic>> announcements = [];
  DateTime dailyDay = DateTime.now();
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  String attendanceFilter = 'All';
  String attendanceQuery = '';

  static const _nav = [
    ('dashboard', 'Dashboard', Icons.space_dashboard_outlined),
    ('daily', 'Daily attendance', Icons.today_outlined),
    ('monthly', 'Monthly register', Icons.calendar_view_month_outlined),
    ('leave', 'Leave requests', Icons.event_note_outlined),
    ('calendar', 'Leave calendar', Icons.calendar_month_outlined),
    ('corrections', 'Corrections', Icons.edit_calendar_outlined),
    ('settings', 'Policies & holidays', Icons.tune_outlined),
  ];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (!isAdmin(ref.read(sessionProvider).role)) {
      setState(() {
        loading = false;
        error = 'Only an administrator can manage HRM';
      });
      return;
    }
    setState(() {
      loading = true;
      error = null;
    });
    final api = ref.read(apiProvider);
    try {
      switch (section) {
        case 'dashboard':
          overview = await api.hrmAdminOverview();
        case 'daily':
          daily = await api.hrmAdminDaily(day: _iso(dailyDay));
        case 'monthly':
          monthly = await api.hrmAdminMonth(month.year, month.month);
        case 'calendar':
          calendar = await api.hrmAdminLeaveCalendar(month.year, month.month);
        case 'corrections':
          corrections = await api.hrmAdminCorrections();
        case 'settings':
          final data = await api.hrmManage();
          policies = _rows(data['policies']);
          announcements = _rows(data['announcements']);
        case 'leave':
          break;
      }
      if (!mounted) return;
      setState(() => loading = false);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        loading = false;
      });
    }
  }

  List<Map<String, dynamic>> _rows(Object? raw) =>
      (raw as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();

  String _iso(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _open(String next) async {
    setState(() => section = next);
    await load();
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 980;
    if (!isAdmin(ref.watch(sessionProvider).role)) {
      return ColoredBox(
        color: SchoolTheme.pageBg,
        child: Column(
          children: [
            _titleBar(context, compact),
            const Expanded(child: Center(child: Text('Only an administrator can manage HRM'))),
          ],
        ),
      );
    }
    return ColoredBox(
      color: SchoolTheme.pageBg,
      child: Column(
        children: [
          _titleBar(context, compact),
          Expanded(
            child: compact
                ? Column(
                    children: [
                      _compactNav(),
                      Expanded(child: _body()),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _sideNav(),
                      Expanded(child: _body()),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _titleBar(BuildContext context, bool compact) {
    return Material(
      color: Colors.white,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 16, 6),
          child: Row(
            children: [
              if (compact)
                IconButton(tooltip: 'Menu', onPressed: () => openCoachingSideMenu(context), icon: const Icon(Icons.menu)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('HRM Admin', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                    const Text('Leave, attendance and staff availability', style: TextStyle(color: Color(0xFF64748B), fontSize: 12)),
                  ],
                ),
              ),
              IconButton(tooltip: 'Refresh', onPressed: load, icon: const Icon(Icons.refresh)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sideNav() {
    return Container(
      width: 232,
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
      child: ListView(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(8, 0, 8, 12),
            child: Text('OVERVIEW', style: TextStyle(fontSize: 11, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: Color(0xFF94A3B8))),
          ),
          for (final item in _nav)
            _NavTile(
              selected: section == item.$1,
              icon: item.$3,
              label: item.$2,
              onTap: () => _open(item.$1),
            ),
        ],
      ),
    );
  }

  Widget _compactNav() {
    return Material(
      color: Colors.white,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Row(
          children: [
            for (final item in _nav)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(item.$2),
                  selected: section == item.$1,
                  onSelected: (_) => _open(item.$1),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (error != null && section != 'leave') {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: load, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }
    return switch (section) {
      'daily' => _DailyPane(
          daily: daily,
          day: dailyDay,
          filter: attendanceFilter,
          query: attendanceQuery,
          onQuery: (v) => setState(() => attendanceQuery = v),
          onFilter: (v) => setState(() => attendanceFilter = v),
          onDay: (d) async {
            setState(() => dailyDay = d);
            await load();
          },
        ),
      'monthly' => _MonthlyPane(
          monthly: monthly,
          month: month,
          onMonth: (m) async {
            setState(() => month = m);
            await load();
          },
        ),
      'leave' => const HrmLeaveAdminPane(),
      'calendar' => _CalendarPane(
          calendar: calendar,
          month: month,
          onMonth: (m) async {
            setState(() => month = m);
            await load();
          },
        ),
      'corrections' => _CorrectionsPane(rows: corrections, onRefresh: load),
      'settings' => ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [_ManageFields(policies: policies, announcements: announcements, onSaved: load)],
        ),
      _ => _DashboardPane(overview: overview, onOpenLeave: () => _open('leave'), onOpenDaily: () => _open('daily')),
    };
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({required this.selected, required this.icon, required this.label, required this.onTap});
  final bool selected;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: selected ? const Color(0xFFE8F4F2) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: ListTile(
          dense: true,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          leading: Icon(icon, size: 20, color: selected ? SchoolTheme.header : const Color(0xFF64748B)),
          title: Text(label, style: TextStyle(fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: selected ? SchoolTheme.header : const Color(0xFF334155))),
          onTap: onTap,
        ),
      ),
    );
  }
}

class _DashboardPane extends StatelessWidget {
  const _DashboardPane({required this.overview, required this.onOpenLeave, required this.onOpenDaily});
  final Map<String, dynamic> overview;
  final VoidCallback onOpenLeave;
  final VoidCallback onOpenDaily;

  @override
  Widget build(BuildContext context) {
    final pending = _maps(overview['pendingRequests']);
    final onLeave = _maps(overview['onLeave']);
    final upcoming = _maps(overview['upcomingLeaves']);
    final depts = _maps(overview['departments']);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Text('Today’s attendance', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        const Text('Live school staff overview. Leave approvals update attendance automatically.', style: TextStyle(color: Color(0xFF64748B))),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _StatCard(label: 'Total employees', value: '${overview['totalEmployees'] ?? 0}', color: SchoolTheme.navy, onTap: onOpenDaily),
            _StatCard(label: 'Present today', value: '${overview['presentToday'] ?? 0}', color: SchoolTheme.presentGreen, onTap: onOpenDaily),
            _StatCard(label: 'Absent today', value: '${overview['absentToday'] ?? 0}', color: SchoolTheme.absentRed, onTap: onOpenDaily),
            _StatCard(label: 'On leave', value: '${overview['onLeaveToday'] ?? 0}', color: SchoolTheme.leaveOrange, onTap: onOpenLeave),
            _StatCard(label: 'Late arrivals', value: '${overview['lateArrivals'] ?? 0}', color: SchoolTheme.amber, onTap: onOpenDaily),
            _StatCard(label: 'Early departures', value: '${overview['earlyDepartures'] ?? 0}', color: const Color(0xFF7C3AED), onTap: onOpenDaily),
            _StatCard(label: 'Pending leave', value: '${overview['pendingLeave'] ?? 0}', color: SchoolTheme.primaryBlue, onTap: onOpenLeave),
            _StatCard(label: 'Missing punches', value: '${overview['missingPunches'] ?? 0}', color: const Color(0xFF6366F1), onTap: onOpenDaily),
          ],
        ),
        const SizedBox(height: 20),
        if (depts.isNotEmpty) ...[
          const Text('Department-wise attendance', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final row in depts)
                _WhiteCard(
                  child: SizedBox(
                    width: 220,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(row['department']?.toString() ?? 'Department', style: const TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        Text('Staff ${row['employees']} · Present ${row['present']} · Leave ${row['onLeave']} · Absent ${row['absent']}', style: const TextStyle(color: Color(0xFF64748B), fontSize: 12)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
        ],
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 900;
            final pendingCard = _ListCard(
              title: 'Pending leave approvals',
              empty: 'No pending leave.',
              action: 'Review',
              onAction: onOpenLeave,
              rows: [
                for (final row in pending.take(6))
                  '${row['personName']} · ${leaveTypeLabel(row['leaveType']?.toString())} · ${row['fromDate']} → ${row['toDate']}',
              ],
            );
            final leaveCard = _ListCard(
              title: 'Employees currently on leave',
              empty: 'Nobody is on approved leave today.',
              rows: [
                for (final row in onLeave.take(6)) '${row['personName']} · ${leaveTypeLabel(row['leaveType']?.toString())} until ${row['toDate']}',
              ],
            );
            if (!wide) return Column(children: [pendingCard, const SizedBox(height: 12), leaveCard]);
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: pendingCard), const SizedBox(width: 12), Expanded(child: leaveCard)]);
          },
        ),
        const SizedBox(height: 12),
        _ListCard(
          title: 'Upcoming leaves (14 days)',
          empty: 'No upcoming leave.',
          rows: [
            for (final row in upcoming.take(8)) '${row['personName']} · ${row['fromDate']} (${row['status']})',
          ],
        ),
      ],
    );
  }
}

class _DailyPane extends StatelessWidget {
  const _DailyPane({
    required this.daily,
    required this.day,
    required this.filter,
    required this.query,
    required this.onQuery,
    required this.onFilter,
    required this.onDay,
  });
  final Map<String, dynamic> daily;
  final DateTime day;
  final String filter;
  final String query;
  final ValueChanged<String> onQuery;
  final ValueChanged<String> onFilter;
  final ValueChanged<DateTime> onDay;

  @override
  Widget build(BuildContext context) {
    final rows = (daily['rows'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).where((row) {
      if (filter != 'All' && row['status']?.toString() != filter) return false;
      if (query.trim().isEmpty) return true;
      final hay = '${row['name']} ${row['department']} ${row['designation']} ${row['publicId']}'.toLowerCase();
      return hay.contains(query.trim().toLowerCase());
    }).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Row(
          children: [
            Expanded(child: Text('Daily attendance', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800))),
            TextButton.icon(
              onPressed: () async {
                final picked = await showDatePicker(context: context, initialDate: day, firstDate: DateTime(2020), lastDate: DateTime(2035));
                if (picked != null) onDay(picked);
              },
              icon: const Icon(Icons.event),
              label: Text('${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            _Mini('Present', '${daily['present'] ?? 0}', SchoolTheme.presentGreen),
            _Mini('Absent', '${daily['absent'] ?? 0}', SchoolTheme.absentRed),
            _Mini('On leave', '${daily['onLeave'] ?? 0}', SchoolTheme.leaveOrange),
            _Mini('Late', '${daily['late'] ?? 0}', SchoolTheme.amber),
          ],
        ),
        const SizedBox(height: 12),
        AppTextField(hintText: 'Search employee', prefixIconData: Icons.search, onChanged: onQuery),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final name in const ['All', 'Present', 'Late', 'Absent', 'On Leave', 'Weekly Off', 'Holiday'])
              ChoiceChip(label: Text(name), selected: filter == name, onSelected: (_) => onFilter(name)),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 920) {
              return Column(
                children: [
                  for (final row in rows)
                    Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(row['name']?.toString() ?? 'Employee', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                            Text('${row['publicId'] ?? row['designation'] ?? ''}', style: const TextStyle(color: Color(0xFF64748B), fontSize: 12)),
                            const SizedBox(height: 8),
                            Text('Department: ${row['department'] ?? '—'}'),
                            Text('Check-in: ${_time(row['inTime'])}'),
                            Text('Check-out: ${_time(row['outTime'])}'),
                            Text('Hours: ${_hours(row['workedMinutes'])}'),
                            const SizedBox(height: 8),
                            _StatusChip(row['status']?.toString() ?? ''),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            }
            return _WhiteCard(
              child: AppTableScroll(
                minWidth: 920,
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                  columns: const [
                    DataColumn(label: Text('Employee')),
                    DataColumn(label: Text('Department')),
                    DataColumn(label: Text('Check-in')),
                    DataColumn(label: Text('Check-out')),
                    DataColumn(label: Text('Hours')),
                    DataColumn(label: Text('Status')),
                  ],
                  rows: [
                    for (final row in rows)
                      DataRow(
                        cells: [
                          DataCell(Text('${row['name'] ?? ''}\n${row['publicId'] ?? row['designation'] ?? ''}')),
                          DataCell(Text(row['department']?.toString() ?? '')),
                          DataCell(Text(_time(row['inTime']))),
                          DataCell(Text(_time(row['outTime']))),
                          DataCell(Text(_hours(row['workedMinutes']))),
                          DataCell(_StatusChip(row['status']?.toString() ?? '')),
                        ],
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _MonthlyPane extends StatelessWidget {
  const _MonthlyPane({required this.monthly, required this.month, required this.onMonth});
  final Map<String, dynamic> monthly;
  final DateTime month;
  final ValueChanged<DateTime> onMonth;

  @override
  Widget build(BuildContext context) {
    final days = (monthly['days'] as List? ?? []).map(_dayLabel).toList();
    final employees = (monthly['employees'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Row(
          children: [
            IconButton(onPressed: () => onMonth(DateTime(month.year, month.month - 1)), icon: const Icon(Icons.chevron_left)),
            Text('${_monthName(month.month)} ${month.year}', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            IconButton(onPressed: () => onMonth(DateTime(month.year, month.month + 1)), icon: const Icon(Icons.chevron_right)),
          ],
        ),
        const SizedBox(height: 8),
        const Text('P Present · A Absent · L Leave · HL Half day · WO Weekly off · H Holiday · Lte Late', style: TextStyle(color: Color(0xFF64748B), fontSize: 12)),
        const SizedBox(height: 12),
        _WhiteCard(
          child: AppTableScroll(
            minWidth: 80.0 * (days.length + 2),
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
              columns: [
                const DataColumn(label: Text('Employee')),
                for (final d in days) DataColumn(label: Text(d)),
                const DataColumn(label: Text('%')),
              ],
              rows: [
                for (final row in employees)
                  DataRow(
                    cells: [
                      DataCell(Text('${row['name']}\n${row['department']}')),
                      for (var i = 0; i < days.length; i++)
                        DataCell(Text(
                          _codeAt(row['codes'], i),
                          style: TextStyle(color: _codeColor(_codeAt(row['codes'], i)), fontWeight: FontWeight.w700),
                        )),
                      DataCell(Text('${row['percent'] ?? 0}%')),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CalendarPane extends StatelessWidget {
  const _CalendarPane({required this.calendar, required this.month, required this.onMonth});
  final Map<String, dynamic> calendar;
  final DateTime month;
  final ValueChanged<DateTime> onMonth;

  @override
  Widget build(BuildContext context) {
    final days = (calendar['days'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Row(
          children: [
            IconButton(onPressed: () => onMonth(DateTime(month.year, month.month - 1)), icon: const Icon(Icons.chevron_left)),
            Text('Leave calendar · ${_monthName(month.month)} ${month.year}', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            IconButton(onPressed: () => onMonth(DateTime(month.year, month.month + 1)), icon: const Icon(Icons.chevron_right)),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final row in days)
              SizedBox(
                width: 148,
                child: _WhiteCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_dayLabel(row['day']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                      Text('Approved ${row['approved'] ?? 0} · Pending ${row['pending'] ?? 0}', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                      for (final item in ((row['items'] as List? ?? []).take(3)))
                        Text(
                          item is Map ? '${item['personName']}' : '$item',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _CorrectionsPane extends ConsumerWidget {
  const _CorrectionsPane({required this.rows, required this.onRefresh});
  final List<Map<String, dynamic>> rows;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Text('Attendance corrections', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (rows.isEmpty) const _WhiteCard(child: Text('No correction requests.')),
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _WhiteCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('${row['personName']} · ${row['day']}', style: const TextStyle(fontWeight: FontWeight.w700))),
                      _StatusChip(row['status']?.toString() ?? ''),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text('Requested in ${_time(row['requestedIn'])} · out ${_time(row['requestedOut'])}'),
                  if ((row['reason']?.toString() ?? '').isNotEmpty) Text('Reason: ${row['reason']}'),
                  if (row['status'] == 'Pending') ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        FilledButton(
                          onPressed: () => _decide(context, ref, row, 'Approved'),
                          child: const Text('Approve'),
                        ),
                        OutlinedButton(
                          onPressed: () => _decide(context, ref, row, 'Rejected'),
                          child: const Text('Reject'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _decide(BuildContext context, WidgetRef ref, Map<String, dynamic> row, String status) async {
    final remarks = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('$status correction'),
        content: AppTextField(label: 'Remarks', controller: remarks, maxLines: 2),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Close')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(apiProvider).hrmDecideCorrection(row['id'].toString(), status, remarks.text.trim());
      await onRefresh();
    } catch (err) {
      if (context.mounted) showMessage(context, errorText(err));
    }
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value, required this.color, this.onTap});
  final String label;
  final String value;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 180,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE2E8F0))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12)),
            const SizedBox(height: 8),
            Text(value, style: TextStyle(color: color, fontSize: 28, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini(this.label, this.value, this.color);
  final String label;
  final String value;
  final Color color;
  @override
  Widget build(BuildContext context) {
    return Chip(label: Text('$label $value', style: TextStyle(color: color, fontWeight: FontWeight.w700)), backgroundColor: color.withValues(alpha: 0.08));
  }
}

class _WhiteCard extends StatelessWidget {
  const _WhiteCard({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE2E8F0))),
      child: child,
    );
  }
}

class _ListCard extends StatelessWidget {
  const _ListCard({required this.title, required this.empty, required this.rows, this.action, this.onAction});
  final String title;
  final String empty;
  final List<String> rows;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) {
    return _WhiteCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800))),
              if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
            ],
          ),
          if (rows.isEmpty) Text(empty, style: const TextStyle(color: Color(0xFF64748B))) else ...[for (final row in rows) Padding(padding: const EdgeInsets.only(top: 8), child: Text(row))],
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip(this.status);
  final String status;
  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'Present' => SchoolTheme.presentGreen,
      'Late' => SchoolTheme.amber,
      'Absent' => SchoolTheme.absentRed,
      'On Leave' || 'Approved' => SchoolTheme.leaveOrange,
      'Pending' => SchoolTheme.primaryBlue,
      'Rejected' => SchoolTheme.absentRed,
      _ => const Color(0xFF64748B),
    };
    return Chip(label: Text(status, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 11)), backgroundColor: color.withValues(alpha: 0.12), visualDensity: VisualDensity.compact);
  }
}

List<Map<String, dynamic>> _maps(Object? raw) {
  if (raw is! List) return const [];
  return [
    for (final item in raw)
      if (item is Map) Map<String, dynamic>.from(item),
  ];
}

String _dayLabel(Object? item) {
  if (item is List && item.length >= 3) {
    return item[2].toString().padLeft(2, '0');
  }
  if (item is Map) {
    final day = item['day'] ?? item['date'] ?? item['value'];
    if (day != null) return _dayLabel(day);
  }
  final text = item?.toString() ?? '';
  final iso = RegExp(r'(\d{4})-(\d{2})-(\d{2})').firstMatch(text);
  if (iso != null) return iso.group(3)!;
  if (text.length >= 10) return text.substring(8, 10);
  return text.padLeft(2, '0');
}

String _time(Object? raw) {
  if (raw == null) return '—';
  final text = raw.toString();
  if (text.length >= 5) return text.substring(0, 5);
  return text;
}

String _codeAt(Object? raw, int index) {
  if (raw is! List || index < 0 || index >= raw.length) return '—';
  final value = raw[index]?.toString() ?? '';
  return value.isEmpty ? '—' : value;
}

String _hours(Object? raw) {
  final minutes = raw is num ? raw.toInt() : int.tryParse('$raw') ?? 0;
  if (minutes <= 0) return '—';
  return '${minutes ~/ 60}h ${minutes % 60}m';
}

String _monthName(int month) {
  const names = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  return names[(month - 1).clamp(0, 11)];
}

Color _codeColor(String code) {
  return switch (code) {
    'P' => SchoolTheme.presentGreen,
    'A' => SchoolTheme.absentRed,
    'L' || 'HL' => SchoolTheme.leaveOrange,
    'WO' || 'H' => const Color(0xFF94A3B8),
    'Lte' => SchoolTheme.amber,
    _ => const Color(0xFF334155),
  };
}

class _ManageFields extends ConsumerStatefulWidget {
  const _ManageFields({required this.policies, required this.announcements, required this.onSaved});

  final List<Map<String, dynamic>> policies;
  final List<Map<String, dynamic>> announcements;
  final Future<void> Function() onSaved;

  @override
  ConsumerState<_ManageFields> createState() => _ManageFieldsState();
}

class _ManageFieldsState extends ConsumerState<_ManageFields> {
  String? selected;
  final typeName = TextEditingController();
  final days = TextEditingController();
  final title = TextEditingController();
  final message = TextEditingController();
  bool savingType = false;
  bool savingNote = false;

  @override
  void initState() {
    super.initState();
    _fillFirst();
  }

  @override
  void didUpdateWidget(covariant _ManageFields oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (selected == null) _fillFirst();
  }

  void _fillFirst() {
    if (widget.policies.isEmpty) return;
    final row = widget.policies.first;
    selected = row['name']?.toString();
    typeName.text = selected ?? '';
    days.text = '${row['days'] ?? ''}';
  }

  void _pick(String? name) {
    final row = widget.policies.cast<Map<String, dynamic>?>().firstWhere(
          (item) => item?['name'] == name,
          orElse: () => null,
        );
    setState(() {
      selected = name;
      if (row != null) {
        typeName.text = row['name']?.toString() ?? '';
        days.text = '${row['days'] ?? ''}';
      }
    });
  }

  @override
  void dispose() {
    typeName.dispose();
    days.dispose();
    title.dispose();
    message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final names = [for (final row in widget.policies) row['name']?.toString() ?? ''].where((name) => name.isNotEmpty).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Leave manage', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Choose a leave type and set how many days each employee receives. Employees see this count on their leave form and charts.'),
                const SizedBox(height: 12),
                if (names.isNotEmpty)
                  AppDropdownField<String>(
                    label: 'Leave type',
                    value: names.contains(selected) ? selected : names.first,
                    prefixIconData: Icons.beach_access_outlined,
                    items: [
                      for (final name in names) DropdownMenuItem(value: name, child: Text(name)),
                    ],
                    onChanged: savingType ? null : _pick,
                  ),
                const AppFormFieldGap(height: 12),
                AppTextField(label: 'Leave type name', controller: typeName, hintText: 'Sick, Paternity, Maternity', prefixIconData: Icons.edit_outlined),
                const AppFormFieldGap(height: 12),
                AppTextField(label: 'Days provided', controller: days, keyboardType: TextInputType.number, prefixIconData: Icons.calendar_view_day_outlined),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton(
                    onPressed: savingType
                        ? null
                        : () async {
                            final count = int.tryParse(days.text.trim());
                            if (typeName.text.trim().length < 2 || count == null) {
                              showMessage(context, 'Enter a leave type and the number of days');
                              return;
                            }
                            setState(() => savingType = true);
                            try {
                              await ref.read(apiProvider).saveLeavePolicy(typeName.text.trim(), count);
                              if (context.mounted) showMessage(context, 'Leave days saved');
                              await widget.onSaved();
                            } catch (err) {
                              if (context.mounted) showMessage(context, errorText(err));
                            } finally {
                              if (mounted) setState(() => savingType = false);
                            }
                          },
                    child: Text(savingType ? 'Saving...' : 'Save leave days'),
                  ),
                ),
                const SizedBox(height: 12),
                for (final row in widget.policies)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(row['name']?.toString() ?? ''),
                    trailing: Text('${row['days']} days'),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text('Announcement', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppTextField(label: 'Title', controller: title, prefixIconData: Icons.title),
                const AppFormFieldGap(height: 12),
                AppTextField(label: 'Message', controller: message, minLines: 2, maxLines: 4, prefixIconData: Icons.campaign_outlined),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton(
                    onPressed: savingNote
                        ? null
                        : () async {
                            if (title.text.trim().isEmpty || message.text.trim().isEmpty) {
                              showMessage(context, 'Announcement title and message are required');
                              return;
                            }
                            setState(() => savingNote = true);
                            try {
                              await ref.read(apiProvider).addHrmAnnouncement(title.text.trim(), message.text.trim());
                              title.clear();
                              message.clear();
                              if (context.mounted) showMessage(context, 'Announcement published');
                              await widget.onSaved();
                            } catch (err) {
                              if (context.mounted) showMessage(context, errorText(err));
                            } finally {
                              if (mounted) setState(() => savingNote = false);
                            }
                          },
                    child: Text(savingNote ? 'Publishing...' : 'Publish'),
                  ),
                ),
                const SizedBox(height: 8),
                if (widget.announcements.isEmpty) const Text('No announcements yet.'),
                for (final row in widget.announcements)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(row['title']?.toString() ?? ''),
                    subtitle: Text(row['body']?.toString() ?? ''),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}


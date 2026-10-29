import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../widgets.dart';
import 'hrm_leave_pane.dart';
import 'hrm_performance_pane.dart';

class HrmPage extends ConsumerStatefulWidget {
  const HrmPage({super.key, this.section = 'home'});

  final String section;

  static const sectionSlugs = <String, String>{
    'home': 'Home',
    'attendance': 'Attendance',
    'leave': 'Leave',
    'inbox': 'Inbox',
    'performance': 'Performance',
    'expenses': 'Expenses & Travel',
    'apps': 'Apps',
    'holiday': 'Holiday',
    'approver': 'Approver',
  };

  static String slugForTab(String tab) {
    for (final entry in sectionSlugs.entries) {
      if (entry.value == tab) return entry.key;
    }
    return 'home';
  }

  @override
  ConsumerState<HrmPage> createState() => _HrmPageState();
}

class _HrmPageState extends ConsumerState<HrmPage> {
  int tab = 0;
  bool approver = false;
  bool loading = true;
  String? error;
  Map<String, dynamic> home = {};
  Map<String, dynamic> board = {};
  Map<String, dynamic> leave = {};
  Map<String, dynamic> inbox = {};
  Map<String, dynamic> approvals = {};
  List<Map<String, dynamic>> holidays = [];
  List<Map<String, dynamic>> reviews = [];
  Map<String, dynamic> objectivesBoard = {};

  List<String> get tabs => [
        'Home',
        'Attendance',
        'Leave',
        'Inbox',
        'Performance',
        'Expenses & Travel',
        'Apps',
        'Holiday',
        if (approver) 'Approver',
      ];

  @override
  void initState() {
    super.initState();
    loadHome();
  }

  @override
  void didUpdateWidget(covariant HrmPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.section != widget.section) {
      openSection(widget.section);
    }
  }

  int _indexForSection(String slug) {
    final label = HrmPage.sectionSlugs[slug.toLowerCase()] ?? 'Home';
    final index = tabs.indexOf(label);
    return index >= 0 ? index : 0;
  }

  Future<void> openSection(String slug) => openTab(_indexForSection(slug));

  Future<void> loadHome() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final loaded = await ref.read(apiProvider).hrmHome();
      if (!mounted) return;
      setState(() {
        home = loaded;
        approver = loaded['approver'] == true;
        holidays = (loaded['holidays'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
        loading = false;
      });
      await openSection(widget.section);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        loading = false;
      });
    }
  }

  Future<void> openTab(int index) async {
    setState(() {
      tab = index;
      error = null;
    });
    final api = ref.read(apiProvider);
    try {
      switch (tabs[index]) {
        case 'Attendance':
          board = await api.hrmAttendance();
          leave = await api.hrmLeave();
        case 'Leave':
          leave = await api.hrmLeave();
        case 'Inbox':
          inbox = await api.hrmInbox();
        case 'Performance':
          reviews = await api.hrmReviews();
          objectivesBoard = await api.hrmObjectives();
        case 'Holiday':
          holidays = await api.hrmHolidays();
        case 'Approver':
          approvals = await api.hrmApprovals();
        case 'Home':
          home = await api.hrmHome();
          approver = home['approver'] == true;
      }
      if (mounted) setState(() {});
    } catch (err) {
      if (mounted) setState(() => error = errorText(err));
    }
  }

  Future<String?> pickDate(String current) async {
    final initial = DateTime.tryParse(current) ?? DateTime.now();
    final picked = await showDatePicker(context: context, initialDate: initial, firstDate: DateTime(2020), lastDate: DateTime(2035));
    if (picked == null) return null;
    final month = picked.month.toString().padLeft(2, '0');
    final day = picked.day.toString().padLeft(2, '0');
    return '${picked.year}-$month-$day';
  }

  @override
  Widget build(BuildContext context) {
    final sectionTitle = tab < tabs.length ? tabs[tab] : 'Home';
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F8),
      appBar: fairylandAppBar(context, title: 'HRM · $sectionTitle'),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                _HrmTopNav(
                  current: sectionTitle,
                  onSelect: (label) {
                    final slug = HrmPage.slugForTab(label);
                    context.go('/hrm/$slug');
                  },
                ),
                if (error != null) Padding(padding: const EdgeInsets.all(12), child: Text(error!)),
                Expanded(child: _body()),
              ],
            ),
    );
  }

  Widget _body() {
    return switch (tabs[tab]) {
      'Attendance' => _AttendancePane(board: board, leave: leave, onRefresh: () => openTab(tab), onDate: pickDate),
      'Leave' => HrmLeavePane(leave: leave, onRefresh: () => openTab(tab), onDate: pickDate),
      'Inbox' => _InboxPane(inbox: inbox),
      'Performance' => HrmPerformancePane(board: objectivesBoard, reviews: reviews, onRefresh: () => openTab(tab), onDate: pickDate),
      'Expenses & Travel' => const _ExpensesPane(),
      'Apps' => _AppsPane(onOpen: (name) {
          final slug = HrmPage.slugForTab(name);
          context.go('/hrm/$slug');
        }),
      'Holiday' => _HolidayPane(holidays: holidays, canAdd: approver, onRefresh: () => openTab(tab), onDate: pickDate),
      'Approver' => _ApproverPane(approvals: approvals, onRefresh: () => openTab(tab)),
      _ => _HomePane(home: home, onRefresh: () => openTab(0), onDate: pickDate),
    };
  }
}

class _HrmTopNav extends StatelessWidget {
  const _HrmTopNav({required this.current, required this.onSelect});

  final String current;
  final ValueChanged<String> onSelect;

  static const items = ['Attendance', 'Leave', 'Performance', 'Expenses & Travel', 'Apps'];

  @override
  Widget build(BuildContext context) {
    final highlighted = items.contains(current) ? current : 'Apps';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final label in items)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: InkWell(
                  onTap: () => onSelect(label),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
                    child: Column(
                      children: [
                        Text(
                          label.toUpperCase(),
                          style: TextStyle(
                            fontSize: 12,
                            letterSpacing: 0.6,
                            fontWeight: highlighted == label ? FontWeight.w700 : FontWeight.w500,
                            color: highlighted == label ? const Color(0xFF2E7D5B) : const Color(0xFF6B7280),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(height: 2, width: 28, color: highlighted == label ? const Color(0xFF2E7D5B) : Colors.transparent),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ExpensesPane extends StatelessWidget {
  const _ExpensesPane();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Text('Expenses & Travel will be added here.'),
    );
  }
}

class _HomePane extends ConsumerWidget {
  const _HomePane({required this.home, required this.onRefresh, required this.onDate});

  final Map<String, dynamic> home;
  final Future<void> Function() onRefresh;
  final Future<String?> Function(String current) onDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balances = (home['balances'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final announcements = (home['announcements'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final posts = (home['posts'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final holidays = (home['holidays'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    return _Frame(
      children: [
        _Panel(
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: const Color(0xFF0E6B56),
                child: Text(_initials(home['employeeName']?.toString() ?? ''), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(home['employeeName']?.toString() ?? 'Teacher', style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 4),
                    Text('In ${home['inTime'] ?? '—'}   ·   Out ${home['outTime'] ?? '—'}'),
                    Text('${home['inboxPending'] ?? 0} waiting in the inbox', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton(onPressed: () => context.push('/hrm/clock-in'), child: const Text('Clock-In')),
            OutlinedButton(onPressed: () => _clock(context, ref, false), child: const Text('Web Clock-Out')),
            OutlinedButton(onPressed: () => _wfh(context, ref), child: const Text('Work From Home')),
          ],
        ),
        const SizedBox(height: 16),
        const _Heading('Announcements'),
        _Panel(
          child: announcements.isEmpty
              ? const Text('No announcements yet.')
              : Column(
                  children: [
                    for (final item in announcements)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(item['title']?.toString() ?? ''),
                        subtitle: Text('${item['body'] ?? ''}\n${item['authorName'] ?? ''}'),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 16),
        const _Heading('Leave balances'),
        _BalanceRings(balances: balances),
        const SizedBox(height: 16),
        const _Heading('Holidays'),
        _Panel(
          child: holidays.isEmpty
              ? const Text('No holidays yet.')
              : Column(
                  children: [
                    for (final item in holidays)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.event_outlined, color: Color(0xFF0E6B56)),
                        title: Text(item['reason']?.toString() ?? ''),
                        subtitle: Text(item['holidayDate']?.toString() ?? ''),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 16),
        const _Heading('Post'),
        _Panel(child: _PostBox(onRefresh: onRefresh)),
        for (final item in posts)
          Card(
            margin: const EdgeInsets.only(top: 8),
            child: ListTile(title: Text(item['authorName']?.toString() ?? ''), subtitle: Text('${item['body'] ?? ''}\n${formatWhen(item['createdAt'])}')),
          ),
      ],
    );
  }

  Future<void> _clock(BuildContext context, WidgetRef ref, bool clockIn) async {
    try {
      if (clockIn) {
        await context.push('/hrm/clock-in');
        await onRefresh();
        return;
      }
      await ref.read(apiProvider).hrmClockOut();
      await onRefresh();
    } catch (err) {
      if (context.mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> _wfh(BuildContext context, WidgetRef ref) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _WfhDialog(onDate: onDate),
    );
    if (saved == true) await onRefresh();
  }
}

class _PostBox extends ConsumerStatefulWidget {
  const _PostBox({required this.onRefresh});

  final Future<void> Function() onRefresh;

  @override
  ConsumerState<_PostBox> createState() => _PostBoxState();
}

class _PostBoxState extends ConsumerState<_PostBox> {
  final post = TextEditingController();

  @override
  void dispose() {
    post.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(label: 'Write your post here', controller: post, maxLines: 3, prefixIconData: Icons.edit_outlined),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: () async {
            if (post.text.trim().isEmpty) {
              showMessage(context, 'Write a post');
              return;
            }
            try {
              await ref.read(apiProvider).addHrmPost(post.text.trim());
              post.clear();
              await widget.onRefresh();
            } catch (err) {
              if (context.mounted) showMessage(context, errorText(err));
            }
          },
          child: const Text('Share'),
        ),
      ],
    );
  }
}

class _AttendancePane extends ConsumerStatefulWidget {
  const _AttendancePane({required this.board, required this.leave, required this.onRefresh, required this.onDate});

  final Map<String, dynamic> board;
  final Map<String, dynamic> leave;
  final Future<void> Function() onRefresh;
  final Future<String?> Function(String current) onDate;

  @override
  ConsumerState<_AttendancePane> createState() => _AttendancePaneState();
}

class _AttendancePaneState extends ConsumerState<_AttendancePane> {
  int logSectionTab = 0;
  String statsRange = 'Last Week';
  DateTime? monthFilter;
  bool use24Hour = false;

  @override
  Widget build(BuildContext context) {
    final logs = (widget.board['logs'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final requests = (widget.board['requests'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final logByDay = {for (final row in logs) _dayKeyFromRow(row): row};
    final leaveDays = _leaveDaysByDate(widget.leave);
    final days = _buildDayList(logByDay, leaveDays, monthFilter);
    final clockedIn = widget.board['inTime'] != null && widget.board['outTime'] == null;

    return _Frame(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 900;
            final cards = [
              _KekaStatsCard(
                range: statsRange,
                onRange: (v) => setState(() => statsRange = v),
                logs: logs,
                teamHours: widget.board['teamAvgHours']?.toString(),
                teamOnTime: widget.board['teamOnTimePercent'] is num ? (widget.board['teamOnTimePercent'] as num).round() : null,
              ),
              _KekaTimingsCard(todayRow: _todayAttendance(logs)),
              _KekaActionsCard(
                clockedIn: clockedIn,
                onClockIn: () => context.push('/hrm/clock-in'),
                onClockOut: () => _clock(ref, clockIn: false),
                onWfh: () async {
                  final saved = await showDialog<bool>(context: context, builder: (context) => _WfhDialog(onDate: widget.onDate));
                  if (saved == true) await widget.onRefresh();
                },
              ),
            ];
            if (wide) {
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [for (final card in cards) Expanded(child: Padding(padding: const EdgeInsets.only(right: 12), child: card))],
                ),
              );
            }
            return Column(
              children: [for (final card in cards) Padding(padding: const EdgeInsets.only(bottom: 12), child: card)],
            );
          },
        ),
        const SizedBox(height: 16),
        _KekaLogSectionHeader(
          tab: logSectionTab,
          use24Hour: use24Hour,
          onTab: (i) => setState(() => logSectionTab = i),
          onToggle24: () => setState(() => use24Hour = !use24Hour),
        ),
        const SizedBox(height: 8),
        if (logSectionTab == 0) ...[
          _KekaPeriodFilters(
            monthFilter: monthFilter,
            onDays30: () => setState(() => monthFilter = null),
            onMonth: (m) => setState(() => monthFilter = m),
          ),
          const SizedBox(height: 8),
          _Panel(
            child: days.isEmpty
                ? const Text('No days in this period.')
                : _KekaAttendanceLogTable(days: days, use24Hour: use24Hour),
          ),
        ] else if (logSectionTab == 1)
          _Panel(child: _KekaCalendar(logByDay: logByDay, leaveDays: leaveDays, month: monthFilter ?? DateTime(DateTime.now().year, DateTime.now().month, 1)))
        else
          _Panel(
            child: requests.isEmpty
                ? const Text('No attendance requests yet.')
                : Column(
                    children: [
                      for (final row in requests)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text('Work from home · ${row['fromDate']} to ${row['toDate']}'),
                          subtitle: Text('${row['note'] ?? ''} · ${row['status']}'),
                        ),
                    ],
                  ),
          ),
      ],
    );
  }

  Future<void> _clock(WidgetRef ref, {required bool clockIn}) async {
    try {
      if (clockIn) {
        await context.push('/hrm/clock-in');
        await widget.onRefresh();
        return;
      }
      await ref.read(apiProvider).hrmClockOut();
      await widget.onRefresh();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }
}

String _todayKey() {
  final today = DateTime.now();
  return '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
}

bool _isTodayRow(Map<String, dynamic> row) => (row['day']?.toString() ?? '').startsWith(_todayKey());

Map<String, dynamic>? _todayAttendance(List<Map<String, dynamic>> logs) {
  for (final row in logs) {
    if (_isTodayRow(row)) return row;
  }
  return null;
}

int _rowWorkedMinutes(Map<String, dynamic> row) {
  final worked = row['workedMinutes'];
  if (worked is num) return worked.round();
  return 0;
}

const _shiftStartMin = 10 * 60;
const _shiftSpanMin = 9 * 60;

class _KekaDayEntry {
  _KekaDayEntry({required this.date, this.attendance, this.leaveLabel, this.weeklyOff = false});

  final DateTime date;
  final Map<String, dynamic>? attendance;
  final String? leaveLabel;
  final bool weeklyOff;
}

String _dayKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _dayKeyFromRow(Map<String, dynamic> row) {
  final raw = row['day']?.toString() ?? '';
  final parsed = DateTime.tryParse(raw);
  if (parsed != null) return _dayKey(parsed.toLocal());
  return raw.length >= 10 ? raw.substring(0, 10) : raw;
}

Map<String, String> _leaveDaysByDate(Map<String, dynamic> leave) {
  final map = <String, String>{};
  for (final key in ['pending', 'history']) {
    for (final item in leave[key] as List? ?? []) {
      final row = Map<String, dynamic>.from(item as Map);
      final status = row['status']?.toString() ?? '';
      if (status != 'Approved' && status != 'Pending') continue;
      final from = DateTime.tryParse(row['fromDate']?.toString() ?? '');
      final to = DateTime.tryParse(row['toDate']?.toString() ?? '');
      if (from == null || to == null) continue;
      final label = row['leaveType']?.toString() ?? 'Leave';
      for (var d = from; !d.isAfter(to); d = d.add(const Duration(days: 1))) {
        map[_dayKey(d)] = label;
      }
    }
  }
  return map;
}

List<_KekaDayEntry> _buildDayList(Map<String, Map<String, dynamic>> logByDay, Map<String, String> leaveDays, DateTime? monthFilter) {
  final now = DateTime.now();
  final list = <_KekaDayEntry>[];
  DateTime start;
  DateTime end;
  if (monthFilter == null) {
    end = DateTime(now.year, now.month, now.day);
    start = end.subtract(const Duration(days: 29));
  } else {
    start = DateTime(monthFilter.year, monthFilter.month, 1);
    end = DateTime(monthFilter.year, monthFilter.month + 1, 0);
    if (end.isAfter(DateTime(now.year, now.month, now.day))) {
      end = DateTime(now.year, now.month, now.day);
    }
  }
  for (var date = end; !date.isBefore(start); date = date.subtract(const Duration(days: 1))) {
    final key = _dayKey(date);
    final leaveLabel = leaveDays[key];
    final weeklyOff = date.weekday == DateTime.sunday;
    list.add(
      _KekaDayEntry(
        date: date,
        attendance: logByDay[key],
        leaveLabel: leaveLabel,
        weeklyOff: weeklyOff && leaveLabel == null,
      ),
    );
  }
  return list;
}

int? _parseTimeMinutes(String? time) {
  if (time == null || time.isEmpty || time == '—') return null;
  final parts = time.split(':');
  if (parts.length < 2) return null;
  final h = int.tryParse(parts[0]) ?? 0;
  final m = int.tryParse(parts[1]) ?? 0;
  return h * 60 + m;
}

String _formatLate(String? inTime) {
  final inMin = _parseTimeMinutes(inTime);
  if (inMin == null || inMin <= _shiftStartMin) return 'On time';
  final lateMin = inMin - _shiftStartMin;
  final h = lateMin ~/ 60;
  final m = lateMin % 60;
  final s = 0;
  return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')} late';
}

List<Map<String, dynamic>> _logsInRange(List<Map<String, dynamic>> logs, int days) {
  final cutoff = DateTime.now().subtract(Duration(days: days));
  return logs.where((row) {
    final parsed = DateTime.tryParse(row['day']?.toString() ?? '');
    return parsed != null && !parsed.isBefore(cutoff);
  }).toList();
}

class _KekaStatsCard extends StatelessWidget {
  const _KekaStatsCard({
    required this.range,
    required this.onRange,
    required this.logs,
    required this.teamHours,
    required this.teamOnTime,
  });

  final String range;
  final ValueChanged<String> onRange;
  final List<Map<String, dynamic>> logs;
  final String? teamHours;
  final int? teamOnTime;

  @override
  Widget build(BuildContext context) {
    final days = range == 'Last Week' ? 7 : 30;
    final slice = _logsInRange(logs, days);
    final totalMin = slice.fold<int>(0, (s, r) => s + _rowWorkedMinutes(r));
    final dayCount = slice.isEmpty ? 1 : slice.length;
    final avg = formatHoursMinutes(totalMin ~/ dayCount);
    var onTime = 0;
    for (final row in slice) {
      final inMin = _parseTimeMinutes(row['inTime']?.toString());
      if (inMin != null && inMin <= _shiftStartMin) onTime++;
    }
    final onTimePct = slice.isEmpty ? 0 : ((onTime / slice.length) * 100).round();

    return _KekaSurface(
      title: 'Attendance Stats',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: DropdownButton<String>(
              value: range,
              isDense: true,
              underline: const SizedBox.shrink(),
              items: const [
                DropdownMenuItem(value: 'Last Week', child: Text('Last Week')),
                DropdownMenuItem(value: 'Last 30 Days', child: Text('Last 30 Days')),
              ],
              onChanged: (v) {
                if (v != null) onRange(v);
              },
            ),
          ),
          const SizedBox(height: 8),
          const Row(
            children: [
              Expanded(child: SizedBox()),
              SizedBox(width: 88, child: Text('AVG HRS / DAY', textAlign: TextAlign.right, style: TextStyle(fontSize: 10, color: Color(0xFF9CA3AF), letterSpacing: 0.4))),
              SizedBox(width: 88, child: Text('ON TIME ARRIVAL', textAlign: TextAlign.right, style: TextStyle(fontSize: 10, color: Color(0xFF9CA3AF), letterSpacing: 0.4))),
            ],
          ),
          const SizedBox(height: 8),
          _KekaStatRow(icon: Icons.person, iconColor: const Color(0xFFF59E0B), label: 'Me', hours: avg, onTimePct: onTimePct),
          const Divider(height: 16),
          _KekaStatRow(icon: Icons.groups, iconColor: const Color(0xFF3B82F6), label: 'My Team', hours: teamHours, onTimePct: teamOnTime),
        ],
      ),
    );
  }
}

class _KekaStatRow extends StatelessWidget {
  const _KekaStatRow({required this.icon, required this.iconColor, required this.label, required this.hours, required this.onTimePct});

  final IconData icon;
  final Color iconColor;
  final String label;
  final String? hours;
  final int? onTimePct;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(radius: 16, backgroundColor: iconColor.withValues(alpha: 0.15), child: Icon(icon, size: 18, color: iconColor)),
        const SizedBox(width: 10),
        Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
        SizedBox(width: 88, child: Text(hours == null || hours!.isEmpty ? '—' : hours!, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700))),
        SizedBox(
          width: 88,
          child: Text(
            onTimePct == null ? '—' : '$onTimePct%',
            textAlign: TextAlign.right,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _KekaTimingsCard extends StatelessWidget {
  const _KekaTimingsCard({required this.todayRow});

  final Map<String, dynamic>? todayRow;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    const weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final worked = todayRow == null ? 0 : _rowWorkedMinutes(todayRow!);
    final progress = (worked / _shiftSpanMin).clamp(0.0, 1.0);

    return _KekaSurface(
      title: 'Timings',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < 7; i++)
                CircleAvatar(
                  radius: 14,
                  backgroundColor: i == now.weekday - 1 ? const Color(0xFF2DD4BF) : const Color(0xFFF3F4F6),
                  child: Text(
                    weekdays[i],
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: i == now.weekday - 1 ? Colors.white : const Color(0xFF6B7280),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          const Text('Today (10:00 AM - 7:00 PM)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: progress, minHeight: 10, backgroundColor: const Color(0xFFE5E7EB), color: const Color(0xFF67E8F9)),
          ),
          const SizedBox(height: 8),
          Text('Duration: ${formatHoursMinutes(worked)}', style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
        ],
      ),
    );
  }
}

class _KekaActionsCard extends StatefulWidget {
  const _KekaActionsCard({required this.clockedIn, required this.onClockIn, required this.onClockOut, required this.onWfh});

  final bool clockedIn;
  final VoidCallback onClockIn;
  final VoidCallback onClockOut;
  final VoidCallback onWfh;

  @override
  State<_KekaActionsCard> createState() => _KekaActionsCardState();
}

class _KekaActionsCardState extends State<_KekaActionsCard> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final time = TimeOfDay.fromDateTime(now);
    final clock = MaterialLocalizations.of(context).formatTimeOfDay(time);

    return _KekaSurface(
      title: 'Actions',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(clock, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
          Text('${weekdays[now.weekday - 1]}, ${now.day} ${_monthsShort(now.month)} ${now.year}', style: const TextStyle(color: Color(0xFF6B7280))),
          const SizedBox(height: 12),
          _KekaActionLink(
            icon: Icons.language,
            label: widget.clockedIn ? 'Web Clock-Out' : 'Web Clock-In',
            onTap: widget.clockedIn ? widget.onClockOut : widget.onClockIn,
          ),
          _KekaActionLink(icon: Icons.home_outlined, label: 'Work From Home', onTap: widget.onWfh),
          _KekaActionLink(icon: Icons.location_on_outlined, label: 'On Duty', onTap: () => showMessage(context, 'On Duty requests coming soon')),
          _KekaActionLink(icon: Icons.timelapse, label: 'Partial Day Request', onTap: () => context.go('/hrm/leave')),
          _KekaActionLink(icon: Icons.policy_outlined, label: 'Attendance Policy', onTap: () => showMessage(context, 'Shift: 10:00 AM - 7:00 PM (9 hours).')),
        ],
      ),
    );
  }

  String _monthsShort(int m) {
    const names = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return names[m - 1];
  }
}

class _KekaActionLink extends StatelessWidget {
  const _KekaActionLink({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Icon(icon, size: 16, color: const Color(0xFF2E7D5B)),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(color: Color(0xFF2E7D5B), fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}

class _KekaSurface extends StatelessWidget {
  const _KekaSurface({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide(color: Colors.grey.shade200)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _KekaLogSectionHeader extends StatelessWidget {
  const _KekaLogSectionHeader({required this.tab, required this.use24Hour, required this.onTab, required this.onToggle24});

  final int tab;
  final bool use24Hour;
  final ValueChanged<int> onTab;
  final VoidCallback onToggle24;

  @override
  Widget build(BuildContext context) {
    const labels = ['Attendance Log', 'Calendar', 'Attendance Requests'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(child: Text('Logs & Requests', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
            Text('24 hour format', style: Theme.of(context).textTheme.bodySmall),
            Switch(value: use24Hour, onChanged: (_) => onToggle24()),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var i = 0; i < labels.length; i++)
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: InkWell(
                  onTap: () => onTab(i),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(labels[i], style: TextStyle(fontWeight: tab == i ? FontWeight.w700 : FontWeight.w500, color: tab == i ? const Color(0xFF2E7D5B) : const Color(0xFF6B7280))),
                      const SizedBox(height: 4),
                      Container(height: 2, width: 80, color: tab == i ? const Color(0xFF2E7D5B) : Colors.transparent),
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

class _KekaPeriodFilters extends StatelessWidget {
  const _KekaPeriodFilters({required this.monthFilter, required this.onDays30, required this.onMonth});

  final DateTime? monthFilter;
  final VoidCallback onDays30;
  final ValueChanged<DateTime> onMonth;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final months = [for (var i = 0; i < 6; i++) DateTime(now.year, now.month - i, 1)];

    return Row(
      children: [
        const Text('Last 30 Days', style: TextStyle(fontWeight: FontWeight.w600)),
        const Spacer(),
        Flexible(
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              _KekaChip(label: '30 DAYS', selected: monthFilter == null, onTap: onDays30),
              for (final m in months)
                _KekaChip(
                  label: formatMonthChip(m),
                  selected: monthFilter != null && monthFilter!.year == m.year && monthFilter!.month == m.month,
                  onTap: () => onMonth(m),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _KekaChip extends StatelessWidget {
  const _KekaChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFF2E7D5B) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4), side: BorderSide(color: Colors.grey.shade300)),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: selected ? Colors.white : const Color(0xFF2E7D5B))),
        ),
      ),
    );
  }
}

class _KekaAttendanceLogTable extends StatelessWidget {
  const _KekaAttendanceLogTable({required this.days, required this.use24Hour});

  final List<_KekaDayEntry> days;
  final bool use24Hour;

  @override
  Widget build(BuildContext context) {
    final header = Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700, color: Colors.grey.shade700, letterSpacing: 0.5);
    return AppTableScroll(
      minWidth: 920,
      child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  SizedBox(width: 110, child: Text('DATE', style: header)),
                  SizedBox(width: 220, child: Text('ATTENDANCE VISUAL', style: header)),
                  SizedBox(width: 90, child: Text('BREAK TAKEN', style: header)),
                  SizedBox(width: 100, child: Text('GROSS HOURS', style: header)),
                  SizedBox(width: 120, child: Text('ARRIVAL', style: header)),
                  SizedBox(width: 48, child: Text('LOG', style: header)),
                ],
              ),
            ),
            const Divider(height: 1),
            for (final day in days) _KekaLogRow(entry: day, use24Hour: use24Hour),
          ],
        ),
    );
  }
}

class _KekaLogRow extends StatelessWidget {
  const _KekaLogRow({required this.entry, required this.use24Hour});

  final _KekaDayEntry entry;
  final bool use24Hour;

  @override
  Widget build(BuildContext context) {
    if (entry.leaveLabel != null) {
      return _KekaSpecialRow(
        date: entry.date,
        bg: const Color(0xFFF3E8FF),
        tag: 'LEAVE',
        tagColor: const Color(0xFF7C3AED),
        subtitle: entry.leaveLabel!,
      );
    }
    if (entry.weeklyOff) {
      return _KekaSpecialRow(
        date: entry.date,
        bg: const Color(0xFFF5F0E6),
        tag: 'W-OFF',
        tagColor: const Color(0xFF92400E),
        subtitle: 'Full day Weekly-off',
      );
    }

    final row = entry.attendance;
    final worked = row == null ? 0 : _rowWorkedMinutes(row);
    final inTime = row?['inTime']?.toString();
    final lateText = row == null ? '—' : _formatLate(inTime);
    final inMin = _parseTimeMinutes(inTime);
    final lateMin = inMin == null ? 0 : (inMin - _shiftStartMin).clamp(0, 999);
    final showTurtle = lateMin >= 30;

    return Container(
      color: _isTodayKey(_dayKey(entry.date)) ? const Color(0xFFE7F3EE).withValues(alpha: 0.4) : null,
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(width: 110, child: Text(formatKekaDate(entry.date), style: const TextStyle(fontWeight: FontWeight.w600))),
          SizedBox(width: 220, child: _KekaTimelineVisual(inTime: inTime, outTime: row?['outTime']?.toString(), workedMinutes: worked)),
          const SizedBox(width: 90, child: Text('0h 0m')),
          SizedBox(width: 100, child: Text(row == null ? '—' : formatHoursMinutes(worked))),
          SizedBox(
            width: 120,
            child: Row(
              children: [
                if (showTurtle) const Padding(padding: EdgeInsets.only(right: 4), child: Text('ðŸ¢', style: TextStyle(fontSize: 14))),
                if (!showTurtle && row != null) const Icon(Icons.check_circle, size: 16, color: Color(0xFF16A34A)),
                const SizedBox(width: 4),
                Expanded(child: Text(lateText, style: Theme.of(context).textTheme.bodySmall, overflow: TextOverflow.ellipsis)),
              ],
            ),
          ),
          SizedBox(
            width: 48,
            child: row == null ? const SizedBox.shrink() : const Icon(Icons.check_circle_outline, size: 20, color: Color(0xFF0E6B56)),
          ),
        ],
      ),
    );
  }
}

bool _isTodayKey(String key) => key == _dayKey(DateTime.now());

class _KekaSpecialRow extends StatelessWidget {
  const _KekaSpecialRow({required this.date, required this.bg, required this.tag, required this.tagColor, required this.subtitle});

  final DateTime date;
  final Color bg;
  final String tag;
  final Color tagColor;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: bg,
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          SizedBox(width: 110, child: Text(formatKekaDate(date), style: const TextStyle(fontWeight: FontWeight.w600))),
          Expanded(
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: tagColor, borderRadius: BorderRadius.circular(4)),
                  child: Text(tag, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(width: 8),
                Text(subtitle, style: const TextStyle(fontWeight: FontWeight.w500)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KekaTimelineVisual extends StatelessWidget {
  const _KekaTimelineVisual({required this.inTime, required this.outTime, required this.workedMinutes});

  final String? inTime;
  final String? outTime;
  final int workedMinutes;

  @override
  Widget build(BuildContext context) {
    const trackW = 200.0;
    const trackH = 28.0;
    if (workedMinutes <= 0 && inTime == null) {
      return SizedBox(
        width: trackW,
        height: trackH,
        child: Align(alignment: Alignment.centerLeft, child: Container(width: 8, height: 8, decoration: const BoxDecoration(color: Color(0xFF67E8F9), shape: BoxShape.circle))),
      );
    }

    final inMin = _parseTimeMinutes(inTime) ?? _shiftStartMin;
    final startFrac = ((inMin - _shiftStartMin) / _shiftSpanMin).clamp(0.0, 1.0);
    final widthFrac = (workedMinutes / _shiftSpanMin).clamp(0.02, 1.0 - startFrac);

    return SizedBox(
      width: trackW,
      height: trackH,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          Container(
            width: trackW,
            height: 6,
            decoration: BoxDecoration(color: const Color(0xFFE5E7EB), borderRadius: BorderRadius.circular(3)),
          ),
          Positioned(
            left: startFrac * trackW,
            child: Container(
              width: widthFrac * trackW,
              height: 10,
              decoration: BoxDecoration(
                color: const Color(0xFF67E8F9),
                borderRadius: BorderRadius.circular(3),
                boxShadow: const [BoxShadow(color: Color(0x4067E8F9), blurRadius: 2)],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _KekaCalendar extends StatelessWidget {
  const _KekaCalendar({required this.logByDay, required this.leaveDays, required this.month});

  final Map<String, Map<String, dynamic>> logByDay;
  final Map<String, String> leaveDays;
  final DateTime month;

  @override
  Widget build(BuildContext context) {
    final first = DateTime(month.year, month.month, 1);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final leading = first.weekday - 1;
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('${_monthsShortStatic(month.month)} ${month.year}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        const SizedBox(height: 12),
        Row(children: [for (final name in names) Expanded(child: Text(name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))))]),
        const SizedBox(height: 8),
        for (var row = 0; row < 6; row++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(child: _cell(row * 7 + col - leading + 1, daysInMonth)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _cell(int day, int daysInMonth) {
    if (day < 1 || day > daysInMonth) return const SizedBox(height: 44);
    final date = DateTime(month.year, month.month, day);
    final key = _dayKey(date);
    final leave = leaveDays[key];
    final log = logByDay[key];
    Color bg = Colors.transparent;
    if (leave != null) {
      bg = const Color(0xFFF3E8FF);
    } else if (date.weekday == DateTime.sunday) {
      bg = const Color(0xFFF5F0E6);
    } else if (log != null) {
      bg = const Color(0xFFE7F3EE);
    }
    return Container(
      height: 44,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Center(child: Text('$day', style: const TextStyle(fontWeight: FontWeight.w600))),
    );
  }
}

String _monthsShortStatic(int m) {
  const names = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return names[m - 1];
}

class _InboxPane extends StatelessWidget {
  const _InboxPane({required this.inbox});

  final Map<String, dynamic> inbox;

  @override
  Widget build(BuildContext context) {
    final documents = (inbox['documents'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final performance = (inbox['performance'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final letters = (inbox['letters'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Waiting: ${inbox['pendingCount'] ?? 0}'),
        const SectionLabel('Documents'),
        if (documents.isEmpty) const Text('No documents waiting for acknowledgement.'),
        for (final row in documents) ListTile(title: Text('${row['leaveType']} leave'), subtitle: Text('${row['fromDate']} to ${row['toDate']} · ${row['status']}')),
        const SectionLabel('Performance'),
        if (performance.isEmpty) const Text('No performance items.'),
        for (final row in performance) ListTile(title: Text('Rating ${row['rating']}'), subtitle: Text(row['managerRemarks']?.toString() ?? row['strengths']?.toString() ?? '')),
        const SectionLabel('Letter release'),
        if (letters.isEmpty) const Text('No letters waiting.'),
        for (final row in letters) ListTile(title: Text('Work from home'), subtitle: Text('${row['fromDate']} to ${row['toDate']} · ${row['status']}')),
        const SectionLabel('Salary increment'),
        const Text('No salary increment requests.'),
      ],
    );
  }
}

class _ReviewPane extends ConsumerStatefulWidget {
  const _ReviewPane({required this.reviews, required this.onRefresh, required this.onDate});

  final List<Map<String, dynamic>> reviews;
  final Future<void> Function() onRefresh;
  final Future<String?> Function(String current) onDate;

  @override
  ConsumerState<_ReviewPane> createState() => _ReviewPaneState();
}

class _ReviewPaneState extends ConsumerState<_ReviewPane> {
  String reviewDate = '';
  int rating = 3;
  final strengths = TextEditingController();
  final improvements = TextEditingController();
  final remarks = TextEditingController();

  @override
  void dispose() {
    strengths.dispose();
    improvements.dispose();
    remarks.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Review date'),
          subtitle: Text(reviewDate.isEmpty ? 'Required' : reviewDate),
          onTap: () async {
            final value = await widget.onDate(reviewDate);
            if (value != null) setState(() => reviewDate = value);
          },
        ),
        AppDropdownField<int>(
          label: 'Rating',
          value: rating,
          prefixIconData: Icons.star_outline,
          items: [for (var value = 1; value <= 5; value++) DropdownMenuItem(value: value, child: Text('$value'))],
          onChanged: (value) => setState(() => rating = value ?? rating),
        ),
        AppTextField(label: 'Strengths', controller: strengths, prefixIconData: Icons.thumb_up_outlined),
        const AppFormFieldGap(height: 12),
        AppTextField(label: 'Improvements', controller: improvements, prefixIconData: Icons.trending_up_outlined),
        const AppFormFieldGap(height: 12),
        AppTextField(label: 'Manager remarks', controller: remarks, maxLines: 2, prefixIconData: Icons.rate_review_outlined),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () async {
            if (reviewDate.isEmpty) {
              showMessage(context, 'Review date is required');
              return;
            }
            try {
              await ref.read(apiProvider).addHrmReview(reviewDate, rating, strengths.text.trim(), improvements.text.trim(), remarks.text.trim());
              await widget.onRefresh();
            } catch (err) {
              if (context.mounted) showMessage(context, errorText(err));
            }
          },
          child: const Text('Save review'),
        ),
        const SectionLabel('Reviews'),
        for (final row in widget.reviews)
          ListTile(
            title: Text('${row['reviewDate']} · ${row['rating']}'),
            subtitle: Text('Strengths: ${row['strengths'] ?? ''}\nImprovements: ${row['improvements'] ?? ''}\n${row['managerRemarks'] ?? ''}'),
          ),
      ],
    );
  }
}

class _AppsPane extends StatelessWidget {
  const _AppsPane({required this.onOpen});

  final void Function(String name) onOpen;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('HR apps'),
        const SizedBox(height: 12),
        ListTile(title: const Text('Home'), subtitle: const Text('Announcements, posts, and today\'s clock times.'), onTap: () => onOpen('Home')),
        ListTile(title: const Text('Request leave'), subtitle: const Text('Leave type, from date, and to date are required.'), onTap: () => onOpen('Leave')),
        ListTile(title: const Text('Work from home'), subtitle: const Text('From date and to date are required. Note and who to notify are optional.'), onTap: () => onOpen('Attendance')),
        ListTile(title: const Text('Inbox'), subtitle: const Text('Documents, performance items, and letters waiting for you.'), onTap: () => onOpen('Inbox')),
        ListTile(title: const Text('Holiday calendar'), subtitle: const Text('Date and reason are required when an administrator adds a holiday.'), onTap: () => onOpen('Holiday')),
        ListTile(title: const Text('Approver'), subtitle: const Text('Approve or reject leave and work-from-home requests.'), onTap: () => onOpen('Approver')),
        const Padding(
          padding: EdgeInsets.only(top: 12),
          child: Text('Leave day counts are set in HRM manage and shown on the Leave tab.'),
        ),
      ],
    );
  }
}

class _HolidayPane extends ConsumerStatefulWidget {
  const _HolidayPane({required this.holidays, required this.canAdd, required this.onRefresh, required this.onDate});

  final List<Map<String, dynamic>> holidays;
  final bool canAdd;
  final Future<void> Function() onRefresh;
  final Future<String?> Function(String current) onDate;

  @override
  ConsumerState<_HolidayPane> createState() => _HolidayPaneState();
}

class _HolidayPaneState extends ConsumerState<_HolidayPane> {
  String holidayDate = '';
  final reason = TextEditingController();

  @override
  void dispose() {
    reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (widget.canAdd) ...[
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Date'),
            subtitle: Text(holidayDate.isEmpty ? 'Required' : holidayDate),
            onTap: () async {
              final value = await widget.onDate(holidayDate);
              if (value != null) setState(() => holidayDate = value);
            },
          ),
          AppTextField(label: 'Reason', controller: reason, hintText: 'Diwali, Founders Day', prefixIconData: Icons.event_outlined),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () async {
              if (holidayDate.isEmpty || reason.text.trim().isEmpty) {
                showMessage(context, 'Date and reason are required');
                return;
              }
              try {
                await ref.read(apiProvider).addHoliday(holidayDate, reason.text.trim());
                reason.clear();
                await widget.onRefresh();
              } catch (err) {
                if (context.mounted) showMessage(context, errorText(err));
              }
            },
            child: const Text('Add holiday'),
          ),
        ],
        const SectionLabel('Holidays'),
        if (widget.holidays.isEmpty) const Text('No holidays yet.'),
        for (final row in widget.holidays) ListTile(title: Text(row['reason']?.toString() ?? ''), subtitle: Text(row['holidayDate']?.toString() ?? '')),
      ],
    );
  }
}

class _ApproverPane extends ConsumerWidget {
  const _ApproverPane({required this.approvals, required this.onRefresh});

  final Map<String, dynamic> approvals;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leave = (approvals['leave'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final remote = (approvals['workFromHome'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const SectionLabel('Leave'),
        if (leave.isEmpty) const Text('No leave is waiting.'),
        for (final row in leave)
          ListTile(
            title: Text('${row['personName']} · ${row['leaveType']}'),
            subtitle: Text('${row['fromDate']} to ${row['toDate']}\n${row['reason'] ?? ''}'),
            trailing: _Decision(
              onDecide: (status) async {
                await ref.read(apiProvider).decideLeave(row['id'].toString(), status, '');
                await onRefresh();
              },
            ),
          ),
        const SectionLabel('Work from home'),
        if (remote.isEmpty) const Text('No work from home is waiting.'),
        for (final row in remote)
          ListTile(
            title: Text(row['personName']?.toString() ?? ''),
            subtitle: Text('${row['fromDate']} to ${row['toDate']}\n${row['note'] ?? ''} · Notify ${row['notifyTo'] ?? '—'}'),
            trailing: _Decision(
              onDecide: (status) async {
                await ref.read(apiProvider).decideWfh(row['id'].toString(), status, '');
                await onRefresh();
              },
            ),
          ),
      ],
    );
  }
}

class _Decision extends StatelessWidget {
  const _Decision({required this.onDecide});

  final Future<void> Function(String status) onDecide;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextButton(onPressed: () => onDecide('Approved'), child: const Text('Approve')),
        TextButton(onPressed: () => onDecide('Rejected'), child: const Text('Reject')),
      ],
    );
  }
}

class _Frame extends StatelessWidget {
  const _Frame({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1240),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: children,
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.title, required this.value});

  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      child: _Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 6),
            Text(value, style: Theme.of(context).textTheme.titleMedium),
          ],
        ),
      ),
    );
  }
}

String _initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((part) => part.isNotEmpty).toList();
  if (parts.isEmpty) return 'T';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'.toUpperCase();
}

const _leaveColors = {
  'Casual': Color(0xFFA78BFA),
  'Sick': Color(0xFF86EFAC),
  'Earned': Color(0xFF38BDF8),
  'Compensatory': Color(0xFFFBBF24),
  'Paternity': Color(0xFF818CF8),
  'Maternity': Color(0xFFF472B6),
};

const _leavePalette = [
  Color(0xFFA78BFA),
  Color(0xFF86EFAC),
  Color(0xFF38BDF8),
  Color(0xFFFBBF24),
  Color(0xFFF472B6),
  Color(0xFF34D399),
  Color(0xFFFB7185),
  Color(0xFF60A5FA),
];

Color _leaveColor(String type) {
  final known = _leaveColors[type];
  if (known != null) return known;
  var hash = 0;
  for (final code in type.codeUnits) {
    hash = (hash + code) % _leavePalette.length;
  }
  return _leavePalette[hash];
}

class _BalanceRings extends StatelessWidget {
  const _BalanceRings({required this.balances});

  final List<Map<String, dynamic>> balances;

  @override
  Widget build(BuildContext context) {
    if (balances.isEmpty) return const Text('No leave balances yet.');
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        for (final item in balances)
          SizedBox(
            width: 180,
            child: _Panel(
              child: _Ring(
                label: '${item['leaveType']}',
                caption: '${item['available']} days left',
                detail: 'Requested ${item['used']} of ${item['quota']}',
                percent: _portion(item['used'], item['quota']),
                color: _leaveColor('${item['leaveType']}'),
                center: '${(_portion(item['used'], item['quota']) * 100).round()}%',
              ),
            ),
          ),
      ],
    );
  }
}

class _RequestDonut extends StatelessWidget {
  const _RequestDonut({required this.balances});

  final List<Map<String, dynamic>> balances;

  @override
  Widget build(BuildContext context) {
    final days = <String, int>{};
    for (final item in balances) {
      final type = item['leaveType']?.toString() ?? 'Leave';
      final used = (item['used'] as num?)?.toInt() ?? 0;
      if (used > 0) days[type] = used;
    }
    final total = days.values.fold<int>(0, (sum, value) => sum + value);
    final parts = total <= 0
        ? [
            for (final item in balances)
              _Slice(item['leaveType']?.toString() ?? 'Leave', 1 / balances.length, _leaveColor('${item['leaveType']}')),
          ]
        : [
            for (final entry in days.entries) _Slice(entry.key, entry.value / total, _leaveColor(entry.key)),
          ];
    if (parts.isEmpty) {
      return const _Ring(label: 'Leave types', caption: 'No leave types yet', percent: 1, color: Color(0xFF0E6B56), center: '0%');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Ring(
          label: 'Requested days',
          caption: total <= 0 ? 'No leave requested yet' : '$total day${total == 1 ? '' : 's'}',
          percent: 1,
          color: parts.first.color,
          center: total <= 0 ? '0%' : '$total',
          slices: parts,
        ),
        const SizedBox(height: 8),
        for (final item in balances)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                Container(width: 12, height: 12, color: _leaveColor('${item['leaveType']}')),
                const SizedBox(width: 8),
                Text('${item['leaveType']}: ${days[item['leaveType']] ?? 0} day${(days[item['leaveType']] ?? 0) == 1 ? '' : 's'}'),
              ],
            ),
          ),
      ],
    );
  }
}

class _Slice {
  const _Slice(this.name, this.portion, this.color);
  final String name;
  final double portion;
  final Color color;
}

class _Ring extends StatelessWidget {
  const _Ring({
    required this.label,
    required this.caption,
    required this.percent,
    required this.color,
    required this.center,
    this.detail,
    this.slices,
  });

  final String label;
  final String caption;
  final String? detail;
  final double percent;
  final Color color;
  final String center;
  final List<_Slice>? slices;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 140,
      child: Column(
        children: [
          SizedBox(
            width: 110,
            height: 110,
            child: CustomPaint(
              painter: _RingPainter(percent: percent, color: color, slices: slices),
              child: Center(child: Text(center, style: Theme.of(context).textTheme.titleSmall)),
            ),
          ),
          const SizedBox(height: 6),
          Text(label, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleSmall),
          Text(caption, textAlign: TextAlign.center),
          if (detail != null) Text(detail!, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.percent, required this.color, this.slices});

  final double percent;
  final Color color;
  final List<_Slice>? slices;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 8;
    final track = Paint()
      ..color = Color.lerp(color, Colors.white, 0.35)!
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12;
    canvas.drawCircle(center, radius, track);
    final rect = Rect.fromCircle(center: center, radius: radius);
    const start = -3.1415926535 / 2;
    if (slices != null && slices!.isNotEmpty) {
      var cursor = start;
      for (final slice in slices!) {
        final sweep = 6.283185307 * slice.portion;
        final paint = Paint()
          ..color = slice.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..strokeCap = StrokeCap.butt;
        canvas.drawArc(rect, cursor, sweep, false, paint);
        cursor += sweep;
      }
      return;
    }
    final sweep = 6.283185307 * percent.clamp(0, 1);
    if (sweep <= 0) return;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, start, sweep, false, paint);
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) {
    if (oldDelegate.percent != percent || oldDelegate.color != color) return true;
    final next = slices ?? const <_Slice>[];
    final previous = oldDelegate.slices ?? const <_Slice>[];
    if (next.length != previous.length) return true;
    for (var i = 0; i < next.length; i++) {
      if (next[i].name != previous[i].name || next[i].portion != previous[i].portion || next[i].color != previous[i].color) return true;
    }
    return false;
  }
}

double _portion(Object? part, Object? whole) {
  final available = (part as num?)?.toDouble() ?? 0;
  final quota = (whole as num?)?.toDouble() ?? 0;
  if (quota <= 0) return 0;
  return (available / quota).clamp(0, 1);
}

class _WfhDialog extends ConsumerStatefulWidget {
  const _WfhDialog({required this.onDate});

  final Future<String?> Function(String current) onDate;

  @override
  ConsumerState<_WfhDialog> createState() => _WfhDialogState();
}

class _WfhDialogState extends ConsumerState<_WfhDialog> {
  String fromDate = '';
  String toDate = '';
  final note = TextEditingController();
  final notifyTo = TextEditingController();
  bool saving = false;

  @override
  void dispose() {
    note.dispose();
    notifyTo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Work from home'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('From'),
            subtitle: Text(fromDate.isEmpty ? 'Required' : fromDate),
            onTap: () async {
              final value = await widget.onDate(fromDate);
              if (value != null) setState(() => fromDate = value);
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('To'),
            subtitle: Text(toDate.isEmpty ? 'Required' : toDate),
            onTap: () async {
              final value = await widget.onDate(toDate);
              if (value != null) setState(() => toDate = value);
            },
          ),
          AppTextField(label: 'Note', controller: note, hintText: 'Type here', prefixIconData: Icons.note_outlined),
          const AppFormFieldGap(height: 12),
          AppTextField(label: 'Notify', controller: notifyTo, hintText: 'Search employee', prefixIconData: Icons.person_search_outlined),
        ],
      ),
      actions: [
        TextButton(onPressed: saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(
          onPressed: saving
              ? null
              : () async {
                  if (fromDate.isEmpty || toDate.isEmpty) {
                    showMessage(context, 'From date and to date are required');
                    return;
                  }
                  setState(() => saving = true);
                  try {
                    await ref.read(apiProvider).requestWfh(fromDate, toDate, note.text.trim(), notifyTo.text.trim());
                    if (context.mounted) Navigator.pop(context, true);
                  } catch (err) {
                    if (context.mounted) {
                      setState(() => saving = false);
                      showMessage(context, errorText(err));
                    }
                  }
                },
          child: Text(saving ? 'Sending...' : 'Request'),
        ),
      ],
    );
  }
}

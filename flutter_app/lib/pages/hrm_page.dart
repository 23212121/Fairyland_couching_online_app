import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../attendance_punch.dart';
import '../format.dart';
import '../widgets.dart';
import '../widgets/coaching_menu_shell.dart';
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
          if (approver) approvals = await api.hrmApprovals();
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
    final compact = MediaQuery.sizeOf(context).width < 720;
    return ColoredBox(
      color: const Color(0xFFF4F6F8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: Colors.white,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 16, 6),
                child: Row(
                  children: [
                    if (compact)
                      IconButton(
                        tooltip: 'Menu',
                        onPressed: () => openCoachingSideMenu(context),
                        icon: const Icon(Icons.menu),
                      ),
                    Expanded(
                      child: Text(
                        'HRM · $sectionTitle',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (loading)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else ...[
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
        ],
      ),
    );
  }

  Widget _body() {
    return switch (tabs[tab]) {
      'Attendance' => HrmAttendancePane(
          board: board,
          leave: leave,
          onRefresh: () => openTab(tab),
          onDate: pickDate,
          teamApprovals: approver ? approvals : null,
          onTeamApprovalsRefresh: approver ? () => openTab(tab) : null,
        ),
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
                            color: highlighted == label ? _kekaTeal : _kekaMuted,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(height: 2, width: 28, color: highlighted == label ? _kekaTeal : Colors.transparent),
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
    await punchDuty(
      context: context,
      api: ref.read(apiProvider),
      clockIn: clockIn,
      onRefresh: onRefresh,
    );
  }

  Future<void> _wfh(BuildContext context, WidgetRef ref) async {
    final saved = await _openSheetOrDialog<bool>(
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

/// Keka-style attendance (stats, timings, clock actions, log/calendar/requests).
/// [teamApprovals] is shown only for administrators (leave + WFH pending queue).
class HrmAttendancePane extends ConsumerStatefulWidget {
  const HrmAttendancePane({
    super.key,
    required this.board,
    required this.leave,
    required this.onRefresh,
    required this.onDate,
    this.clockInRoute = '/hrm/clock-in',
    this.moduleBasePath = '/hrm',
    this.showModuleNav = false,
    this.teamApprovals,
    this.onTeamApprovalsRefresh,
  });

  final Map<String, dynamic> board;
  final Map<String, dynamic> leave;
  final Future<void> Function() onRefresh;
  final Future<String?> Function(String current) onDate;
  final String clockInRoute;
  final String moduleBasePath;
  final bool showModuleNav;
  final Map<String, dynamic>? teamApprovals;
  final Future<void> Function()? onTeamApprovalsRefresh;

  @override
  ConsumerState<HrmAttendancePane> createState() => _HrmAttendancePaneState();
}

class _HrmAttendancePaneState extends ConsumerState<HrmAttendancePane> {
  int logSectionTab = 0;
  String statsRange = 'Last Week';
  DateTime? monthFilter;
  bool use24Hour = false;
  List<Map<String, dynamic>> corrections = [];

  bool get _mobile => MediaQuery.sizeOf(context).width < 720;

  @override
  void initState() {
    super.initState();
    _loadCorrections();
  }

  Future<void> _loadCorrections() async {
    try {
      final rows = await ref.read(apiProvider).hrmMyCorrections();
      if (!mounted) return;
      setState(() => corrections = rows);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final logs = (widget.board['logs'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final requests = (widget.board['requests'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final logByDay = {for (final row in logs) _dayKeyFromRow(row): row};
    final leaveDays = _leaveDaysByDate(widget.leave);
    final dutyDays = _dutyDaysByDate(requests);
    final days = _buildDayList(logByDay, leaveDays, dutyDays, monthFilter);
    final clockedIn = widget.board['inTime'] != null && widget.board['outTime'] == null;

    final pendingApprovals = widget.teamApprovals == null
        ? 0
        : ((widget.teamApprovals!['leave'] as List? ?? []).length + (widget.teamApprovals!['workFromHome'] as List? ?? []).length);
    final pendingRequests = requests.where((row) => (row['status']?.toString() ?? '') == 'Pending').length;

    final stats = _KekaStatsCard(
      range: statsRange,
      onRange: (v) => setState(() => statsRange = v),
      logs: logs,
      teamHours: widget.board['teamAvgHours']?.toString(),
      teamOnTime: widget.board['teamOnTimePercent'] is num ? (widget.board['teamOnTimePercent'] as num).round() : null,
    );
    final timings = _KekaTimingsCard(todayRow: _todayAttendance(logs));
    final actions = _KekaActionsCard(
      clockedIn: clockedIn,
      compact: _mobile,
      onClockIn: () => _clock(ref, clockIn: true),
      onClockOut: () => _clock(ref, clockIn: false),
      onWfh: () => _openWfh(),
      onPartialDay: () => context.go('${widget.moduleBasePath}/leave'),
      onCorrection: _openCorrection,
    );
    final cards = _mobile ? [actions, timings, stats] : [stats, timings, actions];

    final body = _Frame(
      compact: _mobile,
      children: [
        if (widget.showModuleNav) ...[
          HrmModuleNav(
            current: 'Attendance',
            onSelect: (label) {
              final slug = HrmPage.slugForTab(label);
              context.go('${widget.moduleBasePath}/$slug');
            },
          ),
          const SizedBox(height: 12),
        ],
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = !_mobile && constraints.maxWidth >= 1100;
            if (wide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < cards.length; i++)
                    Expanded(child: Padding(padding: EdgeInsets.only(right: i == cards.length - 1 ? 0 : 12), child: cards[i])),
                ],
              );
            }
            return Column(
              children: [for (final card in cards) Padding(padding: const EdgeInsets.only(bottom: 12), child: card)],
            );
          },
        ),
        const SizedBox(height: 20),
        _KekaLogSectionHeader(
          tab: logSectionTab,
          use24Hour: use24Hour,
          requestCount: pendingRequests,
          approver: widget.teamApprovals != null,
          pendingApprovals: pendingApprovals,
          onTab: (i) => setState(() => logSectionTab = i),
          onToggle24: () => setState(() => use24Hour = !use24Hour),
        ),
        const SizedBox(height: 8),
        if (logSectionTab == 0) ...[
          _KekaPeriodFilters(
            monthFilter: monthFilter,
            listView: true,
            onDays30: () => setState(() => monthFilter = null),
            onMonth: (m) => setState(() => monthFilter = m),
            onListView: () => setState(() => logSectionTab = 0),
            onCalendarView: () => setState(() => logSectionTab = 1),
          ),
          const SizedBox(height: 8),
          _KekaLogPanel(
            child: days.isEmpty
                ? const Padding(padding: EdgeInsets.all(16), child: Text('No days in this period.'))
                : _mobile
                    ? _KekaMobileLogList(days: days, use24Hour: use24Hour, onRefresh: widget.onRefresh, onDate: widget.onDate)
                    : _KekaAttendanceLogTable(
                        days: days,
                        use24Hour: use24Hour,
                        onRefresh: widget.onRefresh,
                        onDate: widget.onDate,
                      ),
          ),
        ] else if (logSectionTab == 1) ...[
          _KekaPeriodFilters(
            monthFilter: monthFilter ?? DateTime(DateTime.now().year, DateTime.now().month, 1),
            listView: false,
            onDays30: () => setState(() {
              monthFilter = null;
              logSectionTab = 0;
            }),
            onMonth: (m) => setState(() => monthFilter = m),
            onListView: () => setState(() => logSectionTab = 0),
            onCalendarView: () => setState(() => logSectionTab = 1),
          ),
          const SizedBox(height: 8),
          _KekaLogPanel(child: _KekaCalendar(logByDay: logByDay, leaveDays: leaveDays, month: monthFilter ?? DateTime(DateTime.now().year, DateTime.now().month, 1))),
        ] else if (logSectionTab == 2)
          _KekaLogPanel(
            child: requests.isEmpty && corrections.isEmpty
                ? const Text('No attendance requests yet.')
                : Column(
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: _openCorrection,
                          icon: const Icon(Icons.edit_calendar_outlined),
                          label: const Text('Request missing punch correction'),
                        ),
                      ),
                      for (final row in corrections)
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(vertical: 4),
                          leading: CircleAvatar(
                            backgroundColor: _kekaTeal.withValues(alpha: 0.12),
                            child: const Icon(Icons.edit_calendar_outlined, color: _kekaTeal, size: 20),
                          ),
                          title: Text('Punch correction · ${row['day']}'),
                          subtitle: Text('In ${row['requestedIn'] ?? '—'} · Out ${row['requestedOut'] ?? '—'}\n${row['reason'] ?? ''}'),
                          trailing: Chip(
                            label: Text(row['status']?.toString() ?? 'Pending', style: const TextStyle(fontSize: 11)),
                            backgroundColor: (row['status']?.toString() == 'Approved')
                                ? const Color(0xFFDCFCE7)
                                : (row['status']?.toString() == 'Rejected')
                                    ? const Color(0xFFFEE2E2)
                                    : const Color(0xFFFEF3C7),
                          ),
                        ),
                      for (final row in requests)
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(vertical: 4),
                          leading: CircleAvatar(
                            backgroundColor: _kekaTeal.withValues(alpha: 0.12),
                            child: const Icon(Icons.home_outlined, color: _kekaTeal, size: 20),
                          ),
                          title: Text('Work from home · ${row['fromDate']} → ${row['toDate']}'),
                          subtitle: Text('${row['note'] ?? '—'}\nNotify: ${row['notifyTo'] ?? '—'}'),
                          trailing: Chip(
                            label: Text(row['status']?.toString() ?? 'Pending', style: const TextStyle(fontSize: 11)),
                            backgroundColor: (row['status']?.toString() == 'Approved')
                                ? const Color(0xFFDCFCE7)
                                : (row['status']?.toString() == 'Rejected')
                                    ? const Color(0xFFFEE2E2)
                                    : const Color(0xFFFEF3C7),
                          ),
                        ),
                    ],
                  ),
          )
        else if (widget.teamApprovals != null)
          HrmAttendanceTeamApprovals(
            approvals: widget.teamApprovals!,
            compact: _mobile,
            onRefresh: widget.onTeamApprovalsRefresh ?? widget.onRefresh,
          ),
      ],
    );

    if (!_mobile) return body;
    return Column(
      children: [
        Expanded(child: body),
        _MobileClockBar(
          clockedIn: clockedIn,
          onClockIn: () => _clock(ref, clockIn: true),
          onClockOut: () => _clock(ref, clockIn: false),
          onWfh: _openWfh,
        ),
      ],
    );
  }

  Future<void> _openCorrection() async {
    final saved = await _openSheetOrDialog<bool>(context: context, builder: (context) => const _CorrectionDialog());
    if (saved == true) {
      await _loadCorrections();
      await widget.onRefresh();
    }
  }

  Future<void> _openWfh() async {
    final saved = await _openSheetOrDialog<bool>(context: context, builder: (context) => _WfhDialog(onDate: widget.onDate));
    if (saved == true) await widget.onRefresh();
  }

  Future<void> _clock(WidgetRef ref, {required bool clockIn}) async {
    if (!clockIn && _mobile) {
      final ok = await showModalBottomSheet<bool>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Clock out?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              const Text('This traces your location and ends your duty for today.'),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Clock out')),
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ],
          ),
        ),
      );
      if (ok != true) return;
      if (!mounted) return;
    }
    await punchDuty(
      context: context,
      api: ref.read(apiProvider),
      clockIn: clockIn,
      onRefresh: widget.onRefresh,
      clockInFallbackRoute: widget.clockInRoute,
    );
  }
}

bool _isMobile(BuildContext context) => MediaQuery.sizeOf(context).width < 720;

Future<T?> _openSheetOrDialog<T>({required BuildContext context, required WidgetBuilder builder}) {
  if (_isMobile(context)) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: builder(ctx),
      ),
    );
  }
  return showDialog<T>(context: context, builder: builder);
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

const _kekaTeal = Color(0xFF00A3A1);
const _kekaTealSoft = Color(0xFFE7F7F6);
const _kekaMuted = Color(0xFF6B7280);
const _kekaBar = Color(0xFF5EEAD4);

class _KekaDayEntry {
  _KekaDayEntry({required this.date, this.attendance, this.leaveLabel, this.weeklyOff = false, this.onDuty = false});

  final DateTime date;
  final Map<String, dynamic>? attendance;
  final String? leaveLabel;
  final bool weeklyOff;
  final bool onDuty;
}

String _dayKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _dayKeyFromRow(Map<String, dynamic> row) {
  final raw = row['day']?.toString() ?? '';
  if (raw.length >= 10) return raw.substring(0, 10);
  final parsed = DateTime.tryParse(raw);
  if (parsed != null) return _dayKey(parsed);
  return raw;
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

Map<String, bool> _dutyDaysByDate(List<Map<String, dynamic>> requests) {
  final map = <String, bool>{};
  for (final row in requests) {
    final status = row['status']?.toString() ?? '';
    if (status != 'Approved' && status != 'Pending') continue;
    final from = DateTime.tryParse(row['fromDate']?.toString() ?? '');
    final to = DateTime.tryParse(row['toDate']?.toString() ?? '');
    if (from == null || to == null) continue;
    for (var d = from; !d.isAfter(to); d = d.add(const Duration(days: 1))) {
      map[_dayKey(d)] = true;
    }
  }
  return map;
}

List<_KekaDayEntry> _buildDayList(
  Map<String, Map<String, dynamic>> logByDay,
  Map<String, String> leaveDays,
  Map<String, bool> dutyDays,
  DateTime? monthFilter,
) {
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
        onDuty: dutyDays[key] == true && leaveLabel == null,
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

class HrmModuleNav extends StatelessWidget {
  const HrmModuleNav({super.key, required this.current, required this.onSelect});

  final String current;
  final ValueChanged<String> onSelect;

  static const items = ['Attendance', 'Leave', 'Performance', 'Expenses & Travel', 'Apps'];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final label in items)
            Padding(
              padding: const EdgeInsets.only(right: 18),
              child: InkWell(
                onTap: () => onSelect(label),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    children: [
                      Text(
                        label.toUpperCase(),
                        style: TextStyle(
                          fontSize: 12,
                          letterSpacing: 0.7,
                          fontWeight: current == label ? FontWeight.w700 : FontWeight.w500,
                          color: current == label ? _kekaTeal : _kekaMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(height: 2, width: 22, color: current == label ? _kekaTeal : Colors.transparent),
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
              Flexible(
                child: Text('AVG HRS / DAY', textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10, color: Color(0xFF9CA3AF), letterSpacing: 0.4)),
              ),
              SizedBox(width: 8),
              Flexible(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Flexible(child: Text('ON TIME ARRIVAL', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10, color: Color(0xFF9CA3AF), letterSpacing: 0.4))),
                    SizedBox(width: 4),
                    Icon(Icons.info_outline, size: 14, color: Color(0xFF9CA3AF)),
                  ],
                ),
              ),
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
        Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis)),
        Flexible(
          child: Text(hours == null || hours!.isEmpty ? '—' : hours!, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
        const SizedBox(width: 8),
        Text(
          onTimePct == null ? '—' : '$onTimePct%',
          textAlign: TextAlign.right,
          style: const TextStyle(fontWeight: FontWeight.w700),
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
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < 7; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: CircleAvatar(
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
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text('Today (10:00 AM - 7:00 PM)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(value: progress, minHeight: 8, backgroundColor: const Color(0xFFE5E7EB), color: _kekaBar),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text('Duration: ${formatHoursMinutes(worked)}', style: const TextStyle(fontSize: 12, color: _kekaMuted)),
              const Spacer(),
              const Icon(Icons.coffee_outlined, size: 14, color: _kekaMuted),
              const SizedBox(width: 4),
              const Text('8:0 max', style: TextStyle(fontSize: 12, color: _kekaMuted)),
            ],
          ),
        ],
      ),
    );
  }
}

class _KekaActionsCard extends StatefulWidget {
  const _KekaActionsCard({
    required this.clockedIn,
    required this.onClockIn,
    required this.onClockOut,
    required this.onWfh,
    this.onPartialDay,
    this.onCorrection,
    this.compact = false,
  });

  final bool clockedIn;
  final bool compact;
  final VoidCallback onClockIn;
  final VoidCallback onClockOut;
  final VoidCallback onWfh;
  final VoidCallback? onPartialDay;
  final VoidCallback? onCorrection;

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
    final hour = now.hour % 12 == 0 ? 12 : now.hour % 12;
    final clock =
        '${hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')} ${now.hour >= 12 ? 'PM' : 'AM'}';

    final clockBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(clock, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text('${weekdays[now.weekday - 1]}, ${now.day} ${_monthsShort(now.month)} ${now.year}', style: const TextStyle(color: _kekaMuted, fontSize: 13)),
      ],
    );
    final links = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _KekaActionLink(
          icon: Icons.language,
          label: widget.clockedIn ? 'Web Clock-Out' : 'Web Clock-In',
          onTap: widget.clockedIn ? widget.onClockOut : widget.onClockIn,
        ),
        _KekaActionLink(icon: Icons.home_outlined, label: 'Work From Home', onTap: widget.onWfh),
        _KekaActionLink(icon: Icons.location_on_outlined, label: 'On Duty', onTap: () => showMessage(context, 'On Duty request saved as Work From Home until OD workflow is enabled.')),
        _KekaActionLink(
          icon: Icons.timelapse,
          label: 'Partial Day Request',
          onTap: widget.onPartialDay ?? () => context.go('/hrm/leave'),
        ),
        _KekaActionLink(
          icon: Icons.edit_calendar_outlined,
          label: 'Missing Punch Correction',
          onTap: widget.onCorrection ?? () => showMessage(context, 'Open Attendance Requests to correct a missing punch.'),
        ),
        _KekaActionLink(icon: Icons.policy_outlined, label: 'Attendance Policy', onTap: () => showMessage(context, 'Shift: 10:00 AM - 7:00 PM (9 hours).')),
      ],
    );

    return _KekaSurface(
      title: 'Actions',
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (widget.compact || constraints.maxWidth < 280) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                clockBlock,
                const SizedBox(height: 12),
                links,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: clockBlock),
              const SizedBox(width: 8),
              links,
            ],
          );
        },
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
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: _kekaTeal),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(color: _kekaTeal, fontWeight: FontWeight.w500)),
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
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: const BorderSide(color: Color(0xFFEEF0F2))),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Color(0xFF111827))),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _KekaLogPanel extends StatelessWidget {
  const _KekaLogPanel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.white,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: const BorderSide(color: Color(0xFFEEF0F2))),
      child: Padding(padding: const EdgeInsets.only(bottom: 8), child: child),
    );
  }
}

class _KekaLogSectionHeader extends StatelessWidget {
  const _KekaLogSectionHeader({
    required this.tab,
    required this.use24Hour,
    required this.onTab,
    required this.onToggle24,
    this.requestCount = 0,
    this.approver = false,
    this.pendingApprovals = 0,
  });

  final int tab;
  final bool use24Hour;
  final ValueChanged<int> onTab;
  final VoidCallback onToggle24;
  final int requestCount;
  final bool approver;
  final int pendingApprovals;

  @override
  Widget build(BuildContext context) {
    final labels = [
      'Attendance Log',
      'Calendar',
      'Attendance Requests',
      if (approver) 'Team approvals',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            const Text('Logs & Requests', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('24 hour format', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: _kekaMuted)),
                Switch(value: use24Hour, materialTapTargetSize: MaterialTapTargetSize.shrinkWrap, onChanged: (_) => onToggle24()),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < labels.length; i++)
              InkWell(
                onTap: () => onTab(i),
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: tab == i ? _kekaTealSoft : Colors.transparent,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        labels[i],
                        style: TextStyle(
                          fontWeight: tab == i ? FontWeight.w700 : FontWeight.w500,
                          color: tab == i ? const Color(0xFF111827) : _kekaMuted,
                        ),
                      ),
                      if ((i == 2 && requestCount > 0) || (i == 3 && pendingApprovals > 0)) ...[
                        const SizedBox(width: 6),
                        Container(width: 6, height: 6, decoration: const BoxDecoration(color: Color(0xFFEF4444), shape: BoxShape.circle)),
                      ],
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
  const _KekaPeriodFilters({
    required this.monthFilter,
    required this.onDays30,
    required this.onMonth,
    required this.listView,
    required this.onListView,
    required this.onCalendarView,
  });

  final DateTime? monthFilter;
  final VoidCallback onDays30;
  final ValueChanged<DateTime> onMonth;
  final bool listView;
  final VoidCallback onListView;
  final VoidCallback onCalendarView;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final months = [for (var i = 0; i < 6; i++) DateTime(now.year, now.month - i, 1)];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(monthFilter == null ? 'Last 30 Days' : formatMonthChip(monthFilter!), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
        _KekaChip(label: '30 DAYS', selected: monthFilter == null, onTap: onDays30),
        for (final m in months)
          _KekaChip(
            label: formatMonthChip(m),
            selected: monthFilter != null && monthFilter!.year == m.year && monthFilter!.month == m.month,
            onTap: () => onMonth(m),
          ),
        _KekaIconToggle(icon: Icons.view_list, selected: listView, onTap: onListView),
        _KekaIconToggle(icon: Icons.calendar_month_outlined, selected: !listView, onTap: onCalendarView),
      ],
    );
  }
}

class _KekaIconToggle extends StatelessWidget {
  const _KekaIconToggle({required this.icon, required this.selected, required this.onTap});

  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? _kekaTeal : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4), side: BorderSide(color: selected ? _kekaTeal : Colors.grey.shade300)),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(icon, size: 16, color: selected ? Colors.white : _kekaTeal),
        ),
      ),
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
      color: selected ? _kekaTeal : Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Text(label, style: TextStyle(fontSize: 11, letterSpacing: 0.4, fontWeight: FontWeight.w700, color: selected ? Colors.white : _kekaTeal)),
        ),
      ),
    );
  }
}

class _KekaAttendanceLogTable extends StatelessWidget {
  const _KekaAttendanceLogTable({
    required this.days,
    required this.use24Hour,
    required this.onRefresh,
    required this.onDate,
  });

  final List<_KekaDayEntry> days;
  final bool use24Hour;
  final Future<void> Function() onRefresh;
  final Future<String?> Function(String current) onDate;

  @override
  Widget build(BuildContext context) {
    final header = Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700, color: const Color(0xFF9CA3AF), letterSpacing: 0.6);
    return AppTableScroll(
      minWidth: 980,
      child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: Row(
                children: [
                  SizedBox(width: 130, child: Text('DATE', style: header)),
                  SizedBox(width: 220, child: Text('ATTENDANCE VISUAL', style: header)),
                  SizedBox(width: 110, child: Text('BREAK TAKEN', style: header)),
                  SizedBox(width: 110, child: Text('GROSS HOURS', style: header)),
                  SizedBox(width: 140, child: Text('ARRIVAL', style: header)),
                  const Spacer(),
                  SizedBox(width: 48, child: Text('LOG', style: header, textAlign: TextAlign.right)),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFEEF0F2)),
            for (final day in days)
              _KekaLogRow(entry: day, use24Hour: use24Hour, onRefresh: onRefresh, onDate: onDate),
          ],
        ),
    );
  }
}

class _KekaMobileLogList extends StatelessWidget {
  const _KekaMobileLogList({required this.days, required this.use24Hour, required this.onRefresh, required this.onDate});

  final List<_KekaDayEntry> days;
  final bool use24Hour;
  final Future<void> Function() onRefresh;
  final Future<String?> Function(String current) onDate;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final day in days)
          _KekaMobileLogCard(entry: day, use24Hour: use24Hour, onRefresh: onRefresh, onDate: onDate),
      ],
    );
  }
}

class _KekaMobileLogCard extends ConsumerWidget {
  const _KekaMobileLogCard({required this.entry, required this.use24Hour, required this.onRefresh, required this.onDate});

  final _KekaDayEntry entry;
  final bool use24Hour;
  final Future<void> Function() onRefresh;
  final Future<String?> Function(String current) onDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (entry.leaveLabel != null || entry.weeklyOff) {
      return _KekaSpecialRow(
        date: entry.date,
        bg: entry.leaveLabel != null ? const Color(0xFFF3E8FF) : const Color(0xFFF5F0E6),
        tag: entry.leaveLabel != null ? 'LEAVE' : 'W-OFF',
        tagColor: entry.leaveLabel != null ? const Color(0xFF7C3AED) : const Color(0xFF92400E),
        subtitle: entry.leaveLabel ?? 'Full day Weekly-off',
      );
    }

    final row = entry.attendance;
    final worked = row == null ? 0 : _rowWorkedMinutes(row);
    final inTime = row?['inTime']?.toString();
    final outTime = row?['outTime']?.toString();
    final lateText = row == null || inTime == null ? 'No log' : _formatLate(inTime);
    final inMin = _parseTimeMinutes(inTime);
    final lateMin = inMin == null ? 0 : (inMin - _shiftStartMin).clamp(0, 999);
    final showLate = inTime != null && lateMin > 0;
    final inProgress = inTime != null && (outTime == null || outTime.isEmpty);
    final complete = inTime != null && outTime != null && outTime.isNotEmpty;

    return InkWell(
      onTap: () => _showKekaLogDetailsSheet(context, entry.date, row),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFF3F4F6)))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(formatKekaDate(entry.date), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      if (entry.onDuty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(color: const Color(0xFFFBBF24), borderRadius: BorderRadius.circular(4)),
                          child: const Text('OD', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white)),
                        ),
                    ],
                  ),
                ),
                _KekaLogMenu(
                  row: row,
                  dayKey: _dayKey(entry.date),
                  date: entry.date,
                  inProgress: inProgress,
                  complete: complete,
                  onRefresh: onRefresh,
                  onDate: onDate,
                ),
              ],
            ),
            const SizedBox(height: 8),
            _KekaTimelineVisual(inTime: inTime, outTime: outTime, workedMinutes: worked),
            if (row != null) ...[
              const SizedBox(height: 8),
              _KekaPunchSummary(row),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                Text('Gross ${row == null ? '—' : formatHoursMinutes(worked)}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                Text('Break ${formatHoursMinutes(0)}', style: const TextStyle(fontSize: 13, color: _kekaMuted)),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (showLate) const Text('🐢', style: TextStyle(fontSize: 14)),
                    if (!showLate && inTime != null) const Icon(Icons.check_circle, size: 14, color: Color(0xFF16A34A)),
                    const SizedBox(width: 4),
                    Text(lateText, style: const TextStyle(fontSize: 13)),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _KekaPunchSummary extends StatelessWidget {
  const _KekaPunchSummary(this.row);

  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _line('Clock in', row['inTime']?.toString(), row['checkInLatitude'] != null, row['locationVerified'] == true, onDuty: false),
        _line(
          'Clock out',
          row['outTime']?.toString(),
          row['checkOutLatitude'] != null,
          row['checkOutLocationVerified'] == true,
          onDuty: row['inTime'] != null && (row['outTime'] == null || row['outTime'].toString().isEmpty),
        ),
      ],
    );
  }

  Widget _line(String label, String? time, bool hasLocation, bool onCampus, {required bool onDuty}) {
    final value = onDuty ? 'On duty' : (time == null || time.isEmpty ? '—' : time);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          SizedBox(width: 72, child: Text(label, style: const TextStyle(fontSize: 12, color: _kekaMuted))),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
          if (hasLocation)
            Icon(Icons.location_on, size: 16, color: onCampus ? const Color(0xFF16A34A) : const Color(0xFFF59E0B)),
        ],
      ),
    );
  }
}

class _KekaLogMenu extends ConsumerWidget {
  const _KekaLogMenu({
    required this.row,
    required this.dayKey,
    required this.date,
    required this.inProgress,
    required this.complete,
    required this.onRefresh,
    required this.onDate,
  });

  final Map<String, dynamic>? row;
  final String dayKey;
  final DateTime date;
  final bool inProgress;
  final bool complete;
  final Future<void> Function() onRefresh;
  final Future<String?> Function(String current) onDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopupMenuButton<String>(
      tooltip: 'Log actions',
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      icon: Icon(
        inProgress ? Icons.hourglass_bottom : Icons.check_circle_outline,
        size: 22,
        color: inProgress ? const Color(0xFFEF4444) : (complete ? const Color(0xFF16A34A) : const Color(0xFFD1D5DB)),
      ),
      onSelected: (value) async {
        switch (value) {
          case 'details':
            _showKekaLogDetailsSheet(context, date, row);
          case 'location':
            if (row != null) _showKekaLocationDialog(context, row!);
          case 'present':
            try {
              await ref.read(apiProvider).hrmMarkPresent(dayKey);
              await onRefresh();
            } catch (err) {
              if (context.mounted) showMessage(context, errorText(err));
            }
          case 'regularize':
            final saved = await _openSheetOrDialog<bool>(
              context: context,
              builder: (ctx) => _KekaRegularizeDialog(day: dayKey, existing: row, onDate: onDate),
            );
            if (saved == true) await onRefresh();
        }
      },
      itemBuilder: (context) => [
        const PopupMenuItem(value: 'details', child: Text('View details')),
        const PopupMenuItem(value: 'present', child: Text('Mark present')),
        const PopupMenuItem(value: 'regularize', child: Text('Regularise logs')),
        if (row?['checkInLatitude'] != null || row?['checkOutLatitude'] != null)
          const PopupMenuItem(value: 'location', child: Text('View location')),
      ],
    );
  }
}

class _KekaLogRow extends ConsumerWidget {
  const _KekaLogRow({
    required this.entry,
    required this.use24Hour,
    required this.onRefresh,
    required this.onDate,
  });

  final _KekaDayEntry entry;
  final bool use24Hour;
  final Future<void> Function() onRefresh;
  final Future<String?> Function(String current) onDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
    final outTime = row?['outTime']?.toString();
    final lateText = row == null || inTime == null ? '—' : _formatLate(inTime);
    final inMin = _parseTimeMinutes(inTime);
    final lateMin = inMin == null ? 0 : (inMin - _shiftStartMin).clamp(0, 999);
    final showLate = inTime != null && lateMin > 0;
    final dayKey = _dayKey(entry.date);
    final inProgress = inTime != null && (outTime == null || outTime.isEmpty);
    final complete = inTime != null && outTime != null && outTime.isNotEmpty;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFF3F4F6)))),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 130,
            child: Row(
              children: [
                Flexible(child: Text(formatKekaDate(entry.date), style: const TextStyle(fontWeight: FontWeight.w600))),
                if (entry.onDuty) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(color: const Color(0xFFFBBF24), borderRadius: BorderRadius.circular(4)),
                    child: const Text('OD', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white)),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(width: 220, child: _KekaTimelineVisual(inTime: inTime, outTime: outTime, workedMinutes: worked)),
          SizedBox(width: 110, child: Text(formatHoursMinutes(0), style: const TextStyle(color: Color(0xFF374151)))),
          SizedBox(width: 110, child: Text(row == null ? '—' : formatHoursMinutes(worked), style: const TextStyle(fontWeight: FontWeight.w500))),
          SizedBox(
            width: 140,
            child: Row(
              children: [
                if (showLate) const Text('🐢', style: TextStyle(fontSize: 14)),
                if (!showLate && inTime != null) const Icon(Icons.check_circle, size: 16, color: Color(0xFF16A34A)),
                const SizedBox(width: 6),
                Expanded(child: Text(lateText, style: const TextStyle(fontSize: 13), overflow: TextOverflow.ellipsis)),
              ],
            ),
          ),
          const Spacer(),
          _KekaLogMenu(
            row: row,
            dayKey: dayKey,
            date: entry.date,
            inProgress: inProgress,
            complete: complete,
            onRefresh: onRefresh,
            onDate: onDate,
          ),
        ],
      ),
    );
  }
}

void _showKekaLocationDialog(BuildContext context, Map<String, dynamic> row) {
  final inLine = _punchLocationLine('Clock in', row['checkInLatitude'], row['checkInLongitude'], row['serverDistanceMeters'], row['locationVerified'] == true);
  final outLine = _punchLocationLine('Clock out', row['checkOutLatitude'], row['checkOutLongitude'], row['checkOutDistanceMeters'], row['checkOutLocationVerified'] == true);
  final note = row['verificationNote']?.toString() ?? '';
  final text = [inLine, outLine, if (note.isNotEmpty) note].join('\n\n');
  _openSheetOrDialog<void>(
    context: context,
    builder: (ctx) {
      if (_isMobile(ctx)) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Punch locations', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Text(text),
              const SizedBox(height: 12),
              FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
            ],
          ),
        );
      }
      return AlertDialog(
        title: const Text('Punch locations'),
        content: Text(text),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
      );
    },
  );
}

String _punchLocationLine(String label, dynamic lat, dynamic lng, dynamic distance, bool verified) {
  if (lat == null || lng == null) return '$label: not recorded';
  final dist = distance is num ? ' · ${distance.round()} m from campus' : '';
  return '$label: $lat, $lng$dist · ${verified ? 'on campus' : 'off campus'}';
}

void _showKekaLogDetailsSheet(BuildContext context, DateTime date, Map<String, dynamic>? row) {
  final worked = row == null ? 0 : _rowWorkedMinutes(row);
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(formatKekaDate(date), style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            if (row == null)
              const Text('No attendance log for this day.')
            else ...[
              _KekaDetailLine('Status', row['status']?.toString() ?? '—'),
              _KekaDetailLine('Clock in', row['inTime']?.toString() ?? '—'),
              _KekaDetailLine('Clock out', row['outTime']?.toString() ?? 'On duty'),
              _KekaDetailLine('Gross hours', formatHoursMinutes(worked)),
              _KekaDetailLine('Effective hours', formatHoursMinutes(worked)),
              if (row['checkInLatitude'] != null)
                _KekaDetailLine(
                  'Clock-in location',
                  _punchLocationLine('In', row['checkInLatitude'], row['checkInLongitude'], row['serverDistanceMeters'], row['locationVerified'] == true),
                ),
              if (row['checkOutLatitude'] != null)
                _KekaDetailLine(
                  'Clock-out location',
                  _punchLocationLine('Out', row['checkOutLatitude'], row['checkOutLongitude'], row['checkOutDistanceMeters'], row['checkOutLocationVerified'] == true),
                ),
              if ((row['verificationNote']?.toString() ?? '').isNotEmpty) _KekaDetailLine('Note', row['verificationNote'].toString()),
            ],
          ],
        ),
      );
    },
  );
}

class _KekaDetailLine extends StatelessWidget {
  const _KekaDetailLine(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 120, child: Text(label, style: const TextStyle(color: _kekaMuted, fontWeight: FontWeight.w600))),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}

class _KekaRegularizeDialog extends ConsumerStatefulWidget {
  const _KekaRegularizeDialog({required this.day, required this.existing, required this.onDate});

  final String day;
  final Map<String, dynamic>? existing;
  final Future<String?> Function(String current) onDate;

  @override
  ConsumerState<_KekaRegularizeDialog> createState() => _KekaRegularizeDialogState();
}

class _KekaRegularizeDialogState extends ConsumerState<_KekaRegularizeDialog> {
  late String day;
  String inTime = '10:00:00';
  String outTime = '';
  final note = TextEditingController();

  @override
  void initState() {
    super.initState();
    day = widget.day;
    final existingIn = widget.existing?['inTime']?.toString();
    final existingOut = widget.existing?['outTime']?.toString();
    if (existingIn != null && existingIn.isNotEmpty) inTime = existingIn.length >= 8 ? existingIn : '$existingIn:00';
    if (existingOut != null && existingOut.isNotEmpty) outTime = existingOut.length >= 8 ? existingOut : '$existingOut:00';
  }

  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  Future<void> pickTime({required bool clockOut}) async {
    final raw = clockOut ? outTime : inTime;
    final parts = raw.split(':');
    final initial = TimeOfDay(hour: int.tryParse(parts.first) ?? 10, minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0);
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null) return;
    final formatted = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}:00';
    setState(() {
      if (clockOut) {
        outTime = formatted;
      } else {
        inTime = formatted;
      }
    });
  }

  Future<void> _save() async {
    try {
      await ref.read(apiProvider).hrmAdjustAttendance(
            day: day,
            inTime: inTime,
            outTime: outTime.isEmpty ? null : outTime,
            note: note.text.trim(),
          );
      if (mounted) Navigator.pop(context, true);
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    final form = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Date'),
          subtitle: Text(day),
          trailing: const Icon(Icons.edit_outlined, size: 18),
          onTap: () async {
            final picked = await widget.onDate(day);
            if (picked != null) setState(() => day = picked);
          },
        ),
        ListTile(contentPadding: EdgeInsets.zero, title: const Text('Clock in'), subtitle: Text(inTime), onTap: () => pickTime(clockOut: false)),
        ListTile(contentPadding: EdgeInsets.zero, title: const Text('Clock out'), subtitle: Text(outTime.isEmpty ? 'Optional' : outTime), onTap: () => pickTime(clockOut: true)),
        AppTextField(label: 'Reason', controller: note, maxLines: 2, prefixIconData: Icons.notes_outlined),
      ],
    );
    if (_isMobile(context)) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Regularise logs', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              form,
              const SizedBox(height: 12),
              FilledButton(onPressed: _save, child: const Text('Update logs')),
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            ],
          ),
        ),
      );
    }
    return AlertDialog(
      title: const Text('Regularise logs'),
      content: SizedBox(width: 360, child: form),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: _save, child: const Text('Update logs')),
      ],
    );
  }
}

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
    if (workedMinutes <= 20 || (inTime != null && (outTime == null || outTime!.isEmpty))) {
      return SizedBox(
        width: trackW,
        height: trackH,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Container(width: 6, height: 16, decoration: BoxDecoration(color: _kekaBar, borderRadius: BorderRadius.circular(2))),
        ),
      );
    }

    final inMin = _parseTimeMinutes(inTime) ?? _shiftStartMin;
    final startFrac = ((inMin - _shiftStartMin) / _shiftSpanMin).clamp(0.0, 1.0);
    final widthFrac = (workedMinutes / _shiftSpanMin).clamp(0.08, 1.0 - startFrac);

    return SizedBox(
      width: trackW,
      height: trackH,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: EdgeInsets.only(left: startFrac * trackW),
          child: Container(
            width: widthFrac * trackW,
            height: 12,
            decoration: BoxDecoration(color: _kekaBar, borderRadius: BorderRadius.circular(3)),
          ),
        ),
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

class HrmAttendanceTeamApprovals extends ConsumerWidget {
  const HrmAttendanceTeamApprovals({super.key, required this.approvals, required this.onRefresh, this.compact = false});

  final Map<String, dynamic> approvals;
  final Future<void> Function() onRefresh;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leave = (approvals['leave'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final remote = (approvals['workFromHome'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final pending = leave.length + remote.length;

    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('Team approvals', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
              if (pending > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: const Color(0xFF2E7D5B), borderRadius: BorderRadius.circular(12)),
                  child: Text('$pending pending', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          const Text('Approve or reject staff attendance-related requests (admin).', style: TextStyle(color: Color(0xFF6B7280), fontSize: 13)),
          const SizedBox(height: 16),
          const SectionLabel('Leave'),
          if (leave.isEmpty) const Text('No leave is waiting.'),
          for (final row in leave)
            _ApprovalTile(
              compact: compact,
              title: '${row['personName']} · ${row['leaveType']}',
              subtitle: '${row['fromDate']} to ${row['toDate']}\n${row['reason'] ?? ''}',
              onDecide: (status) async {
                await ref.read(apiProvider).decideLeave(row['id'].toString(), status, '');
                await onRefresh();
              },
            ),
          const SectionLabel('Work from home'),
          if (remote.isEmpty) const Text('No work from home is waiting.'),
          for (final row in remote)
            _ApprovalTile(
              compact: compact,
              title: row['personName']?.toString() ?? '',
              subtitle: '${row['fromDate']} to ${row['toDate']}\n${row['note'] ?? ''} · Notify ${row['notifyTo'] ?? '—'}',
              onDecide: (status) async {
                await ref.read(apiProvider).decideWfh(row['id'].toString(), status, '');
                await onRefresh();
              },
            ),
        ],
      ),
    );
  }
}

class _ApproverPane extends ConsumerWidget {
  const _ApproverPane({required this.approvals, required this.onRefresh});

  final Map<String, dynamic> approvals;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        HrmAttendanceTeamApprovals(approvals: approvals, onRefresh: onRefresh),
      ],
    );
  }
}

class _ApprovalTile extends StatelessWidget {
  const _ApprovalTile({required this.title, required this.subtitle, required this.onDecide, this.compact = false});

  final String title;
  final String subtitle;
  final Future<void> Function(String status) onDecide;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final actions = _Decision(onDecide: onDecide, compact: compact);
    if (compact) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(subtitle, style: const TextStyle(color: _kekaMuted, fontSize: 13)),
            const SizedBox(height: 8),
            actions,
          ],
        ),
      );
    }
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: actions,
    );
  }
}

class _Decision extends StatelessWidget {
  const _Decision({required this.onDecide, this.compact = false});

  final Future<void> Function(String status) onDecide;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () => onDecide('Rejected'),
              child: const Text('Reject'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton(
              onPressed: () => onDecide('Approved'),
              child: const Text('Approve'),
            ),
          ),
        ],
      );
    }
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
  const _Frame({required this.children, this.compact = false});

  final List<Widget> children;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bounded = constraints.maxHeight.isFinite && constraints.maxHeight > 0;
        final body = Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1240),
            child: ListView(
              padding: compact ? const EdgeInsets.fromLTRB(12, 12, 12, 24) : const EdgeInsets.fromLTRB(20, 16, 20, 32),
              shrinkWrap: !bounded,
              physics: bounded ? null : const NeverScrollableScrollPhysics(),
              children: children,
            ),
          ),
        );
        if (!bounded) return body;
        return SizedBox(width: constraints.maxWidth, height: constraints.maxHeight, child: body);
      },
    );
  }
}

class _MobileClockBar extends StatelessWidget {
  const _MobileClockBar({required this.clockedIn, required this.onClockIn, required this.onClockOut, required this.onWfh});

  final bool clockedIn;
  final VoidCallback onClockIn;
  final VoidCallback onClockOut;
  final VoidCallback onWfh;

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 8,
      color: Colors.white,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: clockedIn ? const Color(0xFFDC2626) : _kekaTeal,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: clockedIn ? onClockOut : onClockIn,
                  icon: Icon(clockedIn ? Icons.logout : Icons.login),
                  label: Text(clockedIn ? 'Clock out' : 'Clock in'),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 48,
                child: OutlinedButton(
                  onPressed: onWfh,
                  child: const Text('WFH'),
                ),
              ),
            ],
          ),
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

class _CorrectionDialog extends ConsumerStatefulWidget {
  const _CorrectionDialog();

  @override
  ConsumerState<_CorrectionDialog> createState() => _CorrectionDialogState();
}

class _CorrectionDialogState extends ConsumerState<_CorrectionDialog> {
  DateTime day = DateTime.now();
  TimeOfDay? inTime;
  TimeOfDay? outTime;
  final reason = TextEditingController();
  String? formError;
  bool saving = false;

  @override
  void dispose() {
    reason.dispose();
    super.dispose();
  }

  String _iso(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  String _hhmm(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Attendance correction'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Use this when a punch was missed. HR keeps the original record and the correction history.'),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Date'),
              subtitle: Text(_iso(day)),
              onTap: saving
                  ? null
                  : () async {
                      final picked = await showDatePicker(context: context, initialDate: day, firstDate: DateTime(2020), lastDate: DateTime.now());
                      if (picked != null) setState(() => day = picked);
                    },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Actual check-in'),
              subtitle: Text(inTime == null ? 'Optional' : _hhmm(inTime!)),
              onTap: saving
                  ? null
                  : () async {
                      final picked = await showTimePicker(context: context, initialTime: inTime ?? const TimeOfDay(hour: 8, minute: 30));
                      if (picked != null) setState(() => inTime = picked);
                    },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Actual check-out'),
              subtitle: Text(outTime == null ? 'Optional' : _hhmm(outTime!)),
              onTap: saving
                  ? null
                  : () async {
                      final picked = await showTimePicker(context: context, initialTime: outTime ?? const TimeOfDay(hour: 16, minute: 0));
                      if (picked != null) setState(() => outTime = picked);
                    },
            ),
            AppTextField(label: 'Reason', controller: reason, hintText: 'Forgot to punch / device issue', prefixIconData: Icons.notes_outlined, maxLines: 2),
            if (formError != null) ...[
              const SizedBox(height: 8),
              Text(formError!, style: const TextStyle(color: Color(0xFFB42318), fontWeight: FontWeight.w600)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(
          onPressed: saving
              ? null
              : () async {
                  if (inTime == null && outTime == null) {
                    setState(() => formError = 'Enter the actual check-in or check-out time.');
                    return;
                  }
                  setState(() {
                    saving = true;
                    formError = null;
                  });
                  try {
                    await ref.read(apiProvider).hrmRequestCorrection(
                          _iso(day),
                          inTime: inTime == null ? null : _hhmm(inTime!),
                          outTime: outTime == null ? null : _hhmm(outTime!),
                          reason: reason.text.trim(),
                        );
                    if (context.mounted) Navigator.pop(context, true);
                  } catch (err) {
                    if (mounted) {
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

  Future<void> _submit() async {
    if (fromDate.isEmpty || toDate.isEmpty) {
      showMessage(context, 'From date and to date are required');
      return;
    }
    setState(() => saving = true);
    try {
      await ref.read(apiProvider).requestWfh(fromDate, toDate, note.text.trim(), notifyTo.text.trim());
      if (mounted) Navigator.pop(context, true);
    } catch (err) {
      if (mounted) {
        setState(() => saving = false);
        showMessage(context, errorText(err));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final form = Column(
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
    );
    if (_isMobile(context)) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Work from home', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              form,
              const SizedBox(height: 12),
              FilledButton(onPressed: saving ? null : _submit, child: Text(saving ? 'Sending...' : 'Request')),
              TextButton(onPressed: saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
            ],
          ),
        ),
      );
    }
    return AlertDialog(
      title: const Text('Work from home'),
      content: form,
      actions: [
        TextButton(onPressed: saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: saving ? null : _submit, child: Text(saving ? 'Sending...' : 'Request')),
      ],
    );
  }
}

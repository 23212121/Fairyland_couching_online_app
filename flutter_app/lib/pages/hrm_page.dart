import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart';
import '../format.dart';
import '../widgets.dart';

class HrmPage extends ConsumerStatefulWidget {
  const HrmPage({super.key});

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

  List<String> get tabs => [
        'Home',
        'Attendance',
        'Leave',
        'Inbox',
        'Performance',
        'Apps',
        'Holiday',
        if (approver) 'Approver',
      ];

  @override
  void initState() {
    super.initState();
    loadHome();
  }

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
        case 'Leave':
          leave = await api.hrmLeave();
        case 'Inbox':
          inbox = await api.hrmInbox();
        case 'Performance':
          reviews = await api.hrmReviews();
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
    return Scaffold(
      appBar: AppBar(title: const Text('HRM')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Container(
                  color: Colors.white,
                  width: double.infinity,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (var i = 0; i < tabs.length; i++)
                          InkWell(
                            onTap: () => openTab(i),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                              decoration: BoxDecoration(
                                border: Border(bottom: BorderSide(color: tab == i ? const Color(0xFF0E6B56) : Colors.transparent, width: 3)),
                              ),
                              child: Text(
                                tabs[i],
                                style: TextStyle(
                                  fontWeight: tab == i ? FontWeight.w700 : FontWeight.w500,
                                  color: tab == i ? const Color(0xFF0E6B56) : const Color(0xFF5C6670),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 1),
                if (error != null) Padding(padding: const EdgeInsets.all(12), child: Text(error!)),
                Expanded(child: _body()),
              ],
            ),
    );
  }

  Widget _body() {
    return switch (tabs[tab]) {
      'Attendance' => _AttendancePane(board: board, onRefresh: () => openTab(tab), onDate: pickDate),
      'Leave' => _LeavePane(leave: leave, onRefresh: () => openTab(tab), onDate: pickDate),
      'Inbox' => _InboxPane(inbox: inbox),
      'Performance' => _ReviewPane(reviews: reviews, onRefresh: () => openTab(tab), onDate: pickDate),
      'Apps' => _AppsPane(onOpen: (name) => openTab(tabs.indexOf(name))),
      'Holiday' => _HolidayPane(holidays: holidays, canAdd: approver, onRefresh: () => openTab(tab), onDate: pickDate),
      'Approver' => _ApproverPane(approvals: approvals, onRefresh: () => openTab(tab)),
      _ => _HomePane(home: home, onRefresh: () => openTab(0), onDate: pickDate),
    };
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
            FilledButton(onPressed: () => _clock(context, ref, true), child: const Text('Web Clock-In')),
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
        await ref.read(apiProvider).hrmClockIn();
      } else {
        await ref.read(apiProvider).hrmClockOut();
      }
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
        TextField(controller: post, maxLines: 3, decoration: const InputDecoration(labelText: 'Write your post here')),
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

class _AttendancePane extends ConsumerWidget {
  const _AttendancePane({required this.board, required this.onRefresh, required this.onDate});

  final Map<String, dynamic> board;
  final Future<void> Function() onRefresh;
  final Future<String?> Function(String current) onDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = (board['logs'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final requests = (board['requests'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    return _Frame(
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _StatCard(title: 'Today in', value: board['inTime']?.toString() ?? '—'),
            _StatCard(title: 'Today out', value: board['outTime']?.toString() ?? '—'),
            _StatCard(title: 'Shift', value: '10:00 AM – 7:00 PM'),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton(
              onPressed: () async {
                try {
                  await ref.read(apiProvider).hrmClockIn();
                  await onRefresh();
                } catch (err) {
                  if (context.mounted) showMessage(context, errorText(err));
                }
              },
              child: const Text('Web Clock-In'),
            ),
            OutlinedButton(
              onPressed: () async {
                try {
                  await ref.read(apiProvider).hrmClockOut();
                  await onRefresh();
                } catch (err) {
                  if (context.mounted) showMessage(context, errorText(err));
                }
              },
              child: const Text('Web Clock-Out'),
            ),
            OutlinedButton(
              onPressed: () async {
                final saved = await showDialog<bool>(context: context, builder: (context) => _WfhDialog(onDate: onDate));
                if (saved == true) await onRefresh();
              },
              child: const Text('Work From Home'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const _Heading('Attendance log'),
        _Panel(
          child: logs.isEmpty
              ? const Text('No attendance logs yet.')
              : Column(
                  children: [
                    for (final row in logs)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(row['day']?.toString() ?? ''),
                        subtitle: Text('In ${row['inTime'] ?? '—'} · Out ${row['outTime'] ?? '—'} · ${row['status'] ?? ''}'),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 16),
        const _Heading('Work from home'),
        _Panel(
          child: requests.isEmpty
              ? const Text('No work from home requests.')
              : Column(
                  children: [
                    for (final row in requests)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('${row['fromDate']} to ${row['toDate']}'),
                        subtitle: Text('${row['note'] ?? ''} · Notify ${row['notifyTo'] ?? '—'}\n${row['status']}'),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _LeavePane extends ConsumerStatefulWidget {
  const _LeavePane({required this.leave, required this.onRefresh, required this.onDate});

  final Map<String, dynamic> leave;
  final Future<void> Function() onRefresh;
  final Future<String?> Function(String current) onDate;

  @override
  ConsumerState<_LeavePane> createState() => _LeavePaneState();
}

class _LeavePaneState extends ConsumerState<_LeavePane> {
  String leaveType = '';
  String fromDate = '';
  String toDate = '';
  final reason = TextEditingController();
  bool saving = false;
  bool applying = false;

  List<Map<String, dynamic>> get _balances =>
      (widget.leave['balances'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();

  void _syncType() {
    final names = [for (final item in _balances) item['leaveType']?.toString() ?? ''].where((name) => name.isNotEmpty).toList();
    if (names.isNotEmpty && !names.contains(leaveType)) leaveType = names.first;
  }

  @override
  void initState() {
    super.initState();
    _syncType();
  }

  @override
  void didUpdateWidget(covariant _LeavePane oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncType();
  }

  @override
  void dispose() {
    reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pending = (widget.leave['pending'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final history = (widget.leave['history'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final balances = _balances;
    final types = [for (final item in balances) item['leaveType']?.toString() ?? ''].where((name) => name.isNotEmpty).toList();
    return _Frame(
      children: [
        Row(
          children: [
            const Expanded(child: _Heading('Leave balances')),
            PopupMenuButton<String>(
              tooltip: 'Leave options',
              icon: const Icon(Icons.more_vert),
              onSelected: (value) {
                if (value == 'apply') setState(() => applying = true);
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'apply', child: Text('Apply leave')),
              ],
            ),
          ],
        ),
        _BalanceRings(balances: balances),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final chart = _Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Leave type requests', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 12),
                  _RequestDonut(balances: balances),
                ],
              ),
            );
            if (!applying) return chart;
            final form = _Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('Apply leave', style: Theme.of(context).textTheme.titleMedium)),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: saving ? null : () => setState(() => applying = false),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (types.isEmpty)
                    const Text('Leave types appear after an administrator sets the day counts.')
                  else
                    DropdownButtonFormField<String>(
                      key: ValueKey(leaveType),
                      initialValue: types.contains(leaveType) ? leaveType : types.first,
                      decoration: const InputDecoration(labelText: 'Leave type'),
                      items: [
                        for (final item in balances)
                          DropdownMenuItem(
                            value: item['leaveType'].toString(),
                            child: Text('${item['leaveType']} · ${item['quota']} days'),
                          ),
                      ],
                      onChanged: saving ? null : (value) => setState(() => leaveType = value ?? leaveType),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: _DateField(label: 'From', value: fromDate, onPick: () async {
                        final value = await widget.onDate(fromDate);
                        if (value != null) setState(() => fromDate = value);
                      })),
                      const SizedBox(width: 12),
                      Expanded(child: _DateField(label: 'To', value: toDate, onPick: () async {
                        final value = await widget.onDate(toDate);
                        if (value != null) setState(() => toDate = value);
                      })),
                    ],
                  ),
                  TextField(controller: reason, decoration: const InputDecoration(labelText: 'Reason', hintText: 'Optional')),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton(
                      style: FilledButton.styleFrom(minimumSize: const Size(160, 44)),
                      onPressed: saving
                          ? null
                          : () async {
                              if (fromDate.isEmpty || toDate.isEmpty) {
                                showMessage(context, 'Leave type and dates are required');
                                return;
                              }
                              setState(() => saving = true);
                              try {
                                await ref.read(apiProvider).requestLeave(leaveType, fromDate, toDate, reason.text.trim());
                                reason.clear();
                                fromDate = '';
                                toDate = '';
                                applying = false;
                                if (context.mounted) showMessage(context, 'Leave submitted for approval');
                                await widget.onRefresh();
                              } catch (err) {
                                if (context.mounted) showMessage(context, errorText(err));
                              } finally {
                                if (mounted) setState(() => saving = false);
                              }
                            },
                      child: Text(saving ? 'Submitting...' : 'Submit leave'),
                    ),
                  ),
                ],
              ),
            );
            if (constraints.maxWidth < 760) {
              return Column(children: [chart, const SizedBox(height: 12), form]);
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: chart),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: form),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        const _Heading('Pending'),
        _Panel(
          child: pending.isEmpty
              ? const Text('No pending leave requests.')
              : Column(
                  children: [
                    for (final row in pending)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('${row['leaveType']} · ${row['fromDate']} to ${row['toDate']}'),
                        subtitle: Text(row['reason']?.toString() ?? ''),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 16),
        const _Heading('History'),
        _Panel(
          child: history.isEmpty
              ? const Text('No leave recorded yet.')
              : Column(
                  children: [
                    for (final row in history)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('${row['leaveType']} · ${row['status']}'),
                        subtitle: Text('${row['fromDate']} to ${row['toDate']}\n${row['approverRemarks'] ?? ''}'),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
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
        DropdownButtonFormField<int>(
          key: ValueKey(rating),
          initialValue: rating,
          decoration: const InputDecoration(labelText: 'Rating'),
          items: [for (var value = 1; value <= 5; value++) DropdownMenuItem(value: value, child: Text('$value'))],
          onChanged: (value) => setState(() => rating = value ?? rating),
        ),
        TextField(controller: strengths, decoration: const InputDecoration(labelText: 'Strengths')),
        TextField(controller: improvements, decoration: const InputDecoration(labelText: 'Improvements')),
        TextField(controller: remarks, maxLines: 2, decoration: const InputDecoration(labelText: 'Manager remarks')),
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
        ListTile(title: const Text('Request leave'), subtitle: const Text('Leave type, from date, and to date are required.'), onTap: () => onOpen('Leave')),
        ListTile(title: const Text('Work from home'), subtitle: const Text('From date and to date are required. Note and who to notify are optional.'), onTap: () => onOpen('Attendance')),
        ListTile(title: const Text('Holiday calendar'), subtitle: const Text('Date and reason are required when an administrator adds a holiday.'), onTap: () => onOpen('Holiday')),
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
          TextField(controller: reason, decoration: const InputDecoration(labelText: 'Reason', hintText: 'Diwali, Founders Day')),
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
        constraints: const BoxConstraints(maxWidth: 1080),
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

class _DateField extends StatelessWidget {
  const _DateField({required this.label, required this.value, required this.onPick});

  final String label;
  final String value;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPick,
      borderRadius: BorderRadius.circular(14),
      child: InputDecorator(
        decoration: InputDecoration(labelText: label),
        child: Text(value.isEmpty ? 'Required' : value),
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
          TextField(controller: note, decoration: const InputDecoration(labelText: 'Note', hintText: 'Type here')),
          TextField(controller: notifyTo, decoration: const InputDecoration(labelText: 'Notify', hintText: 'Search employee')),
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

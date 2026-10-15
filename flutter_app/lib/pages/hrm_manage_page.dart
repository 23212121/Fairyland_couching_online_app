import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../widgets.dart';

class HrmManagePage extends ConsumerStatefulWidget {
  const HrmManagePage({super.key});

  @override
  ConsumerState<HrmManagePage> createState() => _HrmManagePageState();
}

class _HrmManagePageState extends ConsumerState<HrmManagePage> {
  bool loading = true;
  String? error;
  String filter = 'All';
  List<Map<String, dynamic>> policies = [];
  List<Map<String, dynamic>> announcements = [];
  List<Map<String, dynamic>> leave = [];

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
    try {
      final data = await ref.read(apiProvider).hrmManage();
      if (!mounted) return;
      setState(() {
        policies = _rows(data['policies']);
        announcements = _rows(data['announcements']);
        leave = _rows(data['leave']);
        loading = false;
        error = null;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        loading = false;
      });
    }
  }

  List<Map<String, dynamic>> _rows(Object? raw) {
    return (raw as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  @override
  Widget build(BuildContext context) {
    if (!isAdmin(ref.watch(sessionProvider).role)) {
      return Scaffold(
        appBar: AppBar(title: const Text('HRM manage')),
        body: const Center(child: Text('Only an administrator can manage HRM')),
      );
    }
    final shown = leave.where((row) => filter == 'All' || row['status'] == filter).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('HRM manage')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                  children: [
                    if (error != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(error!)),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final manage = _ManageFields(policies: policies, announcements: announcements, onSaved: load);
                        final queue = _LeaveQueue(
                          rows: shown,
                          filter: filter,
                          onFilter: (value) => setState(() => filter = value),
                          onRefresh: load,
                        );
                        if (constraints.maxWidth < 860) {
                          return Column(children: [manage, const SizedBox(height: 16), queue]);
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 5, child: manage),
                            const SizedBox(width: 16),
                            Expanded(flex: 6, child: queue),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
    );
  }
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
                  DropdownButtonFormField<String>(
                    key: ValueKey(selected ?? names.first),
                    initialValue: names.contains(selected) ? selected : names.first,
                    decoration: const InputDecoration(labelText: 'Leave type'),
                    items: [
                      for (final name in names) DropdownMenuItem(value: name, child: Text(name)),
                    ],
                    onChanged: savingType ? null : _pick,
                  ),
                const SizedBox(height: 8),
                TextField(controller: typeName, decoration: const InputDecoration(labelText: 'Leave type name', hintText: 'Sick, Paternity, Maternity')),
                const SizedBox(height: 8),
                TextField(
                  controller: days,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Days provided'),
                ),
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
                TextField(controller: title, decoration: const InputDecoration(labelText: 'Title')),
                const SizedBox(height: 8),
                TextField(controller: message, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Message')),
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

class _LeaveQueue extends StatelessWidget {
  const _LeaveQueue({required this.rows, required this.filter, required this.onFilter, required this.onRefresh});

  final List<Map<String, dynamic>> rows;
  final String filter;
  final ValueChanged<String> onFilter;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    const filters = ['All', 'Pending', 'Approved', 'Rejected'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Employee leave', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final name in filters)
              ChoiceChip(
                label: Text(name),
                selected: filter == name,
                onSelected: (_) => onFilter(name),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: rows.isEmpty
                ? const Text('No employee leave for this view.')
                : Column(
                    children: [
                      for (final row in rows) _LeaveRow(row: row, onRefresh: onRefresh),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

class _LeaveRow extends StatelessWidget {
  const _LeaveRow({required this.row, required this.onRefresh});

  final Map<String, dynamic> row;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final pending = row['status'] == 'Pending';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${row['personName']} · ${row['leaveType']}', style: Theme.of(context).textTheme.titleSmall),
                Text('${row['fromDate']} to ${row['toDate']}'),
                if ((row['reason']?.toString() ?? '').isNotEmpty) Text(row['reason'].toString()),
                Text(row['status']?.toString() ?? ''),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (pending)
            _LeaveActions(id: row['id'].toString(), onRefresh: onRefresh)
          else
            Text(row['approverRemarks']?.toString() ?? ''),
        ],
      ),
    );
  }
}

class _LeaveActions extends ConsumerStatefulWidget {
  const _LeaveActions({required this.id, required this.onRefresh});

  final String id;
  final Future<void> Function() onRefresh;

  @override
  ConsumerState<_LeaveActions> createState() => _LeaveActionsState();
}

class _LeaveActionsState extends ConsumerState<_LeaveActions> {
  final remarks = TextEditingController();
  bool saving = false;

  @override
  void dispose() {
    remarks.dispose();
    super.dispose();
  }

  Future<void> decide(String status) async {
    setState(() => saving = true);
    try {
      await ref.read(apiProvider).decideLeave(widget.id, status, remarks.text.trim());
      await widget.onRefresh();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 168,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(controller: remarks, decoration: const InputDecoration(labelText: 'Remarks', isDense: true)),
          Align(alignment: Alignment.centerRight, child: TextButton(onPressed: saving ? null : () => decide('Approved'), child: const Text('Approve'))),
          Align(alignment: Alignment.centerRight, child: TextButton(onPressed: saving ? null : () => decide('Rejected'), child: const Text('Reject'))),
        ],
      ),
    );
  }
}

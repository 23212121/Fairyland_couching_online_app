import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../widgets.dart';
import 'hrm_leave_admin_page.dart';

class HrmManagePage extends ConsumerStatefulWidget {
  const HrmManagePage({super.key});

  @override
  ConsumerState<HrmManagePage> createState() => _HrmManagePageState();
}

class _HrmManagePageState extends ConsumerState<HrmManagePage> {
  bool loading = true;
  String? error;
  int tab = 0;
  List<Map<String, dynamic>> policies = [];
  List<Map<String, dynamic>> announcements = [];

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
        appBar: fairylandAppBar(context, title: 'HRM manage'),
        body: const Center(child: Text('Only an administrator can manage HRM')),
      );
    }
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F8),
      appBar: fairylandAppBar(context, title: 'HRM manage'),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Row(
                    children: [
                      ChoiceChip(label: const Text('Leave administration'), selected: tab == 0, onSelected: (_) => setState(() => tab = 0)),
                      const SizedBox(width: 8),
                      ChoiceChip(label: const Text('Policies'), selected: tab == 1, onSelected: (_) => setState(() => tab = 1)),
                    ],
                  ),
                ),
                if (error != null) Padding(padding: const EdgeInsets.all(12), child: Text(error!)),
                Expanded(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 880),
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                        children: [
                          if (tab == 0) const HrmLeaveAdminPane() else _ManageFields(policies: policies, announcements: announcements, onSaved: load),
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


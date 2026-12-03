import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../widgets.dart';
import 'school_theme.dart';

class SchoolEventsPage extends ConsumerStatefulWidget {
  const SchoolEventsPage({super.key});

  @override
  ConsumerState<SchoolEventsPage> createState() => _SchoolEventsPageState();
}

class _SchoolEventsPageState extends ConsumerState<SchoolEventsPage> {
  List<Map<String, dynamic>> items = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = items.isEmpty;
      error = null;
    });
    try {
      final rows = await ref.read(apiProvider).schoolEvents();
      if (!mounted) return;
      setState(() {
        items = rows;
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

  Future<void> _create() async {
    final title = TextEditingController();
    final description = TextEditingController();
    var type = 'EVENT';
    var date = DateTime.now().add(const Duration(days: 1));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('School event'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppTextField(label: 'Title', controller: title, isRequired: true),
                const AppFormFieldGap(),
                AppDropdownField<String>(
                  label: 'Type',
                  value: type,
                  items: const [
                    DropdownMenuItem(value: 'EVENT', child: Text('Event')),
                    DropdownMenuItem(value: 'HOLIDAY', child: Text('Holiday')),
                    DropdownMenuItem(value: 'EXAM', child: Text('Examination')),
                    DropdownMenuItem(value: 'PTM', child: Text('Parent-teacher meeting')),
                    DropdownMenuItem(value: 'SPORTS', child: Text('Sports')),
                  ],
                  onChanged: (value) => setLocal(() => type = value ?? 'EVENT'),
                ),
                const AppFormFieldGap(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Date'),
                  subtitle: Text('${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}'),
                  onTap: () async {
                    final picked = await showDatePicker(context: ctx, initialDate: date, firstDate: DateTime(2024), lastDate: DateTime(2032));
                    if (picked != null) setLocal(() => date = picked);
                  },
                ),
                AppTextField(label: 'Description', controller: description, maxLines: 3, minLines: 2),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok != true || title.text.trim().isEmpty) return;
    try {
      await ref.read(apiProvider).createSchoolEvent({
        'title': title.text.trim(),
        'eventDate': '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
        'eventType': type,
        'audience': 'ALL',
        'description': description.text.trim(),
      });
      await load();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = isAdmin(ref.watch(sessionProvider).role);
    return ColoredBox(
      color: SchoolTheme.pageBg,
      child: RefreshIndicator(
        onRefresh: load,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                Expanded(child: Text('Events & calendar', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800))),
                if (admin) FilledButton.icon(onPressed: _create, icon: const Icon(Icons.add), label: const Text('Add event')),
              ],
            ),
            const SizedBox(height: 8),
            const Text('Holidays, exams, PTMs and school events. Existing HRM holidays stay in Leave.'),
            if (error != null) ...[
              const SizedBox(height: 12),
              Text(error!, style: const TextStyle(color: AppColors.error)),
            ],
            const SizedBox(height: 16),
            if (loading && items.isEmpty)
              const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()))
            else if (items.isEmpty)
              const EmptyView(title: 'No upcoming events', detail: 'Admin can add holidays, exams and school events here.')
            else
              for (final item in items)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: CircleAvatar(child: Text((item['eventType']?.toString() ?? 'E')[0])),
                    title: Text(item['title']?.toString() ?? 'Event'),
                    subtitle: Text('${item['eventDate'] ?? ''} · ${item['eventType'] ?? ''}'),
                    trailing: admin
                        ? IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              await ref.read(apiProvider).deleteSchoolEvent(item['id'].toString());
                              await load();
                            },
                          )
                        : null,
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

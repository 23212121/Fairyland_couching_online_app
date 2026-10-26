import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../widgets.dart';

/// Send platform message / announcement (dashboard quick action).
class AdminBroadcastPage extends ConsumerStatefulWidget {
  const AdminBroadcastPage({super.key});

  @override
  ConsumerState<AdminBroadcastPage> createState() => _AdminBroadcastPageState();
}

class _AdminBroadcastPageState extends ConsumerState<AdminBroadcastPage> {
  final title = TextEditingController();
  final body = TextEditingController();
  String audience = 'ALL';
  bool saving = false;

  @override
  void dispose() {
    title.dispose();
    body.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (title.text.trim().isEmpty || body.text.trim().isEmpty) {
      showMessage(context, 'Enter title and message');
      return;
    }
    setState(() => saving = true);
    try {
      await ref.read(apiProvider).createAnnouncement({
        'title': title.text.trim(),
        'body': body.text.trim(),
        'audience': audience,
        'courseId': null,
        'subjectId': null,
      });
      if (!mounted) return;
      showMessage(context, 'Message sent');
      context.pop();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: fairylandAppBar(context, title: 'Send message'),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE5E7EB)),
              ),
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Broadcast message', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  const Text('Students and teachers see this in Inbox / announcements.'),
                  const AppFormFieldGap(),
                  AppTextField(label: 'Subject', controller: title, isRequired: true, prefixIconData: Icons.title),
                  const AppFormFieldGap(),
                  AppTextField(label: 'Message', controller: body, isRequired: true, maxLines: 5, prefixIconData: Icons.message_outlined),
                  const AppFormFieldGap(),
                  AppDropdownField<String>(
                    label: 'Audience',
                    value: audience,
                    prefixIconData: Icons.groups_outlined,
                    items: const [
                      DropdownMenuItem(value: 'ALL', child: Text('Everyone on the platform')),
                      DropdownMenuItem(value: 'COURSE', child: Text('Course subscribers (pick course later)')),
                    ],
                    onChanged: (v) => setState(() => audience = v ?? 'ALL'),
                  ),
                  const AppFormFieldGap(height: 24),
                  FilledButton(
                    onPressed: saving ? null : _send,
                    child: saving ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Send message'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

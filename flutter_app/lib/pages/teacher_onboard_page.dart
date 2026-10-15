import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../widgets.dart';

class TeacherOnboardPage extends ConsumerStatefulWidget {
  const TeacherOnboardPage({super.key});

  @override
  ConsumerState<TeacherOnboardPage> createState() => _TeacherOnboardPageState();
}

class _TeacherOnboardPageState extends ConsumerState<TeacherOnboardPage> {
  final name = TextEditingController();
  final phone = TextEditingController();
  final qualification = TextEditingController();
  final highest = TextEditingController();
  final joining = TextEditingController();
  final ending = TextEditingController();
  String contract = 'CONTRACT';
  List<Map<String, dynamic>> rows = [];
  bool loading = true;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    joining.text = '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    load();
  }

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    qualification.dispose();
    highest.dispose();
    joining.dispose();
    ending.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final loaded = await ref.read(apiProvider).teacherOnboarding();
      if (mounted) setState(() { rows = loaded; loading = false; });
    } catch (error) {
      if (mounted) {
        setState(() => loading = false);
        showMessage(context, errorText(error));
      }
    }
  }

  Future<void> save() async {
    if (!isAdmin(ref.read(sessionProvider).role)) {
      showMessage(context, 'Only an administrator can save a teacher');
      return;
    }
    setState(() => saving = true);
    try {
      await ref.read(apiProvider).addTeacherOnboarding({
        'fullName': name.text.trim(),
        'phone': phone.text.trim(),
        'qualification': qualification.text.trim(),
        'highestQualification': highest.text.trim(),
        'joiningDate': joining.text.trim(),
        'endDate': ending.text.trim().isEmpty ? null : ending.text.trim(),
        'contractType': contract,
      });
      name.clear();
      phone.clear();
      qualification.clear();
      highest.clear();
      ending.clear();
      await load();
      if (mounted) showMessage(context, 'Teacher onboard saved');
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = isAdmin(ref.watch(sessionProvider).role);
    return Scaffold(
      appBar: AppBar(title: const Text('Teacher onboard')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
          TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone number')),
          TextField(controller: qualification, decoration: const InputDecoration(labelText: 'Qualification')),
          TextField(controller: highest, decoration: const InputDecoration(labelText: 'High qualification')),
          TextField(controller: joining, decoration: const InputDecoration(labelText: 'Joining date', hintText: '2026-10-14')),
          TextField(controller: ending, decoration: const InputDecoration(labelText: 'End date', hintText: 'Leave blank if open')),
          DropdownButtonFormField<String>(
            key: ValueKey(contract),
            initialValue: contract,
            decoration: const InputDecoration(labelText: 'Contract type'),
            items: const [
              DropdownMenuItem(value: 'CONTRACT', child: Text('Contract')),
              DropdownMenuItem(value: 'PERMANENT', child: Text('Permanent')),
            ],
            onChanged: admin ? (value) => setState(() => contract = value ?? contract) : null,
          ),
          const SizedBox(height: 12),
          if (admin)
            FilledButton(onPressed: saving ? null : save, child: Text(saving ? 'Saving...' : 'Save teacher'))
          else
            const Text('Only an administrator can write this form.'),
          const SizedBox(height: 20),
          Text('Onboarded teachers', style: Theme.of(context).textTheme.titleMedium),
          if (loading) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
          if (!loading && rows.isEmpty) const EmptyView(title: 'No teachers onboarded yet'),
          for (final row in rows)
            Card(
              child: ListTile(
                title: Text(row['fullName']?.toString() ?? ''),
                subtitle: Text('${row['phone'] ?? ''}\n${row['qualification'] ?? ''} · ${row['highestQualification'] ?? ''}\n${row['joiningDate'] ?? ''} to ${row['endDate'] ?? 'open'} · ${row['contractType'] == 'PERMANENT' ? 'Permanent' : 'Contract'}'),
                isThreeLine: true,
              ),
            ),
        ],
      ),
    );
  }
}

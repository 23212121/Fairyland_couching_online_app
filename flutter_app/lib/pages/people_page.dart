import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../widgets.dart';

class PeoplePage extends ConsumerStatefulWidget {
  const PeoplePage({super.key});

  @override
  ConsumerState<PeoplePage> createState() => _PeoplePageState();
}

class _PeoplePageState extends ConsumerState<PeoplePage> {
  late Future<List<Map<String, dynamic>>> future;

  @override
  void initState() {
    super.initState();
    future = ref.read(apiProvider).users();
  }

  Future<void> create() async {
    final role = ref.read(sessionProvider).role;
    final roles = role == 'SUPER_ADMIN' ? ['ADMIN', 'TEACHER', 'STUDENT'] : ['TEACHER', 'STUDENT'];
    final name = TextEditingController();
    final email = TextEditingController();
    final password = TextEditingController();
    var selected = roles.first;
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('New account'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTextField(label: 'Full name', controller: name, prefixIconData: Icons.person_outline),
              const AppFormFieldGap(height: 12),
              AppTextField(label: 'Email', controller: email, keyboardType: TextInputType.emailAddress, prefixIconData: Icons.mail_outline),
              const AppFormFieldGap(height: 12),
              AppTextField(label: 'Password', controller: password, obscureText: true, prefixIconData: Icons.lock_outline),
              const AppFormFieldGap(height: 12),
              AppDropdownField<String>(
                label: 'Role',
                value: selected,
                prefixIconData: Icons.badge_outlined,
                items: [for (final item in roles) DropdownMenuItem(value: item, child: Text(roleLabel(item)))],
                onChanged: (value) => setLocal(() => selected = value ?? selected),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Create')),
          ],
        ),
      ),
    );
    if (saved != true) return;
    try {
      await ref.read(apiProvider).createUser({
        'fullName': name.text.trim(),
        'email': email.text.trim(),
        'password': password.text,
        'role': selected,
      });
      setState(() => future = ref.read(apiProvider).users());
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(onPressed: create, icon: const Icon(Icons.person_add_alt), label: const Text('Account')),
      body: FutureBuilder(
        future: future,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return snapshot.hasError ? EmptyView(title: errorText(snapshot.error!)) : const Center(child: CircularProgressIndicator());
          }
          final people = snapshot.data!;
          return ListView.builder(
            itemCount: people.length,
            itemBuilder: (context, index) {
              final person = people[index];
              final active = person['active'] == true;
              return ListTile(
                title: Text(person['fullName']?.toString() ?? ''),
                subtitle: Text(
                  [
                    if (person['publicId'] != null && person['publicId'].toString().isNotEmpty) person['publicId'].toString(),
                    person['email'],
                    roleLabel(person['role']?.toString()),
                  ].join(' · '),
                ),
                trailing: Switch(
                  value: active,
                  onChanged: (value) async {
                    try {
                      await ref.read(apiProvider).setUserActive(person['id'].toString(), value);
                      setState(() => future = ref.read(apiProvider).users());
                    } catch (error) {
                      if (context.mounted) showMessage(context, errorText(error));
                    }
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}

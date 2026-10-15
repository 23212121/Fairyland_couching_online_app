import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart';
import '../session.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final email = TextEditingController();
  final password = TextEditingController();
  final server = TextEditingController();
  bool busy = false;

  @override
  void initState() {
    super.initState();
    server.text = ref.read(sessionProvider).apiBase;
  }

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    server.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    setState(() => busy = true);
    try {
      await ref.read(sessionProvider).setApiBase(server.text);
      await ref.read(apiProvider).login(email.text.trim(), password.text);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorText(error))));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 36),
            Text('Fairyland', style: Theme.of(context).textTheme.displaySmall?.copyWith(color: const Color(0xFF0E6B56), fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text('Online coaching for live classes, quizzes, and course folders.', style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 28),
            TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
            const SizedBox(height: 12),
            TextField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
            const SizedBox(height: 12),
            TextField(controller: server, decoration: const InputDecoration(labelText: 'Server', helperText: 'Browser: http://localhost:9080. Android emulator: http://10.0.2.2:9080')),
            const SizedBox(height: 20),
            FilledButton(onPressed: busy ? null : submit, child: Text(busy ? 'Signing in...' : 'Sign in')),
          ],
        ),
      ),
    );
  }
}

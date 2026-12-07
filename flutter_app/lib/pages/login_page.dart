import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../theme/app_theme.dart';
import '../widgets/app_text_field.dart';
import '../widgets/fairyland_logo.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final email = TextEditingController();
  final password = TextEditingController();
  final newPassword = TextEditingController();
  final confirmPassword = TextEditingController();
  bool busy = false;
  bool resetting = false;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    newPassword.dispose();
    confirmPassword.dispose();
    super.dispose();
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> submit() async {
    if (busy) return;
    final mail = email.text.trim();
    if (mail.isEmpty || !mail.contains('@')) {
      _message('Enter a valid email address');
      return;
    }
    if (password.text.isEmpty) {
      _message('Enter your password');
      return;
    }
    setState(() => busy = true);
    try {
      await ref.read(apiProvider).login(mail, password.text);
      if (!mounted) return;
      final session = ref.read(sessionProvider);
      context.go(signedInHomePath(session.role, session.studentType));
    } catch (error) {
      _message(errorText(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> reset() async {
    if (busy) return;
    final mail = email.text.trim();
    if (mail.isEmpty || !mail.contains('@')) {
      _message('Enter the account email first');
      return;
    }
    if (newPassword.text.length < 8) {
      _message('Use a password of at least 8 characters');
      return;
    }
    if (newPassword.text != confirmPassword.text) {
      _message('New password and confirmation do not match');
      return;
    }
    setState(() => busy = true);
    try {
      await ref.read(apiProvider).resetPassword(mail, newPassword.text);
      if (!mounted) return;
      setState(() {
        resetting = false;
        password.text = '';
        newPassword.clear();
        confirmPassword.clear();
      });
      _message('Password updated. Sign in with the new password.');
    } catch (error) {
      _message(errorText(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: _LoginBackdrop()),
          SafeArea(
            child: Column(
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(24, 16, 24, 4),
                  child: Text(
                    'Fairyland Group Of Education',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                      letterSpacing: 0.4,
                      shadows: [Shadow(color: Color(0x66000000), blurRadius: 12, offset: Offset(0, 2))],
                    ),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: ListView(
                        shrinkWrap: true,
                        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                        children: [
                          AutofillGroup(
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.38),
                                borderRadius: BorderRadius.circular(28),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.72)),
                                boxShadow: [
                                  BoxShadow(color: AppColors.primary.withValues(alpha: 0.16), blurRadius: 36, offset: const Offset(0, 18)),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const Center(child: FairylandLogo(height: 72)),
                                  const SizedBox(height: 8),
                                  Text(
                                    resetting
                                        ? 'Enter the account email and a new password.'
                                        : 'Online coaching for live classes, quizzes, and course folders.',
                                    style: TextStyle(color: AppColors.ink.withValues(alpha: 0.78), fontSize: 15, height: 1.4),
                                  ),
                                  const SizedBox(height: 22),
                                  AppTextField(
                                    label: 'Email',
                                    controller: email,
                                    keyboardType: TextInputType.emailAddress,
                                    textInputAction: TextInputAction.next,
                                    prefixIconData: Icons.mail_outline_rounded,
                                    autofillHints: const [AutofillHints.email],
                                    fillColor: AppColors.fieldFill,
                                    isRequired: true,
                                  ),
                                  const AppFormFieldGap(height: 14),
                                  if (!resetting)
                                    AppTextField(
                                      label: 'Password',
                                      controller: password,
                                      obscureText: true,
                                      textInputAction: TextInputAction.done,
                                      onSubmitted: busy ? null : (_) => submit(),
                                      prefixIconData: Icons.lock_outline_rounded,
                                      autofillHints: const [AutofillHints.password],
                                      fillColor: AppColors.fieldFill,
                                      isRequired: true,
                                    ),
                                  if (resetting) ...[
                                    AppTextField(
                                      label: 'New password',
                                      controller: newPassword,
                                      obscureText: true,
                                      textInputAction: TextInputAction.next,
                                      prefixIconData: Icons.lock_outline_rounded,
                                      helperText: 'At least 8 characters',
                                      fillColor: AppColors.fieldFill,
                                      isRequired: true,
                                    ),
                                    const AppFormFieldGap(height: 14),
                                    AppTextField(
                                      label: 'Confirm new password',
                                      controller: confirmPassword,
                                      obscureText: true,
                                      textInputAction: TextInputAction.done,
                                      onSubmitted: busy ? null : (_) => reset(),
                                      prefixIconData: Icons.lock_reset_rounded,
                                      fillColor: AppColors.fieldFill,
                                      isRequired: true,
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton(
                                      onPressed: busy
                                          ? null
                                          : () => setState(() {
                                                resetting = !resetting;
                                              }),
                                      child: Text(resetting ? 'Back to sign in' : 'Forgot password?'),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  FilledButton(
                                    onPressed: busy ? null : (resetting ? reset : submit),
                                    child: Text(busy ? 'Please wait...' : (resetting ? 'Save new password' : 'Sign in')),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LoginBackdrop extends StatelessWidget {
  const _LoginBackdrop();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF083E33), AppColors.primary, Color(0xFFE7F3EE), AppColors.scaffold],
          stops: [0, 0.28, 0.68, 1],
        ),
      ),
      child: const Stack(
        children: [
          Positioned(top: -80, right: -40, child: _Glow(size: 260, color: Color(0x66B8893A))),
          Positioned(bottom: -90, left: -50, child: _Glow(size: 280, color: Color(0x550E6B56))),
          Positioned(top: 120, left: 36, child: _Glow(size: 140, color: Color(0x33FFFFFF))),
          Positioned(
            left: 28,
            bottom: 36,
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.55,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _DataChip('Courses', '12'),
                    SizedBox(height: 10),
                    _DataChip('Live classes', '4'),
                    SizedBox(height: 10),
                    _DataChip('Quizzes', '18'),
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

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );
  }
}

class _DataChip extends StatelessWidget {
  const _DataChip(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18)),
          const SizedBox(width: 8),
          Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.88))),
        ],
      ),
    );
  }
}

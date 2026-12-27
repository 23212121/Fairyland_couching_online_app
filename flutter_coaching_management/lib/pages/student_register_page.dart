import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../login_form_sync.dart';
import '../theme/app_theme.dart';
import '../theme/coach_layout.dart';
import '../widgets/app_text_field.dart';
import '../widgets/coaching_app_header.dart';
import '../widgets/fairyland_logo.dart';
import '../widgets/portal_scaffold.dart';

class StudentRegisterPage extends ConsumerStatefulWidget {
  const StudentRegisterPage({super.key});

  @override
  ConsumerState<StudentRegisterPage> createState() => _StudentRegisterPageState();
}

class _StudentRegisterPageState extends ConsumerState<StudentRegisterPage> {
  final name = TextEditingController();
  final mobile = TextEditingController();
  final password = TextEditingController();
  bool busy = false;
  String? inlineError;

  @override
  void dispose() {
    name.dispose();
    mobile.dispose();
    password.dispose();
    super.dispose();
  }

  void _showError(String text) {
    setState(() => inlineError = text);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
    );
  }

  String _digits(String value) => value.replaceAll(RegExp(r'\D'), '');

  bool _validMobile(String value) {
    var digits = _digits(value);
    if (digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    }
    return RegExp(r'^[6-9]\d{9}$').hasMatch(digits);
  }

  Future<void> submit() async {
    if (busy) return;
    await dismissLoginKeyboard();
    final fullName = readLoginField(name, 'Name').trim();
    final phone = readLoginField(mobile, 'Mobile Number').trim();
    final pass = readLoginField(password, 'Password');
    if (fullName.length < 2) {
      _showError('Enter your name');
      return;
    }
    if (!_validMobile(phone)) {
      _showError('Enter a valid 10-digit mobile number');
      return;
    }
    if (pass.length < 8) {
      _showError('Use a password of 8 to 80 characters');
      return;
    }
    setState(() {
      busy = true;
      inlineError = null;
    });
    try {
      await ref.read(apiProvider).registerCoachingStudent(
            fullName: fullName,
            mobile: phone,
            password: pass,
          );
      if (!mounted) return;
      context.go('/login?registered=1');
    } catch (error) {
      _showError(errorText(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final compact = !CoachLayout.pinSidebar(context);
    return Scaffold(
      resizeToAvoidBottomInset: true,
      drawer: compact ? const CoachingGuestMenu() : null,
      body: Column(
        children: [
          Builder(
            builder: (context) => CoachingAppHeader(
              title: 'Fairyland Coaching',
              onOpenMenu: compact ? () => Scaffold.of(context).openDrawer() : null,
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF083E33), AppColors.primary, Color(0xFFE7F3EE), AppColors.scaffold],
                        stops: [0, 0.28, 0.68, 1],
                      ),
                    ),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: PortalScrollBody(
                    alignTopOnWide: true,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Padding(
                        padding: CoachLayout.portalScreenPadding(context),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Fairyland · Student registration',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: CoachLayout.portalTitleSize(context),
                                fontWeight: FontWeight.w800,
                                height: 1.2,
                                letterSpacing: 0.4,
                                shadows: const [Shadow(color: Color(0x66000000), blurRadius: 12, offset: Offset(0, 2))],
                              ),
                            ),
                            const SizedBox(height: 12),
                            AutofillGroup(
                              child: Container(
                                padding: EdgeInsets.fromLTRB(22, CoachLayout.isPhone(context) ? 20 : 26, 22, 22),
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
                                    Center(child: FairylandLogo(height: CoachLayout.isPhone(context) ? 56 : 72)),
                                    const SizedBox(height: 8),
                                    const Text(
                                      'Student Registration',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 22, color: AppColors.ink),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Create your student account with name, mobile number, and password.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(color: AppColors.ink.withValues(alpha: 0.78), fontSize: 15, height: 1.4),
                                    ),
                                    const SizedBox(height: 18),
                                    AppTextField(
                                      label: 'Name',
                                      controller: name,
                                      textInputAction: TextInputAction.next,
                                      prefixIconData: Icons.person_outline_rounded,
                                      autofillHints: const [AutofillHints.name],
                                      fillColor: AppColors.fieldFill,
                                      isRequired: true,
                                    ),
                                    const AppFormFieldGap(height: 14),
                                    AppTextField(
                                      label: 'Mobile Number',
                                      controller: mobile,
                                      keyboardType: TextInputType.phone,
                                      textInputAction: TextInputAction.next,
                                      prefixIconData: Icons.phone_android_outlined,
                                      autofillHints: const [AutofillHints.telephoneNumber],
                                      fillColor: AppColors.fieldFill,
                                      isRequired: true,
                                    ),
                                    const AppFormFieldGap(height: 14),
                                    AppTextField(
                                      label: 'Password',
                                      controller: password,
                                      obscureText: true,
                                      textInputAction: TextInputAction.done,
                                      onSubmitted: busy ? null : (_) => submit(),
                                      prefixIconData: Icons.lock_outline_rounded,
                                      autofillHints: const [AutofillHints.newPassword],
                                      fillColor: AppColors.fieldFill,
                                      isRequired: true,
                                    ),
                                    if (inlineError != null) ...[
                                      const SizedBox(height: 8),
                                      Text(
                                        inlineError!,
                                        style: TextStyle(color: Theme.of(context).colorScheme.error, fontWeight: FontWeight.w600),
                                      ),
                                    ],
                                    const SizedBox(height: 16),
                                    FilledButton(
                                      onPressed: busy ? null : submit,
                                      child: busy
                                          ? const SizedBox(
                                              height: 22,
                                              width: 22,
                                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                            )
                                          : const Text('Register'),
                                    ),
                                    const SizedBox(height: 8),
                                    TextButton(
                                      onPressed: busy ? null : () => context.go('/login'),
                                      child: const Text('Already registered? Student login'),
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
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

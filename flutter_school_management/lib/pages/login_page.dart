import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../login_form_sync.dart';
import '../portal.dart';
import '../session.dart';
import '../theme/app_theme.dart';
import '../theme/coach_layout.dart';
import '../widgets/app_text_field.dart';
import '../widgets/fairyland_logo.dart';
import '../widgets/portal_scaffold.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key, required this.portal});

  /// [AppPortal.school] or [AppPortal.coaching]
  final String portal;

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final email = TextEditingController();
  final password = TextEditingController();
  final newPassword = TextEditingController();
  final confirmPassword = TextEditingController();
  late String _portal;
  bool busy = false;
  bool resetting = false;
  String? inlineError;

  static const _coachingAppUrl = 'http://localhost:7360/login';

  @override
  void initState() {
    super.initState();
    _portal = widget.portal;
  }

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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
    );
  }

  void _showError(String text) {
    setState(() => inlineError = text);
    _message(text);
  }

  bool get _signInEnabledOnThisApp => !resetting && _portal == AppPortal.school;

  Future<void> submit() async {
    if (busy || !_signInEnabledOnThisApp) return;
    await dismissLoginKeyboard();
    final mail = readLoginField(email, 'Email').trim();
    final pass = readLoginField(password, 'Password');
    if (mail.isEmpty || !mail.contains('@')) {
      _showError('Enter a valid email address');
      return;
    }
    if (pass.isEmpty) {
      _showError('Enter your password');
      return;
    }
    setState(() {
      busy = true;
      inlineError = null;
    });
    try {
      await ref.read(apiProvider).login(mail, pass);
      if (!mounted) return;
      final session = ref.read(sessionProvider);
      if (!AppPortal.accountFitsPortal(_portal, session.role, session.studentType)) {
        await ref.read(apiProvider).logout();
        setState(() => _portal = AppPortal.coaching);
        _showError('This account is for online coaching. Open $_coachingAppUrl');
        return;
      }
      await ref.read(sessionProvider).setActivePortal(_portal);
      if (!mounted) return;
      context.go(signedInHomePath(session.role, session.studentType, _portal));
    } catch (error) {
      _showError(errorText(error));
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
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          Positioned.fill(child: _LoginBackdrop(school: _portal == AppPortal.school)),
          SafeArea(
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
                        _portal == AppPortal.school ? 'Fairyland · School portal' : 'Fairyland · Coaching portal',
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
                                  Text(
                                    resetting
                                        ? 'Enter the account email and a new password.'
                                        : _portal == AppPortal.school
                                            ? 'School ERP — classes, attendance, fees, and campus operations.'
                                            : 'Online coaching — live classes, LMS, batches, tests, and courses.',
                                    style: TextStyle(color: AppColors.ink.withValues(alpha: 0.78), fontSize: 15, height: 1.4),
                                  ),
                                  const SizedBox(height: 22),
                                  if (!resetting) ...[
                                    SegmentedButton<String>(
                                      segments: const [
                                        ButtonSegment(
                                          value: AppPortal.school,
                                          label: Text('School'),
                                          icon: Icon(Icons.school_outlined, size: 18),
                                        ),
                                        ButtonSegment(
                                          value: AppPortal.coaching,
                                          label: Text('Coaching'),
                                          icon: Icon(Icons.cast_for_education_outlined, size: 18),
                                        ),
                                      ],
                                      selected: {_portal},
                                      onSelectionChanged: busy
                                          ? null
                                          : (s) => setState(() {
                                                _portal = s.first;
                                                inlineError = null;
                                              }),
                                    ),
                                    const SizedBox(height: 18),
                                  ],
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
                                  if (!resetting && _portal == AppPortal.coaching) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      'Coaching sign-in: open $_coachingAppUrl (same email & password).',
                                      style: TextStyle(
                                        color: Theme.of(context).colorScheme.error,
                                        fontWeight: FontWeight.w600,
                                        height: 1.35,
                                      ),
                                    ),
                                  ],
                                  if (inlineError != null) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      inlineError!,
                                      style: TextStyle(color: Theme.of(context).colorScheme.error, fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  FilledButton(
                                    onPressed: busy || (!_signInEnabledOnThisApp && !resetting)
                                        ? null
                                        : () {
                                            if (resetting) {
                                              reset();
                                            } else {
                                              submit();
                                            }
                                          },
                                    child: busy
                                        ? const SizedBox(
                                            height: 22,
                                            width: 22,
                                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                          )
                                        : Text(resetting ? 'Save new password' : 'Sign in'),
                                  ),
                                  if (!resetting) ...[
                                    const SizedBox(height: 12),
                                    Text(
                                      'Demo: demo.teacher1@fairyland.local or admin@fairyland.local — password Admin@12345',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(color: AppColors.ink.withValues(alpha: 0.65), fontSize: 12, height: 1.35),
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  TextButton(
                                    onPressed: busy ? null : () => setState(() => _portal = AppPortal.school),
                                    child: const Text('School sign-in (this app)'),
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
    );
  }
}

class _LoginBackdrop extends StatelessWidget {
  const _LoginBackdrop({this.school = false});

  final bool school;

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

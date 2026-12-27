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
import '../widgets/coaching_app_header.dart';
import '../widgets/fairyland_logo.dart';
import '../widgets/portal_scaffold.dart';

class StudentLoginPage extends ConsumerStatefulWidget {
  const StudentLoginPage({super.key});

  @override
  ConsumerState<StudentLoginPage> createState() => _StudentLoginPageState();
}

class _StudentLoginPageState extends ConsumerState<StudentLoginPage> {
  final mobile = TextEditingController();
  final password = TextEditingController();
  final server = TextEditingController();
  bool busy = false;
  String? inlineError;

  @override
  void initState() {
    super.initState();
    server.text = ref.read(sessionProvider).apiBase;
  }

  @override
  void dispose() {
    mobile.dispose();
    password.dispose();
    server.dispose();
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
    final phone = readLoginField(mobile, 'Mobile Number').trim();
    final pass = readLoginField(password, 'Password');
    if (!_validMobile(phone)) {
      _showError('Enter a valid 10-digit mobile number');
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
      final apiBase = readLoginField(server, 'Server address').trim();
      if (apiBase.isNotEmpty) {
        await ref.read(sessionProvider).setApiBase(apiBase);
      }
      await ref.read(apiProvider).loginStudent(phone, pass);
      if (!mounted) return;
      final session = ref.read(sessionProvider);
      if (!AppPortal.accountFitsPortal(AppPortal.coaching, session.role, session.studentType) ||
          session.role != 'STUDENT') {
        await ref.read(apiProvider).logout();
        _showError('This login is for students. Admin and Teacher accounts use staff login.');
        return;
      }
      await ref.read(sessionProvider).setActivePortal(AppPortal.coaching);
      if (!mounted) return;
      final next = GoRouterState.of(context).uri.queryParameters['next'];
      if (next != null &&
          next.startsWith('/') &&
          !next.startsWith('/login') &&
          !next.startsWith('/register') &&
          !next.startsWith('/staff') &&
          !next.startsWith('/splash')) {
        context.go(next);
        return;
      }
      context.go(signedInHomePath(session.role, session.studentType, AppPortal.coaching));
    } catch (error) {
      _showError(errorText(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final compact = !CoachLayout.pinSidebar(context);
    final registered = GoRouterState.of(context).uri.queryParameters['registered'] == '1';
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
                const Positioned.fill(child: _StudentAuthBackdrop()),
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
                              'Fairyland · Student login',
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
                                      'Student Login',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 22, color: AppColors.ink),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Sign in with your registered mobile number and password.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(color: AppColors.ink.withValues(alpha: 0.78), fontSize: 15, height: 1.4),
                                    ),
                                    if (registered) ...[
                                      const SizedBox(height: 12),
                                      Text(
                                        'Account created. Sign in to open your student home.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700),
                                      ),
                                    ],
                                    const SizedBox(height: 18),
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
                                      textInputAction: TextInputAction.next,
                                      prefixIconData: Icons.lock_outline_rounded,
                                      autofillHints: const [AutofillHints.password],
                                      fillColor: AppColors.fieldFill,
                                      isRequired: true,
                                    ),
                                    const AppFormFieldGap(height: 14),
                                    AppTextField(
                                      label: 'Server address',
                                      controller: server,
                                      keyboardType: TextInputType.url,
                                      textInputAction: TextInputAction.done,
                                      onSubmitted: busy ? null : (_) => submit(),
                                      prefixIconData: Icons.dns_outlined,
                                      helperText: 'Use http://10.10.21.228:9080 when the API is on the Windows PC',
                                      fillColor: AppColors.fieldFill,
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
                                          : const Text('Sign in'),
                                    ),
                                    const SizedBox(height: 8),
                                    TextButton(
                                      onPressed: busy ? null : () => context.go('/register'),
                                      child: const Text('New student? Register here'),
                                    ),
                                    TextButton(
                                      onPressed: busy ? null : () => context.go('/staff/login'),
                                      child: const Text('Admin or Teacher login'),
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

class _StudentAuthBackdrop extends StatelessWidget {
  const _StudentAuthBackdrop();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF083E33), AppColors.primary, Color(0xFFE7F3EE), AppColors.scaffold],
          stops: [0, 0.28, 0.68, 1],
        ),
      ),
    );
  }
}

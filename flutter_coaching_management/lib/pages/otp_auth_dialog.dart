import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart';
import '../theme/app_theme.dart';
import '../widgets/app_text_field.dart';
import '../widgets/fairyland_logo.dart';

enum OtpAuthPurpose { login, resetPassword }

Future<bool> showOtpLoginPopup(BuildContext context) async {
  return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const OtpAuthDialog(purpose: OtpAuthPurpose.login),
      ) ??
      false;
}

Future<bool> showForgotPasswordPopup(BuildContext context) async {
  return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const OtpAuthDialog(purpose: OtpAuthPurpose.resetPassword),
      ) ??
      false;
}

class OtpAuthDialog extends ConsumerStatefulWidget {
  const OtpAuthDialog({super.key, required this.purpose});

  final OtpAuthPurpose purpose;

  @override
  ConsumerState<OtpAuthDialog> createState() => _OtpAuthDialogState();
}

class _OtpAuthDialogState extends ConsumerState<OtpAuthDialog> {
  final identifier = TextEditingController();
  final newPassword = TextEditingController();
  final confirmPassword = TextEditingController();
  final otpControllers = List.generate(6, (_) => TextEditingController());
  final otpFocus = List.generate(6, (_) => FocusNode());
  String channel = 'PHONE';
  bool otpSent = false;
  bool otpVerified = false;
  bool busy = false;
  String? error;
  String? destination;
  String? localOtp;
  bool delivered = false;
  int resendLeft = 0;
  Timer? resendTimer;

  bool get reset => widget.purpose == OtpAuthPurpose.resetPassword;

  @override
  void dispose() {
    resendTimer?.cancel();
    identifier.dispose();
    newPassword.dispose();
    confirmPassword.dispose();
    for (final controller in otpControllers) {
      controller.dispose();
    }
    for (final node in otpFocus) {
      node.dispose();
    }
    super.dispose();
  }

  String get otpCode => otpControllers.map((c) => c.text).join();

  void _startResendTimer(int seconds) {
    resendTimer?.cancel();
    setState(() => resendLeft = seconds);
    resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (resendLeft <= 1) {
        timer.cancel();
        setState(() => resendLeft = 0);
      } else {
        setState(() => resendLeft -= 1);
      }
    });
  }

  bool _validIdentifier() {
    final value = identifier.text.trim();
    if (value.isEmpty) return false;
    if (value.contains('@')) return value.contains('.');
    final digits = value.replaceAll(RegExp(r'\D'), '');
    return digits.length >= 10 || value.length >= 3;
  }

  String get _resendLabel {
    if (resendLeft <= 0) return 'Resend OTP';
    final minutes = (resendLeft ~/ 60).toString().padLeft(2, '0');
    final seconds = (resendLeft % 60).toString().padLeft(2, '0');
    return 'Resend OTP ($minutes:$seconds)';
  }

  Future<void> sendOtp() async {
    if (busy) return;
    if (!_validIdentifier()) {
      setState(() => error = 'Enter the registered username, phone number, or email ID');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await ref.read(apiProvider).sendLoginOtp(identifier.text.trim(), channel: channel);
      if (!mounted) return;
      for (final controller in otpControllers) {
        controller.clear();
      }
      setState(() {
        otpSent = true;
        destination = result['destination']?.toString();
        delivered = result['delivered'] == true;
        localOtp = result['devOtp']?.toString();
      });
      _startResendTimer((result['resendAfterSeconds'] as num?)?.toInt() ?? 60);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) otpFocus.first.requestFocus();
      });
    } catch (err) {
      if (mounted) setState(() => error = errorText(err));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> verifyOtp() async {
    if (busy) return;
    if (otpCode.length != 6) {
      setState(() => error = 'Enter the 6-digit OTP');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (reset) {
        await ref.read(apiProvider).checkLoginOtp(identifier.text.trim(), otpCode, channel: channel);
        if (!mounted) return;
        setState(() => otpVerified = true);
      } else {
        await ref.read(apiProvider).verifyLoginOtp(identifier.text.trim(), otpCode, channel: channel);
        if (!mounted) return;
        Navigator.of(context).pop(true);
      }
    } catch (err) {
      if (mounted) setState(() => error = errorText(err));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> savePassword() async {
    if (busy) return;
    if (newPassword.text.length < 8) {
      setState(() => error = 'Use a password of at least 8 characters');
      return;
    }
    if (newPassword.text != confirmPassword.text) {
      setState(() => error = 'New password and confirmation do not match');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ref.read(apiProvider).resetPasswordWithOtp(
            identifier: identifier.text.trim(),
            otp: otpCode,
            newPassword: newPassword.text,
            channel: channel,
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (err) {
      if (mounted) setState(() => error = errorText(err));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _onOtpChanged(int index, String value) {
    if (value.length > 1) {
      final digits = value.replaceAll(RegExp(r'\D'), '');
      for (var i = 0; i < 6; i++) {
        otpControllers[i].text = i < digits.length ? digits[i] : '';
      }
      final next = digits.length.clamp(0, 5);
      otpFocus[next].requestFocus();
      setState(() {});
      return;
    }
    if (value.isNotEmpty && index < 5) {
      otpFocus[index + 1].requestFocus();
    }
    if (value.isEmpty && index > 0) {
      otpFocus[index - 1].requestFocus();
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final phone = channel == 'PHONE';
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      onPressed: busy ? null : () => Navigator.of(context).pop(false),
                      icon: const Icon(Icons.arrow_back_rounded, color: AppColors.ink),
                    ),
                  ),
                  const Center(child: FairylandLogo(height: 64)),
                  const SizedBox(height: 12),
                  Text(
                    otpVerified
                        ? 'Set new password'
                        : otpSent
                            ? 'OTP Verification'
                            : reset
                                ? 'Forgot password'
                                : 'Welcome Back!',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 24, color: AppColors.ink),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    otpVerified
                        ? 'Enter a new password for this account.'
                        : otpSent
                            ? delivered
                                ? 'We have sent a 6-digit OTP to your ${destination ?? (phone ? 'mobile' : 'email')}'
                                : 'OTP is ready for ${destination ?? (phone ? 'mobile' : 'email')}. Email and SMS are not configured on this computer.'
                            : reset
                                ? 'Choose phone or email, then we will send an OTP to the registered account.'
                                : 'Login to continue your learning journey',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.ink.withValues(alpha: 0.72), fontSize: 14, height: 1.4),
                  ),
                  const SizedBox(height: 20),
                  if (!otpSent) ...[
                    Text(
                      reset ? 'Select reset type' : 'Select Login Type',
                      style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(child: _TypeCard(
                          selected: phone,
                          icon: Icons.phone_outlined,
                          title: 'Phone Number',
                          subtitle: 'Get OTP on your mobile',
                          onTap: busy ? null : () => setState(() { channel = 'PHONE'; error = null; }),
                        )),
                        const SizedBox(width: 10),
                        Expanded(child: _TypeCard(
                          selected: !phone,
                          icon: Icons.mail_outline_rounded,
                          title: 'Email ID',
                          subtitle: 'Get OTP on your email',
                          onTap: busy ? null : () => setState(() { channel = 'EMAIL'; error = null; }),
                        )),
                      ],
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      label: 'Username, phone, or email',
                      hintText: phone
                          ? 'We will look up the account and send OTP to the registered mobile'
                          : 'We will look up the account and send OTP to the registered email',
                      controller: identifier,
                      keyboardType: TextInputType.emailAddress,
                      prefixIconData: Icons.person_outline_rounded,
                      fillColor: AppColors.fieldFill,
                      isRequired: true,
                    ),
                  ] else if (!otpVerified) ...[
                    if (localOtp != null && localOtp!.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          children: [
                            Text(
                              delivered ? 'Local OTP' : 'Use this OTP',
                              style: TextStyle(color: AppColors.ink.withValues(alpha: 0.7), fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              localOtp!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: 6, color: AppColors.primary),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    Row(
                      children: [
                        for (var i = 0; i < 6; i++) ...[
                          if (i > 0) const SizedBox(width: 6),
                          Expanded(
                            child: TextField(
                              controller: otpControllers[i],
                              focusNode: otpFocus[i],
                              textAlign: TextAlign.center,
                              keyboardType: TextInputType.number,
                              maxLength: 6,
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.ink),
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              decoration: InputDecoration(
                                counterText: '',
                                filled: true,
                                fillColor: Colors.white,
                                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: otpControllers[i].text.isEmpty ? AppColors.border : AppColors.primary, width: 1.4),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: AppColors.primary, width: 1.8),
                                ),
                              ),
                              onChanged: (value) => _onOtpChanged(i, value),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ] else ...[
                    AppTextField(
                      label: 'New password',
                      controller: newPassword,
                      obscureText: true,
                      prefixIconData: Icons.lock_outline_rounded,
                      fillColor: AppColors.fieldFill,
                      isRequired: true,
                    ),
                    const AppFormFieldGap(height: 12),
                    AppTextField(
                      label: 'Confirm new password',
                      controller: confirmPassword,
                      obscureText: true,
                      prefixIconData: Icons.lock_reset_rounded,
                      fillColor: AppColors.fieldFill,
                      isRequired: true,
                    ),
                  ],
                  if (error != null) ...[
                    const SizedBox(height: 12),
                    Text(error!, style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.w600)),
                  ],
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 50,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: busy
                          ? null
                          : () {
                              if (otpVerified) {
                                savePassword();
                              } else if (otpSent) {
                                verifyOtp();
                              } else {
                                sendOtp();
                              }
                            },
                      icon: busy
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Icon(otpSent ? Icons.verified_outlined : Icons.send_rounded, size: 18),
                      label: Text(otpVerified ? 'Save new password' : otpSent ? 'Verify OTP' : 'Send OTP'),
                    ),
                  ),
                  if (otpSent && !otpVerified) ...[
                    const SizedBox(height: 12),
                    TextButton.icon(
                      onPressed: busy || resendLeft > 0 ? null : sendOtp,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: Text(_resendLabel),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Icon(phone ? Icons.sms_outlined : Icons.mail_outline_rounded, color: AppColors.primary),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              delivered
                                  ? (phone
                                      ? "Didn't receive the OTP?\nCheck the SMS inbox and request a new OTP after the timer."
                                      : "Didn't receive the OTP?\nCheck your email inbox and spam folder.")
                                  : "Email and SMS are not configured here, so the OTP is shown above. Enter that code to continue.",
                              style: const TextStyle(color: AppColors.ink, fontSize: 12, height: 1.35),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (!otpSent) ...[
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.lock_outline, size: 16, color: AppColors.ink.withValues(alpha: 0.55)),
                        const SizedBox(width: 6),
                        Text('Your information is safe and secure', style: TextStyle(color: AppColors.ink.withValues(alpha: 0.55), fontSize: 12)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TypeCard extends StatelessWidget {
  const _TypeCard({
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary.withValues(alpha: 0.08) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? AppColors.primary : AppColors.border, width: selected ? 1.6 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: AppColors.primary),
                const Spacer(),
                if (selected) const Icon(Icons.check_circle, color: AppColors.primary, size: 18),
              ],
            ),
            const SizedBox(height: 8),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
            const SizedBox(height: 2),
            Text(subtitle, style: TextStyle(color: AppColors.ink.withValues(alpha: 0.62), fontSize: 11, height: 1.3)),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../theme/app_theme.dart';

/// Avatar that opens Setting, My app setting, and Log out — does not navigate on tap.
class ProfileMenuButton extends ConsumerWidget {
  const ProfileMenuButton({super.key, this.light = false, this.radius = 16});

  final bool light;
  final double radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final source = session.fullName?.trim().isNotEmpty == true ? session.fullName! : (session.email ?? 'A');
    final initial = source.substring(0, 1).toUpperCase();

    return PopupMenuButton<String>(
      tooltip: 'Account',
      offset: const Offset(0, 8),
      position: PopupMenuPosition.under,
      onSelected: (value) {
        switch (value) {
          case 'setting':
            context.push(isSchoolStudent(session.role, session.studentType) ? '/school/student/profile' : '/profile');
          case 'app':
            context.push('/menu/settings');
          case 'logout':
            ref.read(apiProvider).logout();
        }
      },
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: 'setting',
          child: _MenuRow(icon: Icons.settings_outlined, label: 'Setting'),
        ),
        PopupMenuItem(
          value: 'app',
          child: _MenuRow(icon: Icons.tune_outlined, label: 'My app setting'),
        ),
        PopupMenuDivider(),
        PopupMenuItem(
          value: 'logout',
          child: _MenuRow(icon: Icons.logout, label: 'Log out', color: AppColors.error),
        ),
      ],
      child: CircleAvatar(
        radius: radius,
        backgroundColor: light ? const Color(0xFF5EEAD4) : AppColors.primary.withValues(alpha: 0.12),
        child: Text(
          initial,
          style: TextStyle(
            color: light ? const Color(0xFF0F3D4C) : AppColors.primary,
            fontWeight: FontWeight.bold,
            fontSize: radius > 14 ? 13 : 12,
          ),
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.label, this.color});

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final fg = color ?? AppColors.ink;
    return Row(
      children: [
        Icon(icon, size: 20, color: fg),
        const SizedBox(width: 12),
        Text(label, style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../widgets.dart';
import 'student_home_dashboard.dart';

String profileInitial(Session session) {
  final source = session.fullName?.trim().isNotEmpty == true ? session.fullName! : (session.email ?? '?');
  return source.substring(0, 1).toUpperCase();
}

class UserProfilePage extends ConsumerWidget {
  const UserProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final isStudent = session.role == 'STUDENT';

    return Scaffold(
      backgroundColor: isStudent ? StudentCoachColors.pageBg : AppColors.scaffold,
      appBar: fairylandAppBar(context, title: 'My profile'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
        children: [
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 44,
                    backgroundColor: StudentCoachColors.header.withValues(alpha: 0.12),
                    foregroundColor: StudentCoachColors.header,
                    child: Text(
                      profileInitial(session),
                      style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    session.fullName ?? 'User',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  if (session.publicId != null && session.publicId!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text('ID ${session.publicId}', style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF0E6B56))),
                  ],
                  if (session.email != null) ...[
                    const SizedBox(height: 6),
                    Text(session.email!, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: const Color(0xFF64748B))),
                  ],
                  const SizedBox(height: 12),
                  Chip(
                    label: Text(roleLabel(session.role)),
                    backgroundColor: StudentCoachColors.header.withValues(alpha: 0.1),
                    labelStyle: const TextStyle(color: StudentCoachColors.header, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          _ProfileTile(
            icon: Icons.settings_outlined,
            title: 'Settings',
            subtitle: 'Server address and app preferences',
            onTap: () => context.push('/menu/settings'),
          ),
          _ProfileTile(
            icon: Icons.support_agent_outlined,
            title: 'Helpdesk',
            subtitle: 'Get help from support',
            onTap: () => context.push('/menu/helpdesk'),
          ),
          const SizedBox(height: 24),
          OutlinedButton(
            onPressed: () => ref.read(apiProvider).logout(),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              foregroundColor: AppColors.error,
              side: const BorderSide(color: AppColors.error),
            ),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  const _ProfileTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: StudentCoachColors.header.withValues(alpha: 0.1),
            child: Icon(icon, color: StudentCoachColors.header),
          ),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      ),
    );
  }
}

/// Top-right avatar for app bars; opens [UserProfilePage].
class UserProfileAvatarButton extends ConsumerWidget {
  const UserProfileAvatarButton({super.key, this.lightOnDarkHeader = false});

  final bool lightOnDarkHeader;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final initial = profileInitial(session);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => context.push('/profile'),
          customBorder: const CircleBorder(),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: lightOnDarkHeader ? Colors.white : StudentCoachColors.header, width: 2),
            ),
            child: CircleAvatar(
              radius: 17,
              backgroundColor: lightOnDarkHeader ? Colors.white : StudentCoachColors.header,
              child: Text(
                initial,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  color: lightOnDarkHeader ? StudentCoachColors.header : Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

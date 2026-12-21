import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../portal.dart';
import '../theme/app_theme.dart';
import '../theme/coach_layout.dart';
import '../widgets/fairyland_logo.dart';
import '../widgets/portal_scaffold.dart';

class PortalLandingPage extends StatelessWidget {
  const PortalLandingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0F172A), Color(0xFF1E3A5F), Color(0xFF312E81)],
              ),
            ),
          ),
          SafeArea(
            child: PortalScrollBody(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 920),
                child: Padding(
                  padding: CoachLayout.portalScreenPadding(context),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FairylandLogo(height: CoachLayout.portalLogoHeight(context)),
                      const SizedBox(height: 12),
                      Text(
                        'Fairyland Group Of Education',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: CoachLayout.isPhone(context) ? 22 : 26,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Choose your portal — school campus and online coaching use separate sign-in.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 15, height: 1.45),
                      ),
                      SizedBox(height: CoachLayout.isPhone(context) ? 24 : 36),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final stacked = CoachLayout.isPhone(context) || constraints.maxWidth < 640;
                          final cards = [
                            _PortalCard(
                              title: 'School management',
                              subtitle: 'Attendance, classes, fees, admissions, campus HRM, and school student app.',
                              icon: Icons.school_outlined,
                              accent: const Color(0xFF059669),
                              onTap: () => context.go(AppPortal.loginPath(AppPortal.school)),
                            ),
                            _PortalCard(
                              title: 'Online coaching',
                              subtitle: 'Live classes, course catalog, LMS library, batches, tests, and coaching students.',
                              icon: Icons.cast_for_education_outlined,
                              accent: AppColors.primary,
                              onTap: () => context.go(AppPortal.loginPath(AppPortal.coaching)),
                            ),
                          ];
                          if (stacked) {
                            return Column(children: [cards[0], const SizedBox(height: 16), cards[1]]);
                          }
                          return Row(
                            children: [
                              Expanded(child: cards[0]),
                              const SizedBox(width: 20),
                              Expanded(child: cards[1]),
                            ],
                          );
                        },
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

class _PortalCard extends StatelessWidget {
  const _PortalCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: EdgeInsets.all(CoachLayout.isPhone(context) ? 18 : 24),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: accent.withValues(alpha: 0.2),
                child: Icon(icon, color: Colors.white, size: 30),
              ),
              const SizedBox(height: 16),
              Text(title, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(subtitle, style: TextStyle(color: Colors.white.withValues(alpha: 0.82), height: 1.45)),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: accent),
                  onPressed: onTap,
                  child: const Text('Sign in'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
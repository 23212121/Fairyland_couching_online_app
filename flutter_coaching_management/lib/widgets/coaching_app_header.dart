import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../route_history.dart';
import '../session.dart';
import '../theme/coach_layout.dart';
import 'fairyland_app_bar.dart';
import 'fairyland_logo.dart';
import 'notification_center.dart';
import 'profile_menu_button.dart';

/// Fixed top bar used on coaching pages: brand, login, and the mobile menu.
class CoachingAppHeader extends ConsumerWidget {
  const CoachingAppHeader({
    super.key,
    this.title,
    this.onOpenMenu,
    this.onViewNotifications,
    this.trailing,
    this.light = false,
  });

  final String? title;
  final VoidCallback? onOpenMenu;
  final VoidCallback? onViewNotifications;
  final Widget? trailing;
  final bool light;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final compact = !CoachLayout.pinSidebar(context);
    final fg = light ? Colors.white : const Color(0xFF0F172A);
    final bg = light ? const Color(0xFF0F3D4C) : Colors.white;
    final uri = GoRouterState.of(context).uri;
    final path = uri.toString();
    final loginPath = path.startsWith('/login')
        ? '/login'
        : '/login?next=${Uri.encodeComponent(path)}';
    final showBack = CoachingHeaderScope.maybeOf(context)?.showBack ?? coachingShowsBack(uri.path);

    return Material(
      color: bg,
      elevation: 1,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: CoachLayout.toolbarHeight(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: [
                if (showBack)
                  IconButton(
                    icon: Icon(Icons.arrow_back, color: fg),
                    tooltip: 'Back',
                    onPressed: () => fairylandBack(context),
                  ),
                if (compact && onOpenMenu != null)
                  IconButton(
                    icon: Icon(Icons.more_vert, color: fg),
                    tooltip: 'Menu',
                    onPressed: onOpenMenu,
                  )
                else if (!showBack)
                  const SizedBox(width: 12),
                FairylandLogo(height: 28, onDark: light),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title ?? 'Fairyland Coaching',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fg,
                      fontWeight: FontWeight.w800,
                      fontSize: CoachLayout.isPhone(context) ? 16 : 18,
                    ),
                  ),
                ),
                if (trailing != null) trailing!,
                ListenableBuilder(
                  listenable: coachingHeaderActions,
                  builder: (context, _) {
                    if (coachingHeaderActions.actions.isEmpty) return const SizedBox.shrink();
                    return IconTheme(
                      data: IconThemeData(color: fg),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: coachingHeaderActions.actions,
                      ),
                    );
                  },
                ),
                if (session.signedIn) ...[
                  NotificationBellButton(
                    light: light,
                    onViewAll: onViewNotifications ?? () => context.go('/home?tab=inbox'),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ProfileMenuButton(light: light),
                  ),
                ] else
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilledButton(
                      onPressed: () => context.go(loginPath),
                      child: const Text('Login'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Guest drawer shown on the login page when the side menu is hidden.
class CoachingGuestMenu extends StatelessWidget {
  const CoachingGuestMenu({super.key});

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 12),
          children: [
            const ListTile(
              leading: FairylandLogo(height: 32),
              title: Text('Fairyland Coaching', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.login),
              title: const Text('Student login'),
              onTap: () {
                Navigator.of(context).maybePop();
                context.go('/login');
              },
            ),
            ListTile(
              leading: const Icon(Icons.person_add_alt_1_outlined),
              title: const Text('Student registration'),
              onTap: () {
                Navigator.of(context).maybePop();
                context.go('/register');
              },
            ),
            ListTile(
              leading: const Icon(Icons.badge_outlined),
              title: const Text('Admin or Teacher login'),
              onTap: () {
                Navigator.of(context).maybePop();
                context.go('/staff/login');
              },
            ),
          ],
        ),
      ),
    );
  }
}

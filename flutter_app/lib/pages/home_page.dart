import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import 'classes_page.dart';
import 'downloads_page.dart';
import 'inbox_page.dart';
import 'payments_page.dart';
import 'people_page.dart';
import 'course_pages.dart';
import 'side_menu.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int index = 0;

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final role = session.role;
    final tabs = <_Tab>[
      _Tab('Courses', Icons.menu_book_outlined, const CoursesPage()),
      _Tab('Classes', Icons.video_camera_front_outlined, const ClassesPage()),
      if (role == 'STUDENT') _Tab('Downloads', Icons.download_outlined, const DownloadsPage()),
      if (isAdmin(role)) _Tab('People', Icons.people_outline, const PeoplePage()),
      if (isAdmin(role)) _Tab('Payments', Icons.payments_outlined, const PaymentsPage()),
      _Tab('Inbox', Icons.campaign_outlined, const InboxPage()),
    ];
    if (index >= tabs.length) index = 0;
    return Scaffold(
      drawer: const SideMenu(),
      appBar: AppBar(
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu),
            tooltip: 'Menu',
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        title: const Text('Fairyland'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'logout') await ref.read(apiProvider).logout();
            },
            itemBuilder: (context) => [
              PopupMenuItem(enabled: false, child: Text('${session.fullName ?? ''}\n${roleLabel(role)}')),
              const PopupMenuItem(value: 'logout', child: Text('Sign out')),
            ],
          ),
        ],
      ),
      body: tabs[index].page,
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (value) => setState(() => index = value),
        destinations: [for (final tab in tabs) NavigationDestination(icon: Icon(tab.icon), label: tab.label)],
      ),
    );
  }
}

class _Tab {
  const _Tab(this.label, this.icon, this.page);
  final String label;
  final IconData icon;
  final Widget page;
}

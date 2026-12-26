import 'package:flutter/material.dart';

import 'coaching_admin_menu.dart';

/// Central admin navigation — batch-first coaching workflow.
class CoachingManageHubPage extends StatelessWidget {
  const CoachingManageHubPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Coaching management'),
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF0F172A),
      ),
      body: const CoachingAdminMenuList(),
    );
  }
}
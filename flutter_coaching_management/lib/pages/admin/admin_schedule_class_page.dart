import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../widgets.dart';
import '../live/live_class_schedule_form.dart';

/// Admin / teacher: schedule a live class (coaching dashboard quick action).
class AdminScheduleClassPage extends ConsumerWidget {
  const AdminScheduleClassPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: fairylandAppBar(context, title: 'Schedule class'),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE5E7EB)),
                boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 12, offset: Offset(0, 4))],
              ),
              padding: const EdgeInsets.all(20),
              child: LiveClassScheduleForm(
                embedded: true,
                onSaved: () {
                  showMessage(context, 'Live class scheduled');
                  context.pop();
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

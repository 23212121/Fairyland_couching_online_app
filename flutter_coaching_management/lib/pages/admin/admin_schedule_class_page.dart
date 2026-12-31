import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../format.dart';
import '../../session.dart';
import '../../theme/student_coach_theme.dart';
import '../../widgets.dart';
import '../live/live_class_schedule_form.dart';

/// Admin / teacher: schedule a live class (coaching dashboard quick action).
class AdminScheduleClassPage extends ConsumerWidget {
  const AdminScheduleClassPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(sessionProvider).role;
    if (!isAdmin(role) && !isTeacher(role)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go('/home');
      });
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final phone = CoachLayout.isPhone(context);
    return Scaffold(
      backgroundColor: StudentCoachColors.pageBg,
      appBar: fairylandAppBar(context, title: 'Schedule class'),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980),
          child: ListView(
            padding: CoachLayout.pagePadding(context),
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(phone ? 14 : 18),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: const [StudentCoachColors.cardShadow],
                ),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(phone ? 14 : 24, phone ? 16 : 22, phone ? 14 : 24, phone ? 16 : 22),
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
        ),
      ),
    );
  }
}

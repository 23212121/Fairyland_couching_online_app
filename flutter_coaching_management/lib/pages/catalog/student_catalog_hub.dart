import 'package:flutter/material.dart';

import '../../theme/student_coach_theme.dart';
import 'explore_courses_page.dart';
import 'my_learning_page.dart';

class StudentCatalogHub extends StatelessWidget {
  const StudentCatalogHub({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: ColoredBox(
        color: StudentCoachColors.pageBg,
        child: Column(
          children: [
            const Material(
              color: Colors.white,
              child: TabBar(
                labelColor: Color(0xFF1D4ED8),
                tabs: [
                  Tab(text: 'My Learning'),
                  Tab(text: 'Explore'),
                ],
              ),
            ),
            const Expanded(
              child: TabBarView(
                children: [
                  MyLearningPage(embedded: true),
                  ExploreCoursesPage(embedded: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

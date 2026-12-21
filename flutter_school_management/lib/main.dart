import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_web_plugins/flutter_web_plugins.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'format.dart';
import 'session.dart';
import 'widgets.dart';
import 'pages/login_page.dart';
import 'pages/inbox_page.dart';
import 'pages/menu_rights_page.dart';
import 'pages/school_admin_dashboard_page.dart';
import 'pages/school_manage_page.dart';
import 'pages/student_admission_page.dart';
import 'pages/student_board_page.dart';
import 'pages/teacher_onboard_page.dart';
import 'pages/school/school_management_shell.dart';
import 'pages/school/class_timetable_page.dart';
import 'pages/school/classes/classes_pages.dart';
import 'pages/school/classes/teacher_assignment_page.dart';
import 'pages/school/classes/available_classes_page.dart';
import 'pages/school/classes/class_performance_page.dart';
import 'pages/school/classes/classes_sections_page.dart';
import 'pages/school/classes/classes_students_page.dart';
import 'pages/school/classes/classes_subjects_page.dart';
import 'pages/school/school_navigation_menus_page.dart';
import 'pages/school/school_hrm_attendance_page.dart';
import 'pages/school/school_module_pages.dart';
import 'pages/school/teacher_attendance_clock_page.dart';
import 'pages/school/school_campus_location_page.dart';
import 'pages/school/student_management_page.dart';
import 'pages/school/student_profile_page.dart';
import 'pages/school/school_homework_page.dart';
import 'pages/school/school_events_page.dart';
import 'pages/school_student/school_student_shell.dart';
import 'pages/school_student/school_student_dashboard.dart';
import 'pages/school_student/school_student_pages.dart';

const _schoolPortal = 'school';

void main() {
  usePathUrlStrategy();
  WidgetsFlutterBinding.ensureInitialized();
  SemanticsBinding.instance.ensureSemantics();
  runApp(const ProviderScope(child: FairylandSchoolApp()));
}

String _schoolHome(String? role, String? studentType) =>
    signedInHomePath(role, studentType, _schoolPortal);

final routerProvider = Provider<GoRouter>((ref) {
  final session = ref.read(sessionProvider);
  return GoRouter(
    refreshListenable: session,
    initialLocation: '/splash',
    redirect: (context, state) {
      final location = state.matchedLocation;
      if (!session.ready) return location == '/splash' ? null : '/splash';
      if (!session.signedIn) {
        if (location == '/splash') return '/login';
        if (location == '/login') return null;
        return '/login';
      }
      ensureSchoolPortal(session);
      if (location == '/splash' || location == '/login') {
        return _schoolHome(session.role, session.studentType);
      }
      if (location == '/school/manage/batches') return '/school/manage/dashboard';
      if (location == '/school/admin' || location == '/school/admin/') {
        return '/school/manage/dashboard';
      }
      if (location.startsWith('/school/admin/')) {
        return location.replaceFirst('/school/admin', '/school/manage');
      }
      if (location == '/school/students') return '/school/manage/students';
      if (location == '/school/teachers') return '/school/manage/teachers';
      if (location == '/school/rights') return '/school/manage/rights';
      if (location == '/school/onboard') return '/school/manage/onboard';
      if (location == '/school/admission') return '/school/manage/admission';
      if (location == '/school/manage/classes' || location == '/school/manage/classes/') {
        return '/school/manage/classes/dashboard';
      }
      if (location == '/school' && canSchoolDashboard(session.role)) {
        final kind = state.uri.queryParameters['kind'] ?? 'student';
        final section = state.uri.queryParameters['section'] ?? '';
        var target = '/school/manage/records/$kind';
        if (section.isNotEmpty) target = '$target?section=$section';
        return target;
      }
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashPage()),
      GoRoute(path: '/login', builder: (_, __) => const LoginPage(portal: _schoolPortal)),
      ShellRoute(
        builder: (_, __, child) => SchoolStudentShell(child: child),
        routes: [
          GoRoute(path: '/school/student', builder: (_, __) => const SchoolStudentDashboard()),
          GoRoute(path: '/school/student/calendar', builder: (_, __) => const SchoolStudentCalendarPage()),
          GoRoute(path: '/school/student/timetable', builder: (_, __) => const SchoolStudentTimetablePage()),
          GoRoute(path: '/school/student/activities', builder: (_, __) => const SchoolStudentActivitiesPage()),
          GoRoute(path: '/school/student/notifications', builder: (_, __) => const SchoolStudentNotificationsPage()),
          GoRoute(path: '/school/student/attendance', builder: (_, __) => const SchoolStudentAttendancePage()),
          GoRoute(path: '/school/student/subjects', builder: (_, __) => const SchoolStudentSubjectsPage()),
          GoRoute(path: '/school/student/homework', builder: (_, __) => const SchoolStudentHomeworkPage()),
          GoRoute(path: '/school/student/exams', builder: (_, __) => const SchoolStudentExamsPage()),
          GoRoute(path: '/school/student/results', redirect: (_, __) => '/school/student/exams'),
          GoRoute(path: '/school/student/materials', redirect: (_, __) => '/school/student/subjects'),
          GoRoute(path: '/school/student/achievements', builder: (_, __) => const SchoolStudentAchievementsPage()),
          GoRoute(path: '/school/student/events', builder: (_, __) => const SchoolStudentEventsPage()),
          GoRoute(path: '/school/student/fees', builder: (_, __) => const SchoolStudentFeesPage()),
          GoRoute(path: '/school/student/messages', builder: (_, __) => const SchoolStudentMessagesPage()),
          GoRoute(path: '/school/student/profile', builder: (_, __) => const SchoolStudentProfilePage()),
        ],
      ),
      GoRoute(path: '/school/manage', redirect: (_, __) => '/school/manage/dashboard'),
      ShellRoute(
        builder: (_, __, child) => SchoolManagementShell(child: child),
        routes: [
          GoRoute(path: '/school/manage/dashboard', builder: (_, __) => const SchoolAdminDashboardPage()),
          GoRoute(path: '/school/manage/admissions', builder: (_, __) => const SchoolAdmissionsModulePage()),
          GoRoute(path: '/school/manage/attendance', builder: (_, __) => const SchoolHrmHubPage(key: ValueKey('hrm-attendance'), section: 'attendance')),
          GoRoute(path: '/school/manage/leave', builder: (_, __) => const SchoolHrmHubPage(key: ValueKey('hrm-leave'), section: 'leave')),
          GoRoute(path: '/school/manage/performance', builder: (_, __) => const SchoolHrmHubPage(key: ValueKey('hrm-performance'), section: 'performance')),
          GoRoute(path: '/school/manage/expenses', builder: (_, __) => const SchoolHrmHubPage(key: ValueKey('hrm-expenses'), section: 'expenses')),
          GoRoute(path: '/school/manage/apps', builder: (_, __) => const SchoolHrmHubPage(key: ValueKey('hrm-apps'), section: 'apps')),
          GoRoute(path: '/school/manage/clock-in', builder: (_, __) => const TeacherAttendanceClockPage()),
          GoRoute(path: '/school/manage/clock-location', builder: (_, __) => const SchoolCampusLocationPage()),
          GoRoute(path: '/school/manage/class-time', builder: (_, __) => const ClassTimetablePage()),
          GoRoute(path: '/school/manage/classes/dashboard', builder: (_, __) => const ClassesDashboardPage()),
          GoRoute(path: '/school/manage/classes/manage', builder: (_, __) => const ManageClassesPage()),
          GoRoute(path: '/school/manage/classes/sections', builder: (_, __) => const ClassesSectionsPage()),
          GoRoute(path: '/school/manage/navigation-menus', builder: (_, __) => const SchoolNavigationMenusPage()),
          GoRoute(path: '/school/manage/classes/subjects', builder: (_, __) => const ClassesSubjectsPage()),
          GoRoute(path: '/school/manage/classes/students', builder: (_, __) => const ClassesStudentsPage()),
          GoRoute(path: '/school/manage/classes/teachers', builder: (_, __) => const ClassesTeachersPage()),
          GoRoute(path: '/school/manage/classes/assignments', builder: (_, __) => const TeacherAssignmentPage()),
          GoRoute(path: '/school/manage/classes/available', builder: (_, __) => const AvailableClassesPage()),
          GoRoute(path: '/school/manage/classes/performance', builder: (_, __) => const ClassPerformancePage()),
          GoRoute(path: '/school/manage/classes/timetable', builder: (_, __) => const ClassesTimetablePage()),
          GoRoute(path: '/school/manage/classes/reports', builder: (_, __) => const ClassesReportsPage()),
          GoRoute(path: '/school/manage/exams', builder: (_, __) => const SchoolExamsModulePage()),
          GoRoute(path: '/school/manage/finance', builder: (_, __) => const SchoolFinanceModulePage()),
          GoRoute(path: '/school/manage/settings', builder: (_, __) => const SchoolSettingsModulePage()),
          GoRoute(path: '/school/manage/modules', builder: (_, __) => const SchoolModulesCatalogPage()),
          GoRoute(path: '/school/manage/students', builder: (_, __) => const StudentManagementPage(embeddedInSchoolManage: true)),
          GoRoute(
            path: '/school/manage/students/user/:userId',
            builder: (_, state) => StudentProfilePage(userId: state.pathParameters['userId']),
          ),
          GoRoute(
            path: '/school/manage/students/:id',
            builder: (_, state) => StudentProfilePage(studentId: state.pathParameters['id']),
          ),
          GoRoute(path: '/school/manage/homework', builder: (_, __) => const SchoolHomeworkPage()),
          GoRoute(path: '/school/manage/events', builder: (_, __) => const SchoolEventsPage()),
          GoRoute(path: '/school/manage/teachers', builder: (_, __) => const TeacherOnboardPage(embeddedInSchoolManage: true)),
          GoRoute(
            path: '/school/manage/records/:kind',
            builder: (_, state) {
              final kind = state.pathParameters['kind'] ?? 'student';
              final section = state.uri.queryParameters['section'] ?? '';
              return SchoolManagePage(
                key: ValueKey('$kind|$section'),
                kind: kind,
                initialSection: section.isEmpty ? null : section,
                embeddedInSchoolManage: true,
              );
            },
          ),
          GoRoute(path: '/school/manage/notifications', builder: (_, __) => const InboxPage(embeddedInSchoolShell: true)),
          GoRoute(path: '/school/manage/rights', builder: (_, __) => const MenuRightsPage()),
          GoRoute(path: '/school/manage/admission', builder: (_, __) => const StudentAdmissionPage()),
          GoRoute(path: '/school/manage/onboard', builder: (_, __) => const TeacherOnboardPage(embeddedInSchoolManage: true)),
        ],
      ),
      GoRoute(
        path: '/school',
        builder: (_, state) {
          final qp = state.uri.queryParameters;
          return SchoolManagePage(
            key: ValueKey('${qp['kind']}|${qp['section']}'),
            kind: qp['kind'] ?? 'student',
            initialSection: qp['section']?.isEmpty == true ? null : qp['section'],
          );
        },
      ),
      GoRoute(path: '/school/students', builder: (_, __) => const StudentBoardPage()),
    ],
  );
});

void ensureSchoolPortal(Session session) {
  if (session.activePortal != _schoolPortal) {
    Future.microtask(() => session.setActivePortal(_schoolPortal));
  }
}

class FairylandSchoolApp extends ConsumerWidget {
  const FairylandSchoolApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Fairyland School',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      scrollBehavior: const AppScrollBehavior(),
      routerConfig: ref.watch(routerProvider),
    );
  }
}

class SplashPage extends ConsumerStatefulWidget {
  const SplashPage({super.key});

  @override
  ConsumerState<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends ConsumerState<SplashPage> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(sessionProvider).markReady());
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
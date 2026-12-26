import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_web_plugins/flutter_web_plugins.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'pages/chat_page.dart';
import 'pages/course_pages.dart';
import 'pages/course_wizard_page.dart';
import 'pages/give_test_page.dart';
import 'pages/home_page.dart';
import 'pages/inbox_page.dart';
import 'pages/library_page.dart';
import 'pages/live_page.dart';
import 'pages/login_page.dart';
import 'pages/portal_landing_page.dart';
import 'portal.dart';
import 'pages/menu_pages.dart';
import 'pages/study_menus_page.dart';
import 'pages/syllabus_page.dart';
import 'pages/quiz_page.dart';
import 'pages/quizzes_hub_page.dart';
import 'pages/menu_rights_page.dart';
import 'pages/admin/admin_broadcast_page.dart';
import 'pages/admin/admin_schedule_class_page.dart';
import 'pages/school_admin_dashboard_page.dart';
import 'pages/school/school_management_shell.dart';
import 'pages/school/class_timetable_page.dart';
import 'pages/school/classes/classes_pages.dart';
import 'pages/school/classes/teacher_assignment_page.dart';
import 'pages/school/classes/available_classes_page.dart';
import 'pages/school/classes/class_performance_page.dart';
import 'pages/school/classes/coaching_batches_page.dart';
import 'pages/school/classes/classes_sections_page.dart';
import 'pages/school/classes/classes_students_page.dart';
import 'pages/school/classes/classes_subjects_page.dart';
import 'pages/school/school_navigation_menus_page.dart';
import 'pages/school/school_hrm_attendance_page.dart';
import 'pages/school/school_module_pages.dart';
import 'pages/school/teacher_attendance_clock_page.dart';
import 'pages/school/school_campus_location_page.dart';
import 'pages/school_manage_page.dart';
import 'pages/hrm_page.dart';
import 'pages/hrm_manage_page.dart';
import 'pages/student_admission_page.dart';
import 'pages/school/student_management_page.dart';
import 'pages/school/student_profile_page.dart';
import 'pages/school/school_homework_page.dart';
import 'pages/school/school_events_page.dart';
import 'pages/student_board_page.dart';
import 'pages/school_student/school_student_shell.dart';
import 'pages/school_student/school_student_dashboard.dart';
import 'pages/school_student/school_student_pages.dart';
import 'pages/teacher_onboard_page.dart';
import 'pages/support_chat_page.dart';
import 'pages/subject_page.dart';
import 'pages/take_test_page.dart';
import 'pages/test_form_page.dart';
import 'pages/assessment/create_question_answer_page.dart';
import 'pages/assessment/question_draft.dart';
import 'pages/test_results_page.dart';
import 'pages/tests_page.dart';
import 'pages/catalog/catalog_checkout_page.dart';
import 'pages/catalog/catalog_course_page.dart';
import 'pages/catalog/catalog_player_page.dart';
import 'pages/catalog/content_studio_page.dart';
import 'pages/catalog/explore_courses_page.dart';
import 'pages/catalog/my_learning_page.dart';
import 'pages/lms/content_library_page.dart';
import 'pages/lms/content_library_upload_page.dart';
import 'pages/lms/learning_assignments_page.dart';
import 'pages/lms/learning_plans_page.dart';
import 'pages/lms/lms_library_player_page.dart';
import 'pages/portal_videos_page.dart';
import 'pages/upload_page.dart';
import 'pages/upload_video_page.dart';
import 'pages/video_library/video_library_menus_page.dart';
import 'pages/usage_history_page.dart';
import 'pages/user_profile_page.dart';
import 'format.dart';
import 'session.dart';
import 'widgets.dart';
import 'widgets/coaching_menu_shell.dart';

void main() {
  usePathUrlStrategy();
  WidgetsFlutterBinding.ensureInitialized();
  SemanticsBinding.instance.ensureSemantics();
  runApp(const ProviderScope(child: FairylandApp()));
}

final routerProvider = Provider<GoRouter>((ref) {
  final session = ref.read(sessionProvider);
  return GoRouter(
    refreshListenable: session,
    initialLocation: '/splash',
    redirect: (context, state) {
      final location = state.matchedLocation;
      if (!session.ready) return location == '/splash' ? null : '/splash';
      if (!session.signedIn) {
        if (location == '/splash') return '/portal';
        if (AppPortal.isPublicRoute(location)) return null;
        return '/portal';
      }
      final portal = session.activePortal ?? AppPortal.inferForUser(session.role, session.studentType);
      if (AppPortal.isPublicRoute(location) || location == '/splash') {
        if (portal == null) return location == '/portal' ? null : '/portal';
        return signedInHomePath(session.role, session.studentType, portal);
      }
      if (portal == null) return '/portal';
      if (portal == AppPortal.school) {
        if (AppPortal.isCoachingRoute(location)) {
          return signedInHomePath(session.role, session.studentType, portal);
        }
      }
      if (portal == AppPortal.coaching) {
        if (AppPortal.isSchoolRoute(location)) {
          return signedInHomePath(session.role, session.studentType, portal);
        }
      }
      if (location == '/school/manage/batches') return '/coaching/batches';
      if (location == '/school/admin' || location == '/school/admin/') {
        return '/school/manage/dashboard';
      }
      if (location.startsWith('/school/admin/')) {
        return location.replaceFirst('/school/admin', '/school/manage');
      }
      if (location == '/school/students') return '/school/manage/students';
      if (location.startsWith('/school/manage/records/student') && state.uri.queryParameters['section'] == 'class') {
        return '/school/manage/classes/dashboard';
      }
      if (location == '/school' && (state.uri.queryParameters['section'] == 'class')) {
        return '/school/manage/classes/dashboard';
      }
      if (location == '/school/manage/classes' || location == '/school/manage/classes/') {
        return '/school/manage/classes/dashboard';
      }
      if (location == '/school/teachers') return '/school/manage/teachers';
      if (location == '/school/rights') return '/school/manage/rights';
      if (location == '/school/onboard') return '/school/manage/onboard';
      if (location == '/school/admission') return '/school/manage/admission';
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
      GoRoute(path: '/portal', builder: (_, __) => const PortalLandingPage()),
      GoRoute(
        path: '/login',
        builder: (_, state) {
          final p = state.uri.queryParameters['portal'];
          final portal = p == AppPortal.school ? AppPortal.school : AppPortal.coaching;
          return LoginPage(portal: portal);
        },
      ),
      GoRoute(path: '/login/school', builder: (_, __) => const LoginPage(portal: AppPortal.school)),
      GoRoute(path: '/login/coaching', builder: (_, __) => const LoginPage(portal: AppPortal.coaching)),
      GoRoute(path: '/home', builder: (_, __) => const HomeShell()),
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
      ShellRoute(
        builder: (_, __, child) => CoachingMenuShell(key: const ValueKey('coaching-shell-main'), child: child),
        routes: [
      GoRoute(path: '/profile', builder: (_, __) => const UserProfilePage()),
      GoRoute(path: '/content', builder: (_, __) => const ContentStudioPage()),
      GoRoute(path: '/content/explore', builder: (_, __) => const ExploreCoursesPage()),
      GoRoute(path: '/content/learning', builder: (_, __) => const MyLearningPage()),
      GoRoute(path: '/lms/content-library', builder: (_, __) => const ContentLibraryPage()),
      GoRoute(path: '/lms/content-library/upload', builder: (_, __) => const ContentLibraryUploadPage()),
      GoRoute(path: '/lms/plans', builder: (_, __) => const LearningPlansPage()),
      GoRoute(path: '/lms/assignments', builder: (_, __) => const LearningAssignmentsPage()),
      GoRoute(
        path: '/lms/play/:id',
        builder: (_, state) => LmsLibraryPlayerPage(
          contentLibraryId: state.pathParameters['id']!,
          title: state.extra is String ? state.extra as String : null,
        ),
      ),
      GoRoute(
        path: '/content/course/:id/manage',
        builder: (_, state) => CatalogCoursePage(courseId: state.pathParameters['id']!, manage: true),
      ),
      GoRoute(
        path: '/content/course/:id/pay',
        builder: (_, state) => CatalogCheckoutPage(courseId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/content/course/:id',
        builder: (_, state) => CatalogCoursePage(courseId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/content/lesson/:id',
        builder: (_, state) => CatalogPlayerPage(
          lessonId: state.pathParameters['id']!,
          title: state.extra is String ? state.extra as String : null,
        ),
      ),
      GoRoute(path: '/coaching/batches', builder: (_, __) => const CoachingBatchesPage(coachingContext: true)),
      GoRoute(path: '/menu/videos', builder: (_, __) => const PortalVideosPage()),
      GoRoute(path: '/menu/upload-video', builder: (_, __) => const UploadVideoPage()),
      GoRoute(path: '/menu/video-library-setup', builder: (_, __) => const VideoLibraryMenusPage()),
      GoRoute(path: '/menu/upload', builder: (_, __) => const PortalVideosPage()),
      GoRoute(path: '/menu/upload-advanced', builder: (_, __) => const UploadVideosPage()),
      GoRoute(path: '/menus', builder: (_, state) => StudyMenusPage(key: ValueKey(state.uri.queryParameters['menuId']), menuId: state.uri.queryParameters['menuId'])),
      GoRoute(path: '/menu/syllabus', builder: (_, __) => const SyllabusPage()),
      GoRoute(
        path: '/menus/new',
        builder: (_, state) => MenuFormPage(parentId: state.uri.queryParameters['parentId']),
      ),
      GoRoute(path: '/menu/downloads', builder: (_, __) => const DownloadsMenuPage()),
      GoRoute(path: '/menu/usage-history', builder: (_, __) => const UsageHistoryPage()),
      GoRoute(
        path: '/menu/current-affairs',
        builder: (_, __) => const CourseMenuPage(
          title: 'Current affairs',
          detail: 'Open a course to read daily current affairs and updates.',
        ),
      ),
      GoRoute(
        path: '/menu/quiz-feed',
        builder: (_, __) => const QuizzesHubPage(title: 'Khelo quiz feed'),
      ),
      GoRoute(path: '/menu/saved', builder: (_, __) => const SavedItemsPage()),
      GoRoute(path: '/menu/plus', builder: (_, __) => const CourseMenuPage(title: 'Plus', detail: 'Open a Plus course to study.')),
      GoRoute(path: '/menu/bookshala', builder: (_, __) => const CourseMenuPage(title: 'Pass Bookshala', detail: 'Open a course, then a subject folder, for books and files.')),
      GoRoute(path: '/menu/quiz', builder: (_, __) => const QuizzesHubPage()),
      GoRoute(path: '/tests', builder: (_, __) => const TestsPage()),
      GoRoute(path: '/homework', builder: (_, __) => const SchoolHomeworkPage()),
      GoRoute(path: '/events', builder: (_, __) => const SchoolEventsPage()),
      GoRoute(path: '/tests/give', builder: (_, __) => const GiveTestPage()),
      GoRoute(path: '/tests/new', builder: (_, __) => const TestFormPage()),
      GoRoute(path: '/tests/:id/edit', builder: (_, state) => TestFormPage(testId: state.pathParameters['id'])),
      GoRoute(
        path: '/tests/questions/create',
        builder: (_, state) => CreateQuestionAnswerPage(initial: state.extra is QuestionDraft ? state.extra as QuestionDraft : null),
      ),
      GoRoute(
        path: '/tests/:id/results',
        builder: (_, state) => TestResultsPage(
          id: state.pathParameters['id']!,
          initial: state.extra is Map<String, dynamic> ? state.extra as Map<String, dynamic> : null,
        ),
      ),
      GoRoute(path: '/tests/:id', builder: (_, state) => TakeTestPage(id: state.pathParameters['id']!)),
      GoRoute(path: '/menu/doubt', builder: (_, __) => const AskDoubtPage()),
      GoRoute(path: '/menu/wishlist', builder: (_, __) => const WishlistPage()),
      GoRoute(path: '/menu/omr', builder: (_, __) => const DigitalOmrPage()),
      GoRoute(path: '/menu/helpdesk', builder: (_, __) => const HelpdeskPage()),
      GoRoute(
        path: '/menu/helpdesk/chat',
        builder: (_, state) {
          final extra = state.extra is Map ? Map<String, dynamic>.from(state.extra as Map) : <String, dynamic>{};
          return SupportChatPage(
            withUserId: extra['userId']?.toString(),
            title: extra['name']?.toString() ?? 'Support team',
            direct: extra['direct'] == true,
          );
        },
      ),
      GoRoute(path: '/menu/scan', builder: (_, __) => const ScanQrPage()),
      GoRoute(path: '/menu/settings', builder: (_, __) => const SettingsPage()),
      GoRoute(path: '/admin/schedule-class', builder: (_, __) => const AdminScheduleClassPage()),
      GoRoute(path: '/admin/broadcast', builder: (_, __) => const AdminBroadcastPage()),
      GoRoute(
        path: '/hrm/clock-in',
        builder: (_, __) => const FairylandPageScaffold(
          title: 'Clock in',
          body: TeacherAttendanceClockPage(),
        ),
      ),
      GoRoute(path: '/hrm/manage', builder: (_, __) => const HrmManagePage()),
      GoRoute(
        path: '/hrm/:section',
        builder: (_, state) => HrmPage(section: state.pathParameters['section'] ?? 'home'),
      ),
      GoRoute(path: '/hrm', redirect: (_, __) => '/hrm/attendance'),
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
      ShellRoute(
        builder: (_, __, child) => CoachingMenuShell(key: const ValueKey('coaching-shell-school'), child: child),
        routes: [
      GoRoute(
        path: '/school',
        builder: (_, state) {
          final qp = state.uri.queryParameters;
          final kind = qp['kind'] ?? 'student';
          final section = qp['section'] ?? '';
          return SchoolManagePage(
            key: ValueKey('$kind|$section'),
            kind: kind,
            initialSection: section.isEmpty ? null : section,
          );
        },
      ),
      GoRoute(path: '/school/onboard', builder: (_, __) => const TeacherOnboardPage()),
      GoRoute(path: '/school/teachers', builder: (_, __) => const TeacherOnboardPage()),
      GoRoute(
        path: '/school/admission',
        builder: (_, state) => StudentAdmissionPage(fromBoard: state.uri.queryParameters['from'] == 'board'),
      ),
      GoRoute(path: '/school/students', builder: (_, __) => const StudentBoardPage()),
      GoRoute(path: '/school/rights', builder: (_, __) => const MenuRightsPage()),
      GoRoute(path: '/course/:id', builder: (_, state) => CourseDetailPage(id: state.pathParameters['id']!)),
      GoRoute(
        path: '/course-form',
        builder: (_, state) => CourseFormPage(existing: state.extra is Map<String, dynamic> ? state.extra as Map<String, dynamic> : null),
      ),
      GoRoute(
        path: '/course-wizard',
        builder: (_, state) => CourseWizardPage(existing: state.extra is Map<String, dynamic> ? state.extra as Map<String, dynamic> : null),
      ),
      GoRoute(path: '/subject/:id', builder: (_, state) => SubjectPage(id: state.pathParameters['id']!)),
      GoRoute(
        path: '/subject/:id/files',
        builder: (_, state) => LibraryPage(
          subjectId: state.pathParameters['id']!,
          folderId: state.uri.queryParameters['folderId'],
        ),
      ),
      GoRoute(
        path: '/live/:id',
        builder: (_, state) => LivePage(classId: state.pathParameters['id']!, title: state.extra as String? ?? 'Live class'),
      ),
      GoRoute(path: '/quiz/:id/results', builder: (_, state) => QuizResultsPage(id: state.pathParameters['id']!)),
      GoRoute(path: '/quiz/:id', builder: (_, state) => TakeQuizPage(id: state.pathParameters['id']!)),
      GoRoute(
        path: '/quiz-form',
        builder: (_, state) => QuizFormPage(subjectId: state.uri.queryParameters['subjectId'] ?? ''),
      ),
      GoRoute(
        path: '/chat/:courseId',
        builder: (_, state) => ChatPage(
          courseId: state.pathParameters['courseId']!,
          title: state.extra as String? ?? 'Course chat',
        ),
      ),
        ],
      ),
    ],
  );
});

class FairylandApp extends ConsumerWidget {
  const FairylandApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'FAIRYLAND',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      scrollBehavior: const AppScrollBehavior(),
      routerConfig: router,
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
    Future.microtask(() {
      if (!mounted) return;
      ref.read(sessionProvider).markReady();
    });
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}

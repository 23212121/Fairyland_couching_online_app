import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_web_plugins/flutter_web_plugins.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'format.dart';
import 'portal.dart';
import 'session.dart';
import 'widgets.dart';
import 'widgets/coaching_menu_shell.dart';
import 'widgets/session_idle_guard.dart';
import 'pages/chat_page.dart';
import 'pages/course_pages.dart';
import 'pages/course_wizard_page.dart';
import 'pages/give_test_page.dart';
import 'pages/home_page.dart';
import 'pages/payments_page.dart';
import 'pages/library_page.dart';
import 'pages/live/live_class_chat_page.dart';
import 'pages/live_page.dart';
import 'pages/login_page.dart';
import 'pages/student_login_page.dart';
import 'pages/student_register_page.dart';
import 'pages/menu_pages.dart';
import 'pages/study_menus_page.dart';
import 'pages/syllabus_page.dart';
import 'pages/quiz_page.dart';
import 'pages/quizzes_hub_page.dart';
import 'pages/admin/admin_broadcast_page.dart';
import 'pages/admin/admin_schedule_class_page.dart';
import 'pages/admin/user_access_page.dart';
import 'pages/admin/user_status_page.dart';
import 'pages/coaching/batch_hub_page.dart';
import 'pages/courses/course_management_detail_page.dart';
import 'pages/courses/course_management_list_page.dart';
import 'pages/coaching/coaching_assignment_detail_page.dart';
import 'pages/coaching/coaching_assignment_form_page.dart';
import 'pages/coaching/coaching_assignments_page.dart';
import 'pages/coaching/coaching_content_library_page.dart';
import 'pages/coaching/coaching_manage_hub_page.dart';
import 'pages/coaching/subject_form_page.dart';
import 'pages/coaching/subject_management_page.dart';
import 'pages/school/classes/classes_students_page.dart';
import 'pages/school/classes/classes_subjects_page.dart';
import 'pages/school/classes/coaching_batches_page.dart';
import 'pages/school/school_homework_page.dart';
import 'pages/school/school_events_page.dart';
import 'pages/school/teacher_attendance_clock_page.dart';
import 'pages/teacher_onboard_page.dart';
import 'pages/support_chat_page.dart';
import 'pages/teacher_student_chat_page.dart';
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
import 'pages/hrm_page.dart';
import 'pages/hrm_manage_page.dart';

const _coachingPortal = 'coaching';

void main() {
  usePathUrlStrategy();
  WidgetsFlutterBinding.ensureInitialized();
  SemanticsBinding.instance.ensureSemantics();
  runApp(const ProviderScope(child: FairylandCoachingApp()));
}

String _coachingHome(String? role, String? studentType) =>
    signedInHomePath(role, studentType, _coachingPortal);

String _withQuery(String path, Uri uri) => uri.hasQuery ? '$path?${uri.query}' : path;

String? _mapLegacySchoolRoute(String location, Uri uri) {
  if (location == '/school/admission' || location == '/school/manage/admission' || location == '/school/manage/students' || location == '/school/manage/admissions') {
    return '/coaching/students';
  }
  if (location == '/school/manage/teachers' || location == '/school/manage/onboard' || location.startsWith('/school/manage/teachers')) {
    return _withQuery('/coaching/teachers', uri);
  }
  if (location == '/school/manage/dashboard') return '/home';
  if (location == '/school/manage/homework') return '/homework';
  if (location == '/school/manage/events') return '/events';
  if (location == '/school/manage/finance') return '/payments';
  if (location == '/school/manage/notifications') return '/admin/broadcast';
  if (location == '/school/manage/modules' || location == '/school/manage/classes/reports') return '/payments';
  if (!location.startsWith('/school/manage/classes')) return null;
  if (location.contains('/subjects')) {
    return _withQuery('/coaching/subjects', uri);
  }
  if (location.contains('/students')) {
    return _withQuery('/coaching/students', uri);
  }
  if (location.contains('/teachers')) {
    return _withQuery('/coaching/teachers', uri);
  }
  if (location.contains('/sections')) {
    final sectionId = uri.queryParameters['sectionId'];
    final classId = uri.queryParameters['classId'];
    if (sectionId != null) {
      return Uri(
        path: '/coaching/batch',
        queryParameters: {
          'sectionId': sectionId,
          if (classId != null) 'classId': classId,
        },
      ).toString();
    }
  }
  return '/coaching/manage';
}

final routerProvider = Provider<GoRouter>((ref) {
  final session = ref.read(sessionProvider);
  final router = GoRouter(
    refreshListenable: session,
    initialLocation: '/splash',
    redirect: (context, state) {
      final location = state.matchedLocation;
      if (!session.ready) return location == '/splash' ? null : '/splash';
      if (!session.signedIn) {
        if (location == '/splash') return '/login';
        if (location == '/login' || location == '/register' || location == '/staff/login') return null;
        final next = state.uri.toString();
        return '/login?next=${Uri.encodeComponent(next)}';
      }
      ensureCoachingPortal(session);
      if (location == '/splash' || location == '/login' || location == '/register' || location == '/staff/login') {
        return _coachingHome(session.role, session.studentType);
      }
      if (location.startsWith('/school')) {
        final mapped = _mapLegacySchoolRoute(location, state.uri);
        return mapped ?? _coachingHome(session.role, session.studentType);
      }
      if (session.role == 'STUDENT' && location.startsWith('/admin/schedule-class')) {
        return '/home';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashPage()),
      GoRoute(path: '/login', builder: (_, __) => const StudentLoginPage()),
      GoRoute(path: '/register', builder: (_, __) => const StudentRegisterPage()),
      GoRoute(path: '/staff/login', builder: (_, __) => const LoginPage(portal: _coachingPortal)),
      GoRoute(path: '/home', builder: (_, __) => const HomeShell()),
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
          GoRoute(path: '/coaching/manage', builder: (_, __) => const CoachingManageHubPage()),
          GoRoute(path: '/coaching/courses', builder: (_, __) => const CourseManagementListPage()),
          GoRoute(
            path: '/coaching/courses/:courseId',
            builder: (_, state) => CourseManagementDetailPage(courseId: state.pathParameters['courseId']!),
          ),
          GoRoute(path: '/coaching/batches', builder: (_, __) => const CoachingBatchesPage(coachingContext: true)),
          GoRoute(
            path: '/coaching/batch',
            builder: (_, state) => BatchHubPage(
              sectionId: state.uri.queryParameters['sectionId'] ?? '',
              classId: state.uri.queryParameters['classId'],
              initialTab: state.uri.queryParameters['tab'],
            ),
          ),
          GoRoute(path: '/coaching/subjects', builder: (_, __) => const ClassesSubjectsPage()),
          GoRoute(path: '/coaching/manage-subjects', builder: (_, __) => const SubjectManagementPage()),
          GoRoute(
            path: '/coaching/manage-subjects/new',
            builder: (_, state) => SubjectFormPage(courseId: state.uri.queryParameters['courseId']),
          ),
          GoRoute(
            path: '/coaching/manage-subjects/:id',
            builder: (_, state) => SubjectFormPage(subjectId: state.pathParameters['id']),
          ),
          GoRoute(path: '/coaching/content-library', builder: (_, __) => const CoachingContentLibraryPage()),
          GoRoute(path: '/coaching/students', builder: (_, __) => const ClassesStudentsPage()),
          GoRoute(path: '/coaching/teachers', builder: (_, __) => const TeacherOnboardPage()),
          GoRoute(
            path: '/coaching/assignments',
            builder: (_, state) => CoachingAssignmentsPage(view: state.uri.queryParameters['view']),
          ),
          GoRoute(path: '/coaching/assignments/new', builder: (_, __) => const CoachingAssignmentFormPage()),
          GoRoute(
            path: '/coaching/assignments/:id',
            builder: (_, state) => CoachingAssignmentDetailPage(
              id: state.pathParameters['id']!,
              studentUserId: state.uri.queryParameters['student'],
            ),
          ),
          GoRoute(path: '/payments', builder: (_, __) => const PaymentsPage()),
          GoRoute(path: '/menu/videos', builder: (_, __) => const PortalVideosPage()),
          GoRoute(path: '/menu/upload-video', builder: (_, __) => const UploadVideoPage()),
          GoRoute(path: '/menu/video-library-setup', builder: (_, __) => const VideoLibraryMenusPage()),
          GoRoute(path: '/menu/upload', builder: (_, __) => const PortalVideosPage()),
          GoRoute(path: '/menu/upload-advanced', builder: (_, __) => const UploadVideosPage()),
          GoRoute(
            path: '/menus',
            builder: (_, state) => StudyMenusPage(
              key: ValueKey(state.uri.queryParameters['menuId']),
              menuId: state.uri.queryParameters['menuId'],
            ),
          ),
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
            builder: (_, state) => CreateQuestionAnswerPage(
              initial: state.extra is QuestionDraft ? state.extra as QuestionDraft : null,
            ),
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
          GoRoute(path: '/teacher-chat', builder: (_, __) => const TeacherStudentChatPage()),
          GoRoute(
            path: '/teacher-chat/thread',
            builder: (_, state) {
              final extra = state.extra is Map ? Map<String, dynamic>.from(state.extra as Map) : <String, dynamic>{};
              return TeacherStudentChatThreadPage(
                withUserId: extra['userId']?.toString() ?? state.uri.queryParameters['with'] ?? '',
                title: extra['name']?.toString() ?? 'Chat',
              );
            },
          ),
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
          GoRoute(path: '/admin/user-access', builder: (_, __) => const UserAccessPage()),
          GoRoute(path: '/admin/user-status', builder: (_, __) => const UserStatusPage()),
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
          GoRoute(path: '/course/:id', builder: (_, state) => CourseDetailPage(id: state.pathParameters['id']!)),
          GoRoute(
            path: '/course-form',
            builder: (_, state) => CourseFormPage(
              existing: state.extra is Map<String, dynamic> ? state.extra as Map<String, dynamic> : null,
            ),
          ),
          GoRoute(
            path: '/course-wizard',
            builder: (_, state) => CourseWizardPage(
              existing: state.extra is Map<String, dynamic> ? state.extra as Map<String, dynamic> : null,
            ),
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
            path: '/live/:id/chat',
            builder: (_, state) => LiveClassChatPage(
              classId: state.pathParameters['id']!,
              title: state.extra as String? ?? 'Live class',
            ),
          ),
          GoRoute(
            path: '/live/:id',
            builder: (_, state) => LivePage(
              classId: state.pathParameters['id']!,
              title: state.extra as String? ?? 'Live class',
            ),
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
  return router;
});

void ensureCoachingPortal(Session session) {
  if (session.activePortal != _coachingPortal) {
    Future.microtask(() => session.setActivePortal(_coachingPortal));
  }
}

class FairylandCoachingApp extends ConsumerWidget {
  const FairylandCoachingApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Fairyland Coaching',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      scrollBehavior: const AppScrollBehavior(),
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) => SessionIdleGuard(child: child ?? const SizedBox.shrink()),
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
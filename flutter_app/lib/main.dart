import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'pages/chat_page.dart';
import 'pages/course_pages.dart';
import 'pages/give_test_page.dart';
import 'pages/home_page.dart';
import 'pages/library_page.dart';
import 'pages/live_page.dart';
import 'pages/login_page.dart';
import 'pages/menu_pages.dart';
import 'pages/study_menus_page.dart';
import 'pages/syllabus_page.dart';
import 'pages/quiz_page.dart';
import 'pages/menu_rights_page.dart';
import 'pages/school_manage_page.dart';
import 'pages/hrm_page.dart';
import 'pages/hrm_manage_page.dart';
import 'pages/student_admission_page.dart';
import 'pages/student_board_page.dart';
import 'pages/teacher_onboard_page.dart';
import 'pages/support_chat_page.dart';
import 'pages/subject_page.dart';
import 'pages/take_test_page.dart';
import 'pages/test_form_page.dart';
import 'pages/test_results_page.dart';
import 'pages/tests_page.dart';
import 'pages/upload_page.dart';
import 'session.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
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
      if (!session.signedIn) return location == '/login' ? null : '/login';
      if (location == '/login' || location == '/splash') return '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashPage()),
      GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
      GoRoute(path: '/home', builder: (_, __) => const HomeShell()),
      GoRoute(path: '/menu/upload', builder: (_, __) => const UploadVideosPage()),
      GoRoute(path: '/menus', builder: (_, state) => StudyMenusPage(key: ValueKey(state.uri.queryParameters['menuId']), menuId: state.uri.queryParameters['menuId'])),
      GoRoute(path: '/menu/syllabus', builder: (_, __) => const SyllabusPage()),
      GoRoute(
        path: '/menus/new',
        builder: (_, state) => MenuFormPage(parentId: state.uri.queryParameters['parentId']),
      ),
      GoRoute(path: '/menu/downloads', builder: (_, __) => const DownloadsMenuPage()),
      GoRoute(path: '/menu/saved', builder: (_, __) => const SavedItemsPage()),
      GoRoute(path: '/menu/plus', builder: (_, __) => const CourseMenuPage(title: 'Plus', detail: 'Open a Plus course to study.')),
      GoRoute(path: '/menu/bookshala', builder: (_, __) => const CourseMenuPage(title: 'Pass Bookshala', detail: 'Open a course, then a subject folder, for books and files.')),
      GoRoute(path: '/menu/quiz', builder: (_, __) => const CourseMenuPage(title: 'Khelo Quiz', detail: 'Open a course and subject to play a quiz.')),
      GoRoute(path: '/tests', builder: (_, __) => const TestsPage()),
      GoRoute(path: '/tests/give', builder: (_, __) => const GiveTestPage()),
      GoRoute(path: '/tests/new', builder: (_, __) => const TestFormPage()),
      GoRoute(path: '/tests/:id/edit', builder: (_, state) => TestFormPage(testId: state.pathParameters['id'])),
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
      GoRoute(path: '/school', builder: (_, state) => SchoolManagePage(key: ValueKey(state.uri.queryParameters['kind'] ?? 'teacher'), kind: state.uri.queryParameters['kind'] ?? 'teacher')),
      GoRoute(path: '/school/onboard', builder: (_, __) => const TeacherOnboardPage()),
      GoRoute(path: '/school/admission', builder: (_, __) => const StudentAdmissionPage()),
      GoRoute(path: '/school/students', builder: (_, __) => const StudentBoardPage()),
      GoRoute(path: '/school/rights', builder: (_, __) => const MenuRightsPage()),
      GoRoute(path: '/hrm', builder: (_, __) => const HrmPage()),
      GoRoute(path: '/hrm/manage', builder: (_, __) => const HrmManagePage()),
      GoRoute(path: '/course/:id', builder: (_, state) => CourseDetailPage(id: state.pathParameters['id']!)),
      GoRoute(
        path: '/course-form',
        builder: (_, state) => CourseFormPage(existing: state.extra is Map<String, dynamic> ? state.extra as Map<String, dynamic> : null),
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
  );
});

class FairylandApp extends ConsumerWidget {
  const FairylandApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF0E6B56), brightness: Brightness.light);
    return MaterialApp.router(
      title: 'Fairyland',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: scheme.copyWith(secondary: const Color(0xFFB8893A)),
        scaffoldBackgroundColor: const Color(0xFFF6F3EC),
        appBarTheme: const AppBarTheme(centerTitle: false, backgroundColor: Color(0xFFF6F3EC), foregroundColor: Color(0xFF1B2430)),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0xFFE4DDD0))),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE4DDD0))),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        useMaterial3: true,
      ),
      routerConfig: router,
    );
  }
}

class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}

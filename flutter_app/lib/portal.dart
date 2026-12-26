import 'format.dart';

/// Which product surface the user signed into (persisted for routing).
abstract final class AppPortal {
  static const school = 'school';
  static const coaching = 'coaching';

  static String loginPath(String portal) =>
      portal == school ? '/login/school' : '/login/coaching';

  static String label(String portal) => portal == school ? 'School' : 'Online coaching';

  /// Home route after a successful sign-in for this portal.
  static String homePath(String portal, String? role, [String? studentType]) {
    if (portal == school) {
      if (isSchoolStudent(role, studentType)) return '/school/student';
      return '/school/manage/dashboard';
    }
    return '/home';
  }

  static String? inferForUser(String? role, String? studentType) {
    if (isSchoolStudent(role, studentType)) return school;
    if (isCoachingStudent(role, studentType)) return coaching;
    return null;
  }

  static bool accountFitsPortal(String portal, String? role, String? studentType) {
    if (portal == school) {
      if (isSchoolStudent(role, studentType)) return true;
      if (canSchoolDashboard(role)) return true;
      return false;
    }
    if (isSchoolStudent(role, studentType)) return false;
    return true;
  }

  static bool isPublicRoute(String location) {
    return location == '/portal' ||
        location == '/splash' ||
        location == '/login' ||
        location.startsWith('/login/');
  }

  static bool isSchoolRoute(String location) {
    return location.startsWith('/school');
  }

  static bool isCoachingRoute(String location) {
    if (isSchoolRoute(location)) return false;
    if (isPublicRoute(location)) return false;
    return location == '/home' ||
        location == '/profile' ||
        location.startsWith('/content') ||
        location.startsWith('/lms') ||
        location.startsWith('/coaching') ||
        location.startsWith('/menu/') ||
        location.startsWith('/menus') ||
        location.startsWith('/tests') ||
        location.startsWith('/course') ||
        location.startsWith('/live') ||
        location.startsWith('/quiz') ||
        location.startsWith('/chat') ||
        location.startsWith('/admin/') ||
        location == '/homework' ||
        location == '/events' ||
        location.startsWith('/hrm') ||
        location.startsWith('/library') ||
        location.startsWith('/inbox') ||
        location.startsWith('/payments') ||
        location.startsWith('/people') ||
        location.startsWith('/classes') ||
        location.startsWith('/student-board') ||
        location.startsWith('/support');
  }
}
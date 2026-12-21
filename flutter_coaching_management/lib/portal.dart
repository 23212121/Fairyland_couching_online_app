import 'format.dart';

/// Coaching app: portal helpers for login and routing.
abstract final class AppPortal {
  static const school = 'school';
  static const coaching = 'coaching';

  static String label(String portal) => portal == school ? 'School' : 'Online coaching';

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
    return coaching;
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
}
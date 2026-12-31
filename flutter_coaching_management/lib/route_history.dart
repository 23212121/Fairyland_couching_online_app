/// Tracks coaching pages so Back can reopen the previous screen after `go`.
class CoachingRouteHistory {
  CoachingRouteHistory._();

  static final List<String> _entries = <String>[];

  static void record(String location) {
    final next = location.trim();
    if (next.isEmpty) return;
    if (_entries.isNotEmpty && _entries.last == next) return;
    if (_entries.length >= 2 && _entries[_entries.length - 2] == next) {
      _entries.removeLast();
      return;
    }
    _entries.add(next);
    if (_entries.length > 40) _entries.removeAt(0);
  }

  static String? previous() {
    for (var i = _entries.length - 2; i >= 0; i--) {
      final entry = _entries[i];
      final path = Uri.tryParse(entry)?.path ?? entry;
      if (path == '/splash' || path == '/login' || path == '/register' || path == '/staff/login' || path.startsWith('/login')) {
        continue;
      }
      return entry;
    }
    return null;
  }

  static void clear() => _entries.clear();
}

bool coachingShowsBack(String path) {
  if (path == '/home' || path == '/portal' || path == '/splash') return false;
  if (path == '/login' || path == '/register' || path == '/staff/login') return false;
  if (path.startsWith('/login')) return false;
  return true;
}

/// Side-menu destinations that should keep the dashboard header, with no back arrow.
bool coachingMenuRoot(String path) {
  const roots = <String>{
    '/content',
    '/content/explore',
    '/content/learning',
    '/lms/content-library',
    '/lms/plans',
    '/lms/assignments',
    '/menu/videos',
    '/menu/upload-video',
    '/menu/upload',
    '/menu/upload-advanced',
    '/menus',
    '/menu/video-library-setup',
    '/menu/syllabus',
    '/menu/downloads',
    '/menu/usage-history',
    '/menu/saved',
    '/menu/plus',
    '/menu/bookshala',
    '/menu/quiz',
    '/menu/current-affairs',
    '/menu/quiz-feed',
    '/menu/doubt',
    '/menu/wishlist',
    '/menu/omr',
    '/menu/helpdesk',
    '/menu/scan',
    '/menu/settings',
    '/profile',
    '/tests',
    '/tests/give',
    '/admin/schedule-class',
    '/admin/broadcast',
    '/admin/user-access',
    '/admin/user-status',
    '/coaching/manage',
    '/coaching/courses',
    '/coaching/batches',
    '/coaching/subjects',
    '/coaching/manage-subjects',
    '/coaching/content-library',
    '/coaching/students',
    '/coaching/teachers',
    '/coaching/assignments',
    '/payments',
    '/homework',
    '/events',
    '/hrm',
  };
  if (roots.contains(path)) return true;
  return path.startsWith('/hrm/');
}

String coachingMenuTitle(String path) {
  return switch (path) {
    '/content' => 'Content & Videos',
    '/content/explore' => 'Explore Courses',
    '/content/learning' => 'My Courses',
    '/lms/content-library' => 'Content library',
    '/lms/plans' => 'Learning plans',
    '/lms/assignments' => 'Assignments',
    '/menu/videos' => 'Watch videos',
    '/menu/upload-video' => 'Upload video',
    '/menu/upload-advanced' => 'Upload',
    '/menus' => 'Study menus',
    '/menu/video-library-setup' => 'Video folders',
    '/menu/syllabus' => 'Syllabus',
    '/menu/downloads' => 'Downloads',
    '/menu/usage-history' => 'Usage history',
    '/menu/saved' => 'Saved Items',
    '/menu/plus' => 'Plus',
    '/menu/bookshala' => 'Pass Bookshala',
    '/menu/quiz' => 'Khelo Quiz',
    '/menu/current-affairs' => 'Current affairs',
    '/menu/quiz-feed' => 'Khelo quiz feed',
    '/menu/doubt' => 'Ask Doubt',
    '/menu/wishlist' => 'Wishlist',
    '/menu/omr' => 'Digital OMR',
    '/menu/helpdesk' => 'Helpdesk',
    '/menu/scan' => 'Scan QR code',
    '/menu/settings' => 'Settings',
    '/profile' => 'Profile',
    '/tests' => 'Tests',
    '/tests/give' => 'Give test',
    '/admin/schedule-class' => 'Schedule class',
    '/admin/broadcast' => 'Send message',
    '/admin/user-access' => 'Account access',
    '/admin/user-status' => 'Check User status',
    '/coaching/manage' => 'Coaching management',
    '/coaching/courses' => 'All courses',
    '/coaching/manage-subjects' => 'Subjects',
    '/coaching/students' => 'Students',
    '/coaching/teachers' => 'Teachers',
    '/coaching/assignments' => 'Assignments',
    '/payments' => 'Payments',
    _ => path.startsWith('/hrm') ? 'HRM' : 'Fairyland Coaching',
  };
}

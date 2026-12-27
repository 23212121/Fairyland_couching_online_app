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

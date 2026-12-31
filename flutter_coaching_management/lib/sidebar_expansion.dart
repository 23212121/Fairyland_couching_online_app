import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Session-scoped expand/collapse for sidebar groups.
///
/// Survives widget remounts (route changes, mobile rail close/open). A group
/// stays open until the user taps its header again; navigating between child
/// pages does not collapse it.
class SidebarExpansion extends ChangeNotifier {
  static const schoolManage = 'school_manage';
  static const schoolClasses = 'school_classes';
  static const schoolStudents = 'school_students';
  static const coachingManage = 'coaching_manage';
  static const schoolStudentPortal = 'school_student_portal';

  static const adminMenuPrefix = 'admin_menu_';
  static String adminMenu(String id) => '$adminMenuPrefix$id';
  static String studentClass(String id) => 'student_class_$id';

  final Set<String> _open = {};
  final Set<String> _closed = {};

  bool isOpen(String id, {bool underRoute = false}) {
    if (_closed.contains(id)) return false;
    if (_open.contains(id)) return true;
    return underRoute;
  }

  void toggle(String id, {required bool currentlyOpen}) {
    if (currentlyOpen) {
      _open.remove(id);
      _closed.add(id);
    } else {
      _closed.remove(id);
      _open.add(id);
    }
    notifyListeners();
  }

  void ensureOpen(String id) {
    final removed = _closed.remove(id);
    final added = _open.add(id);
    if (removed || added) notifyListeners();
  }

  /// Opens [keep] and closes every other open menu in the same group.
  void openOnly(Set<String> keep, {required String prefix}) {
    final others = _open.where((key) => key.startsWith(prefix) && !keep.contains(key)).toList();
    for (final key in others) {
      _open.remove(key);
      _closed.add(key);
    }
    for (final id in keep) {
      _closed.remove(id);
      _open.add(id);
    }
    notifyListeners();
  }

  void closeGroup(String prefix) {
    final open = _open.where((key) => key.startsWith(prefix)).toList();
    if (open.isEmpty) return;
    for (final key in open) {
      _open.remove(key);
      _closed.add(key);
    }
    notifyListeners();
  }
}

final sidebarExpansionProvider = ChangeNotifierProvider<SidebarExpansion>((ref) => SidebarExpansion());

import '../../api.dart';
import 'video_library_constants.dart';

/// Creates class → section → subject menu folders from school/coaching class catalog.
class VideoLibrarySync {
  static Future<int> syncFromCatalog(Api api, {String? academicYear}) async {
    var created = 0;
    final catalog = await api.classCatalogClasses(academicYear: academicYear);
    for (final c in catalog) {
      final cid = c['id']?.toString();
      if (cid == null) continue;
      final className = c['name']?.toString() ?? 'Class';
      final roots = await api.menus(className: VideoLibraryNavConstants.menuClassTag);
      final routePath = '/coaching/batches?classId=$cid';
      final classMenu = await _ensureMenu(
        api,
        roots,
        className,
        parentId: null,
        routePath: routePath,
        catalogId: cid,
      );
      created += classMenu.$2;
      final classMenuId = classMenu.$1['id']?.toString();
      if (classMenuId == null) continue;

      final secs = await api.classCatalogSections(cid);
      final subj = await api.classCatalogSubjects(cid);
      final existingSecs = await api.menus(parentId: classMenuId);
      for (final s in secs) {
        final sectionId = s['id']?.toString();
        final display = s['displayName']?.toString();
        final secLabel = (display != null && display.isNotEmpty) ? display : 'Section ${s['name']}';
        final secMenu = await _ensureMenu(
          api,
          existingSecs,
          secLabel,
          parentId: classMenuId,
          routePath: sectionId == null
              ? null
              : '/school/manage/classes/students?classId=$cid&sectionId=$sectionId',
        );
        created += secMenu.$2;
        final secId = secMenu.$1['id']?.toString();
        if (secId == null) continue;
        final existingSub = await api.menus(parentId: secId);
        for (final sub in subj) {
          final subjectId = sub['id']?.toString();
          final name = sub['subjectName']?.toString() ?? 'Subject';
          final subMenu = await _ensureMenu(
            api,
            existingSub,
            name,
            parentId: secId,
            routePath: subjectId == null
                ? null
                : '/school/manage/classes/students?classId=$cid&sectionId=$sectionId&catalogSubjectId=$subjectId',
          );
          created += subMenu.$2;
        }
      }
    }
    return created;
  }

  /// Returns `(menu map, 1 if created else 0)`.
  static Future<(Map<String, dynamic>, int)> _ensureMenu(
    Api api,
    List<Map<String, dynamic>> siblings,
    String name, {
    required String? parentId,
    String? routePath,
    String? catalogId,
  }) async {
    final match = siblings.where((m) => _sameMenu(m, name, catalogId)).toList();
    if (match.isNotEmpty) {
      final found = match.first;
      final id = found['id']?.toString();
      if (routePath != null && routePath.isNotEmpty && id != null) {
        final existing = found['routePath']?.toString() ?? found['route_path']?.toString() ?? '';
        if (existing.isEmpty) {
          try {
            await api.updateMenu(id, routePath: routePath);
          } catch (_) {}
        }
      }
      return (found, 0);
    }
    final row = await api.createMenu(
      parentId: parentId,
      name: name,
      className: VideoLibraryNavConstants.menuClassTag,
      showDescription: true,
      description: 'Video folder for $name',
      routePath: routePath,
    );
    return (row, 1);
  }

  static bool _sameMenu(Map<String, dynamic> menu, String name, String? catalogId) {
    if (catalogId != null && catalogId.isNotEmpty) {
      final route = menu['routePath']?.toString() ?? menu['route_path']?.toString() ?? '';
      if (route.contains('classId=$catalogId')) return true;
    }
    return menu['name']?.toString().toLowerCase() == name.toLowerCase();
  }
}
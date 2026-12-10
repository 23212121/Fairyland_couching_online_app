import '../../api.dart';
import 'video_library_constants.dart';

/// Creates class → section → subject menu folders from school/coaching class catalog.
class VideoLibrarySync {
  static Future<int> syncFromCatalog(Api api) async {
    var created = 0;
    final catalog = await api.classCatalogClasses();
    for (final c in catalog) {
      final cid = c['id']?.toString();
      if (cid == null) continue;
      final className = c['name']?.toString() ?? 'Class';
      final roots = await api.menus(className: VideoLibraryNavConstants.menuClassTag);
      final classMenu = await _ensureMenu(api, roots, className, parentId: null);
      created += classMenu.$2;
      final classMenuId = classMenu.$1['id']?.toString();
      if (classMenuId == null) continue;

      final secs = await api.classCatalogSections(cid);
      final subj = await api.classCatalogSubjects(cid);
      final existingSecs = await api.menus(parentId: classMenuId);
      for (final s in secs) {
        final display = s['displayName']?.toString();
        final secLabel = (display != null && display.isNotEmpty) ? display : 'Section ${s['name']}';
        final secMenu = await _ensureMenu(api, existingSecs, secLabel, parentId: classMenuId);
        created += secMenu.$2;
        final secId = secMenu.$1['id']?.toString();
        if (secId == null) continue;
        final existingSub = await api.menus(parentId: secId);
        for (final sub in subj) {
          final name = sub['subjectName']?.toString() ?? 'Subject';
          final subMenu = await _ensureMenu(api, existingSub, name, parentId: secId);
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
  }) async {
    final match = siblings.where((m) => m['name']?.toString().toLowerCase() == name.toLowerCase()).toList();
    if (match.isNotEmpty) return (match.first, 0);
    final row = await api.createMenu(
      parentId: parentId,
      name: name,
      className: VideoLibraryNavConstants.menuClassTag,
      showDescription: true,
      description: 'Video folder for $name',
    );
    return (row, 1);
  }
}
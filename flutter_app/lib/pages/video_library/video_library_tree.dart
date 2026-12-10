import '../../api.dart';
import 'video_library_constants.dart';

class VideoLibraryTree {
  VideoLibraryTree({required this.classMenus, required this.sectionsByClass, required this.subjectsBySection});

  final List<Map<String, dynamic>> classMenus;
  final Map<String, List<Map<String, dynamic>>> sectionsByClass;
  final Map<String, List<Map<String, dynamic>>> subjectsBySection;

  static Future<VideoLibraryTree> load(Api api) async {
    final classes = await api.menus(className: VideoLibraryNavConstants.menuClassTag);
    final sectionsByClass = <String, List<Map<String, dynamic>>>{};
    final subjectsBySection = <String, List<Map<String, dynamic>>>{};
    for (final c in classes) {
      final cid = c['id']?.toString();
      if (cid == null) continue;
      final sections = await api.menus(parentId: cid);
      sectionsByClass[cid] = sections;
      for (final s in sections) {
        final sid = s['id']?.toString();
        if (sid == null) continue;
        subjectsBySection[sid] = await api.menus(parentId: sid);
      }
    }
    return VideoLibraryTree(classMenus: classes, sectionsByClass: sectionsByClass, subjectsBySection: subjectsBySection);
  }

  List<Map<String, dynamic>> sectionsFor(String? classMenuId) =>
      classMenuId == null ? [] : (sectionsByClass[classMenuId] ?? []);

  List<Map<String, dynamic>> subjectsFor(String? sectionMenuId) =>
      sectionMenuId == null ? [] : (subjectsBySection[sectionMenuId] ?? []);

  String? subjectMenuId(String? classMenuId, String? sectionMenuId, String? subjectMenuId) => subjectMenuId;

  String buildDescription({
    required String topic,
    required String visibility,
    String? sectionLabel,
    String? status,
    String? publishAtIso,
    String? academicYear,
    bool notifyStudents = true,
    bool notifyTeachers = true,
    String? catalogSectionId,
    String? catalogSubjectId,
  }) {
    final parts = <String>[
      if (topic.isNotEmpty) 'Topic: $topic',
      if (academicYear != null && academicYear.isNotEmpty) 'Year: $academicYear',
      'Visibility: $visibility',
      if (sectionLabel != null && sectionLabel.isNotEmpty) 'Section: $sectionLabel',
      if (catalogSectionId != null && catalogSectionId.isNotEmpty) 'SectionId: $catalogSectionId',
      if (catalogSubjectId != null && catalogSubjectId.isNotEmpty) 'CatalogSubjectId: $catalogSubjectId',
      if (status != null) 'Status: $status',
      if (publishAtIso != null && publishAtIso.isNotEmpty) 'PublishAt: $publishAtIso',
      'Notify: ${notifyStudents ? 'students' : 'none'}',
      'NotifyTeachers: ${notifyTeachers ? 'yes' : 'no'}',
    ];
    return parts.join('\n');
  }
}

String catalogDuration(dynamic seconds) {
  final n = seconds is num ? seconds.toInt() : int.tryParse('$seconds') ?? 0;
  if (n <= 0) return '';
  final hours = n ~/ 3600;
  final minutes = (n % 3600) ~/ 60;
  final secs = n % 60;
  if (hours > 0) {
    return '$hours:${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }
  return '${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
}

Map<String, dynamic> catalogCard(Map<String, dynamic> detail) {
  final card = detail['card'];
  if (card is Map) return Map<String, dynamic>.from(card);
  return detail;
}

List<Map<String, dynamic>> catalogChapters(Map<String, dynamic> detail) {
  return (detail['chapters'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
}

List<Map<String, dynamic>> catalogCourseSubjects(Map<String, dynamic> detail) {
  return (detail['subjects'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
}

List<Map<String, dynamic>> catalogLooseLessons(Map<String, dynamic> detail) {
  return (detail['ungroupedLessons'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
}

List<Map<String, dynamic>> catalogLessonsOf(Map<String, dynamic> chapter) {
  return (chapter['lessons'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
}

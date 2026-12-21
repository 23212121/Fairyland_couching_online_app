class LiveSessionContext {
  const LiveSessionContext({
    required this.classId,
    this.subjectTitle,
    this.sessionTitle,
    this.subjectId,
    this.courseId,
    this.courseTitle,
    this.description,
  });

  final String classId;
  final String? subjectTitle;
  final String? sessionTitle;
  final String? subjectId;
  final String? courseId;
  final String? courseTitle;
  final String? description;

  String get appBarTitle => subjectTitle?.isNotEmpty == true ? subjectTitle! : (sessionTitle ?? 'Live class');

  String get headline => sessionTitle ?? 'Live session';

  factory LiveSessionContext.fromRoute({required String classId, Object? extra, String? fallbackTitle}) {
    if (extra is LiveSessionContext) return extra;
    if (extra is Map) {
      final map = Map<String, dynamic>.from(extra);
      return LiveSessionContext(
        classId: classId,
        subjectTitle: map['subjectTitle']?.toString(),
        sessionTitle: map['title']?.toString() ?? map['sessionTitle']?.toString() ?? fallbackTitle,
        subjectId: map['subjectId']?.toString(),
        courseId: map['courseId']?.toString(),
        courseTitle: map['courseTitle']?.toString(),
        description: map['description']?.toString(),
      );
    }
    return LiveSessionContext(classId: classId, sessionTitle: fallbackTitle ?? 'Live class');
  }

  Map<String, dynamic> toMap() => {
        'subjectTitle': subjectTitle,
        'title': sessionTitle,
        'subjectId': subjectId,
        'courseId': courseId,
        'courseTitle': courseTitle,
        'description': description,
      };
}

void pushLiveSession(context, {required String classId, required Map<String, dynamic> item}) {
  // ignore: use_build_context_synchronously
  context.push(
    '/live/$classId',
    extra: LiveSessionContext(
      classId: classId,
      subjectTitle: item['subjectTitle']?.toString(),
      sessionTitle: item['title']?.toString(),
      subjectId: item['subjectId']?.toString(),
      courseId: item['courseId']?.toString(),
      courseTitle: item['courseTitle']?.toString(),
    ),
  );
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../theme/student_coach_theme.dart';
import '../../widgets.dart';
import '../../widgets/web_text_sync.dart';

class LiveClassScheduleForm extends ConsumerStatefulWidget {
  const LiveClassScheduleForm({
    super.key,
    this.existing,
    this.embedded = false,
    this.onSaved,
  });

  final Map<String, dynamic>? existing;
  final bool embedded;
  final VoidCallback? onSaved;

  @override
  ConsumerState<LiveClassScheduleForm> createState() => LiveClassScheduleFormState();
}

class LiveClassScheduleFormState extends ConsumerState<LiveClassScheduleForm> {
  final topic = TextEditingController();
  final description = TextEditingController();
  List<Map<String, dynamic>> courses = [];
  List<Map<String, dynamic>> subjects = [];
  List<Map<String, dynamic>> chapters = [];
  List<Map<String, dynamic>> teachers = [];
  String? courseId;
  String? subjectId;
  String? chapterId;
  String? teacherId;
  String accessType = 'PAID';
  DateTime start = DateTime.now().add(const Duration(minutes: 15));
  DateTime end = DateTime.now().add(const Duration(minutes: 75));
  bool loading = true;
  bool saving = false;
  String? error;

  bool get admin => isAdmin(ref.read(sessionProvider).role);
  bool get editing => widget.existing != null;

  List<Map<String, dynamic>> get subjectsForCourse {
    if (courseId == null || courseId!.isEmpty) return const [];
    return subjects.where((subject) => subject['courseId']?.toString() == courseId).toList();
  }

  List<Map<String, dynamic>> get chaptersForSubject {
    if (subjectId == null || subjectId!.isEmpty) return const [];
    return chapters.where((chapter) => chapter['subjectId']?.toString() == subjectId).toList();
  }

  List<Map<String, dynamic>> get teachersForCourse {
    if (courseId == null || courseId!.isEmpty) return teachers;
    return teachers.where((teacher) {
      final ids = [for (final id in teacher['courseIds'] as List? ?? []) id.toString()];
      return ids.contains(courseId);
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      topic.text = existing['topic']?.toString() ?? '';
      description.text = existing['description']?.toString() ?? '';
      courseId = existing['courseId']?.toString();
      subjectId = existing['subjectId']?.toString();
      chapterId = existing['chapterId']?.toString();
      teacherId = existing['teacherId']?.toString();
      accessType = (existing['accessType']?.toString() ?? 'PAID').toUpperCase() == 'FREE' ? 'FREE' : 'PAID';
      start = DateTime.tryParse(existing['startAt']?.toString() ?? '')?.toLocal() ?? start;
      end = DateTime.tryParse(existing['endAt']?.toString() ?? '')?.toLocal() ?? end;
    }
    load();
  }

  @override
  void dispose() {
    topic.dispose();
    description.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final options = await ref.read(apiProvider).liveClassScheduleOptions();
      if (!mounted) return;
      setState(() {
        courses = _maps(options['courses']);
        subjects = _maps(options['subjects']);
        chapters = _maps(options['chapters']);
        teachers = _maps(options['teachers']);
        if (!admin) {
          teacherId = options['teacherId']?.toString() ?? ref.read(sessionProvider).userId;
        }
        loading = false;
      });
      _syncSelections();
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        loading = false;
      });
    }
  }

  List<Map<String, dynamic>> _maps(dynamic raw) => [
        for (final item in raw as List? ?? [])
          if (item is Map) Map<String, dynamic>.from(item),
      ];

  void _syncSelections() {
    setState(() {
      if (courseId != null && !courses.any((row) => row['id']?.toString() == courseId)) {
        courseId = courses.length == 1 ? courses.first['id']?.toString() : null;
      }
      final matchingSubjects = subjectsForCourse;
      if (subjectId == null || subjectId!.isEmpty || !matchingSubjects.any((row) => row['id']?.toString() == subjectId)) {
        subjectId = matchingSubjects.isEmpty ? null : matchingSubjects.first['id']?.toString();
      }
      final matchingChapters = chaptersForSubject;
      if (chapterId == null || chapterId!.isEmpty || !matchingChapters.any((row) => row['id']?.toString() == chapterId)) {
        chapterId = matchingChapters.isEmpty ? null : matchingChapters.first['id']?.toString();
      }
      if (admin) {
        final matchingTeachers = teachersForCourse;
        if (teacherId == null || teacherId!.isEmpty || !matchingTeachers.any((row) => row['id']?.toString() == teacherId)) {
          teacherId = matchingTeachers.isEmpty ? null : matchingTeachers.first['id']?.toString();
        }
      }
    });
  }

  Future<void> save() async {
    FocusManager.instance.primaryFocus?.unfocus();
    await Future<void>.delayed(const Duration(milliseconds: 80));
    if (!mounted) return;
    topic.text = WebTextSync.valueFor(label: 'Topic') ?? topic.text;
    description.text = WebTextSync.valueFor(label: 'Description') ?? description.text;
    if (courseId == null || courseId!.isEmpty) {
      setState(() => error = 'Choose a course.');
      return;
    }
    if (subjectId == null || subjectId!.isEmpty) {
      setState(() => error = 'Choose a subject.');
      return;
    }
    if (chapterId == null || chapterId!.isEmpty) {
      setState(() => error = 'Choose a chapter.');
      return;
    }
    if (teacherId == null || teacherId!.isEmpty) {
      setState(() => error = 'Choose the teacher who will conduct this class.');
      return;
    }
    final chapterTitle = _chapterTitle();
    if (chapterTitle.isEmpty) {
      setState(() => error = 'Choose a chapter title.');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    final body = {
      'title': chapterTitle,
      'topic': topic.text.trim(),
      'description': description.text.trim(),
      'courseId': courseId,
      'subjectId': subjectId,
      'chapterId': chapterId,
      'teacherId': teacherId,
      'accessType': accessType,
      'startAt': start.toUtc().toIso8601String(),
      'endAt': end.toUtc().toIso8601String(),
    };
    try {
      final api = ref.read(apiProvider);
      if (editing) {
        await api.updateLiveClass(widget.existing!['id'].toString(), body);
      } else {
        await api.scheduleClass(body);
      }
      if (!mounted) return;
      widget.onSaved?.call();
      if (!widget.embedded) Navigator.pop(context, true);
    } catch (err) {
      if (mounted) setState(() => error = errorText(err));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  String _chapterTitle() {
    for (final chapter in chaptersForSubject) {
      if (chapter['id']?.toString() == chapterId) {
        return chapter['title']?.toString().trim() ?? '';
      }
    }
    return widget.existing?['title']?.toString().trim() ?? '';
  }

  Future<DateTime?> _pickDateTime(DateTime initial) async {
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(initial));
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Widget _courseField() {
    return AppDropdownField<String>(
      label: 'Course',
      value: courses.any((row) => row['id']?.toString() == courseId) ? courseId : null,
      isRequired: true,
      enabled: courses.isNotEmpty,
      helperText: courses.isEmpty ? 'No assigned courses yet' : 'Course for this live class',
      items: [
        for (final course in courses)
          DropdownMenuItem(value: course['id']?.toString(), child: Text(course['title']?.toString() ?? 'Course')),
      ],
      onChanged: courses.isEmpty
          ? null
          : (value) {
              courseId = value;
              subjectId = null;
              chapterId = null;
              _syncSelections();
            },
    );
  }

  Widget _subjectField() {
    return AppDropdownField<String>(
      label: 'Subject',
      value: subjectsForCourse.any((row) => row['id']?.toString() == subjectId) ? subjectId : null,
      isRequired: true,
      enabled: subjectsForCourse.isNotEmpty,
      helperText: courseId == null ? 'Choose a course first' : 'Subject under the selected course',
      items: [
        for (final subject in subjectsForCourse)
          DropdownMenuItem(value: subject['id']?.toString(), child: Text(subject['title']?.toString() ?? 'Subject')),
      ],
      onChanged: subjectsForCourse.isEmpty
          ? null
          : (value) {
              subjectId = value;
              chapterId = null;
              _syncSelections();
            },
    );
  }

  Widget _chapterField() {
    return AppDropdownField<String>(
      label: 'Chapter title',
      value: chaptersForSubject.any((row) => row['id']?.toString() == chapterId) ? chapterId : null,
      isRequired: true,
      enabled: chaptersForSubject.isNotEmpty,
      helperText: subjectId == null
          ? 'Choose a subject first'
          : (chaptersForSubject.isEmpty ? 'Add a chapter under this subject first' : 'Chapter title for this live class'),
      items: [
        for (final chapter in chaptersForSubject)
          DropdownMenuItem(value: chapter['id']?.toString(), child: Text(chapter['title']?.toString() ?? 'Chapter')),
      ],
      onChanged: chaptersForSubject.isEmpty ? null : (value) => setState(() => chapterId = value),
    );
  }

  Widget _teacherField() {
    if (!admin) {
      return InputDecorator(
        decoration: const InputDecoration(labelText: 'Teacher', border: OutlineInputBorder()),
        child: Text(ref.watch(sessionProvider).fullName ?? 'You'),
      );
    }
    return AppDropdownField<String>(
      label: 'Teacher',
      value: teachersForCourse.any((row) => row['id']?.toString() == teacherId) ? teacherId : null,
      isRequired: true,
      enabled: teachersForCourse.isNotEmpty,
      helperText: courseId == null ? 'Choose a course first' : 'Teacher assigned to this course and subject',
      items: [
        for (final teacher in teachersForCourse)
          DropdownMenuItem(
            value: teacher['id']?.toString(),
            child: Text(teacher['fullName']?.toString() ?? 'Teacher'),
          ),
      ],
      onChanged: teachersForCourse.isEmpty ? null : (value) => setState(() => teacherId = value),
    );
  }

  Widget _classTypeField() {
    return AppDropdownField<String>(
      label: 'Class type',
      value: accessType,
      isRequired: true,
      helperText: accessType == 'FREE' ? 'Demo class students can join from a free published course' : 'Live class for students with course access',
      items: const [
        DropdownMenuItem(value: 'PAID', child: Text('Live class')),
        DropdownMenuItem(value: 'FREE', child: Text('Demo class')),
      ],
      onChanged: (value) => setState(() => accessType = value ?? 'PAID'),
    );
  }

  Widget _dateCard({
    required String label,
    required DateTime value,
    required VoidCallback onTap,
  }) {
    return Material(
      color: const Color(0xFFF8FAFC),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: StudentCoachColors.header.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.event_outlined, color: StudentCoachColors.header),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: const TextStyle(color: Color(0xFF64748B), fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(formatWhen(value.toIso8601String()), style: const TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              const Icon(Icons.edit_calendar_outlined, color: Color(0xFF94A3B8)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: Color(0xFF0F172A))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(sessionProvider).role;
    if (!isAdmin(role) && !isTeacher(role)) {
      return const EmptyView(
        title: 'Only a teacher or administrator can schedule a class',
      );
    }
    final phone = CoachLayout.isPhone(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 760;
        final details = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _sectionTitle('Class details'),
            _courseField(),
            const AppFormFieldGap(),
            _subjectField(),
            const AppFormFieldGap(),
            _chapterField(),
            const AppFormFieldGap(),
            _teacherField(),
            const AppFormFieldGap(),
            _classTypeField(),
          ],
        );
        final schedule = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _sectionTitle('Schedule and notes'),
            AppTextField(label: 'Topic', controller: topic),
            AppTextField(label: 'Description', controller: description, maxLines: 3),
            const SizedBox(height: 8),
            _dateCard(
              label: 'Start',
              value: start,
              onTap: () async {
                final next = await _pickDateTime(start);
                if (next != null) {
                  setState(() {
                    start = next;
                    if (!end.isAfter(start)) end = start.add(const Duration(hours: 1));
                  });
                }
              },
            ),
            const SizedBox(height: 10),
            _dateCard(
              label: 'End',
              value: end,
              onTap: () async {
                final next = await _pickDateTime(end);
                if (next != null) setState(() => end = next);
              },
            ),
          ],
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.embedded) ...[
              Text(
                editing ? 'Edit class' : 'Schedule class',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
            ],
            Text(
              admin
                  ? 'Choose the course, subject, chapter title, and teacher. Live and demo classes use the chapter title.'
                  : 'Your assigned courses, subjects, and chapters are listed. You will conduct this class.',
              style: const TextStyle(color: Color(0xFF64748B), height: 1.4),
            ),
            const SizedBox(height: 16),
            if (loading) const LinearProgressIndicator(),
            if (error != null) ...[
              Text(error!, style: const TextStyle(color: AppColors.error)),
              const SizedBox(height: 12),
            ],
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: details),
                  const SizedBox(width: 24),
                  Expanded(child: schedule),
                ],
              )
            else ...[
              details,
              const SizedBox(height: 20),
              schedule,
            ],
            const SizedBox(height: 20),
            Align(
              alignment: phone ? Alignment.center : Alignment.centerRight,
              child: SizedBox(
                width: phone ? double.infinity : 240,
                height: 48,
                child: FilledButton(
                  onPressed: saving || loading ? null : save,
                  style: FilledButton.styleFrom(
                    backgroundColor: StudentCoachColors.header,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: saving
                      ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(editing ? 'Save changes' : (accessType == 'FREE' ? 'Schedule demo class' : 'Schedule live class')),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

Future<bool?> showLiveClassScheduleSheet(BuildContext context, {Map<String, dynamic>? existing}) {
  final phone = CoachLayout.isPhone(context);
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (context) {
      final height = MediaQuery.sizeOf(context).height * (phone ? 0.94 : 0.88);
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SizedBox(
          height: height,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(phone ? 16 : 24, 4, phone ? 16 : 24, 24),
            child: LiveClassScheduleForm(existing: existing),
          ),
        ),
      );
    },
  );
}

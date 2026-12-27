import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../theme/coach_layout.dart';
import '../../widgets.dart';

class CoachingAssignmentFormPage extends ConsumerStatefulWidget {
  const CoachingAssignmentFormPage({super.key});

  @override
  ConsumerState<CoachingAssignmentFormPage> createState() => _CoachingAssignmentFormPageState();
}

class _CoachingAssignmentFormPageState extends ConsumerState<CoachingAssignmentFormPage> {
  final instructions = TextEditingController();
  final maxMarks = TextEditingController(text: '50');
  List<Map<String, dynamic>> courses = [];
  List<Map<String, dynamic>> subjects = [];
  List<Map<String, dynamic>> chapters = [];
  List<Map<String, dynamic>> teachers = [];
  String? courseId;
  String? subjectId;
  String? chapterId;
  String? teacherId;
  DateTime? dueAt;
  String? pickedPdfName;
  List<int>? pickedPdfBytes;
  String? pickedThumbnailName;
  List<int>? pickedThumbnailBytes;
  bool loading = true;
  bool saving = false;
  String? error;

  bool get admin => isAdmin(ref.read(sessionProvider).role);

  List<Map<String, dynamic>> get subjectsForCourse {
    if (courseId == null || courseId!.isEmpty) return const [];
    return subjects.where((subject) => subject['courseId']?.toString() == courseId).toList();
  }

  List<Map<String, dynamic>> get chaptersForSubject {
    if (subjectId == null || subjectId!.isEmpty) return const [];
    return chapters.where((chapter) => chapter['subjectId']?.toString() == subjectId).toList();
  }

  String _subjectLabel(Map<String, dynamic> subject) {
    return (subject['title'] ?? subject['subjectName'] ?? subject['name'] ?? 'Subject').toString();
  }

  String _courseLabel(Map<String, dynamic> course) {
    final title = (course['title'] ?? 'Course').toString();
    final subject = course['catalogSubjectTitle']?.toString();
    if (subject == null || subject.isEmpty) return title;
    return '$title · $subject';
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    instructions.dispose();
    maxMarks.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final api = ref.read(apiProvider);
      final options = await api.liveClassScheduleOptions();
      if (!mounted) return;
      setState(() {
        courses = [
          for (final item in options['courses'] as List? ?? [])
            if (item is Map) Map<String, dynamic>.from(item),
        ];
        subjects = [
          for (final item in options['subjects'] as List? ?? [])
            if (item is Map) Map<String, dynamic>.from(item),
        ];
        chapters = [
          for (final item in options['chapters'] as List? ?? [])
            if (item is Map) Map<String, dynamic>.from(item),
        ];
        teachers = [
          for (final item in options['teachers'] as List? ?? [])
            if (item is Map) Map<String, dynamic>.from(item),
        ];
        if (!admin) {
          teacherId = options['teacherId']?.toString() ?? ref.read(sessionProvider).userId;
        }
        loading = false;
      });
      _syncCourseAndTeacher();
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        loading = false;
      });
    }
  }

  void _syncCourseAndTeacher() {
    setState(() {
      if (courseId != null && !courses.any((course) => course['id']?.toString() == courseId)) {
        courseId = courses.length == 1 ? courses.first['id']?.toString() : null;
      }
      final matchingSubjects = subjectsForCourse;
      if (subjectId != null && !matchingSubjects.any((subject) => subject['id']?.toString() == subjectId)) {
        subjectId = matchingSubjects.length == 1 ? matchingSubjects.first['id']?.toString() : null;
      }
      final matchingChapters = chaptersForSubject;
      if (chapterId == null || chapterId!.isEmpty || !matchingChapters.any((chapter) => chapter['id']?.toString() == chapterId)) {
        chapterId = matchingChapters.isEmpty ? null : matchingChapters.first['id']?.toString();
      }
      if (admin && (teacherId == null || teacherId!.isEmpty) && teachers.isNotEmpty) {
        teacherId = teachers.first['id']?.toString();
      }
    });
  }

  Future<void> pickDue() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: dueAt ?? now.add(const Duration(days: 3)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    setState(() => dueAt = DateTime(date.year, date.month, date.day, 23, 59));
  }

  Future<void> pickPdf() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
      withData: true,
    );
    if (picked == null || picked.files.isEmpty || !mounted) return;
    final file = picked.files.single;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) {
      showMessage(context, 'Could not read the PDF. Try again.');
      return;
    }
    setState(() {
      pickedPdfName = file.name;
      pickedPdfBytes = bytes;
    });
  }

  Future<void> pickThumbnail() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'gif'],
      withData: true,
    );
    if (picked == null || picked.files.isEmpty || !mounted) return;
    final file = picked.files.single;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) {
      showMessage(context, 'Could not read the thumbnail. Try again.');
      return;
    }
    if (bytes.length > 5 * 1024 * 1024) {
      showMessage(context, 'Thumbnail must be 5 MB or smaller');
      return;
    }
    setState(() {
      pickedThumbnailName = file.name;
      pickedThumbnailBytes = bytes;
    });
  }

  String _chapterTitle() {
    for (final chapter in chaptersForSubject) {
      if (chapter['id']?.toString() == chapterId) {
        return chapter['title']?.toString().trim() ?? '';
      }
    }
    return '';
  }

  Future<void> save() async {
    if (courseId == null || courseId!.isEmpty) {
      showMessage(context, 'Choose a course');
      return;
    }
    if (subjectId == null || subjectId!.isEmpty) {
      showMessage(context, 'Choose a subject');
      return;
    }
    if (chapterId == null || chapterId!.isEmpty || _chapterTitle().isEmpty) {
      showMessage(context, 'Choose a chapter title');
      return;
    }
    if (dueAt == null) {
      showMessage(context, 'Select submission last date');
      return;
    }
    if (pickedPdfBytes == null || pickedPdfBytes!.isEmpty) {
      showMessage(context, 'Attach the assignment question PDF');
      return;
    }
    if (admin && (teacherId == null || teacherId!.isEmpty)) {
      showMessage(context, 'Choose a teacher');
      return;
    }
    setState(() => saving = true);
    try {
      final created = await ref.read(apiProvider).createCoachingAssignmentWithQuestionPdf(
            fields: {
              'title': _chapterTitle(),
              'instructions': instructions.text.trim(),
              'courseId': courseId,
              'subjectId': subjectId,
              'chapterId': chapterId,
              if (teacherId != null) 'teacherId': teacherId,
              'maxMarks': int.tryParse(maxMarks.text.trim()) ?? 50,
              'dueAt': dueAt!.toUtc().toIso8601String(),
            },
            pdfBytes: pickedPdfBytes!,
            pdfFileName: pickedPdfName ?? 'assignment.pdf',
            thumbnailBytes: pickedThumbnailBytes,
            thumbnailFileName: pickedThumbnailName,
          );
      if (!mounted) return;
      context.go('/coaching/assignments/${created['id']}');
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = CoachLayout.isPhone(context);
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      bottomNavigationBar: phone && !loading
          ? Material(
              color: Colors.white,
              elevation: 8,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: _publishButton(),
                ),
              ),
            )
          : null,
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 980;
                final pairFields = constraints.maxWidth >= 640;
                return Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: wide ? 1120 : 760),
                    child: ListView(
                      padding: CoachLayout.pagePadding(context, bottom: phone ? 20 : 28),
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: IconButton(
                            tooltip: 'Back',
                            onPressed: () {
                              if (context.canPop()) {
                                context.pop();
                              } else {
                                context.go('/coaching/assignments');
                              }
                            },
                            icon: const Icon(Icons.arrow_back),
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: const Color(0xFF0F172A),
                              side: const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (error != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(error!, style: const TextStyle(color: Color(0xFFB91C1C))),
                          ),
                        Text(
                          'Choose the course, subject, and chapter title, then attach the question PDF.',
                          style: TextStyle(
                            fontSize: phone ? 14 : 15,
                            color: const Color(0xFF475569),
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (wide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 6, child: _detailsCard(pairFields: true, phone: false)),
                              const SizedBox(width: 20),
                              Expanded(flex: 5, child: _filesCard(phone: false, showPublish: true)),
                            ],
                          )
                        else ...[
                          _detailsCard(pairFields: pairFields, phone: phone),
                          const SizedBox(height: 16),
                          _filesCard(phone: phone, showPublish: !phone),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _detailsCard({required bool pairFields, required bool phone}) {
    final courseField = courses.isEmpty
        ? Text(admin ? 'Create a course before assigning work.' : 'No courses are assigned to you yet.')
        : _dropdownField(
            label: 'Select Course',
            fieldKey: 'course-$courseId',
            value: courses.any((course) => course['id']?.toString() == courseId) ? courseId : null,
            items: [
              for (final course in courses)
                DropdownMenuItem(
                  value: course['id']?.toString(),
                  child: Text(_courseLabel(course), overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (value) {
              setState(() {
                courseId = value;
                subjectId = null;
                chapterId = null;
              });
              _syncCourseAndTeacher();
            },
          );
    final subjectField = courseId == null
        ? const Text('Choose a course to see its subjects.')
        : subjectsForCourse.isEmpty
            ? Text(admin ? 'Add a subject under this course first.' : 'No subjects are available for this course.')
            : _dropdownField(
                label: 'Select Subject',
                fieldKey: 'subject-$courseId-$subjectId',
                value: subjectsForCourse.any((subject) => subject['id']?.toString() == subjectId) ? subjectId : null,
                items: [
                  for (final subject in subjectsForCourse)
                    DropdownMenuItem(
                      value: subject['id']?.toString(),
                      child: Text(_subjectLabel(subject), overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) {
                  setState(() {
                    subjectId = value;
                    chapterId = null;
                  });
                  _syncCourseAndTeacher();
                },
              );
    final chapterField = subjectId == null
        ? const Text('Choose a subject to see its chapter titles.')
        : chaptersForSubject.isEmpty
            ? const Text('Add a chapter under this subject first.')
            : _dropdownField(
                label: 'Chapter title',
                fieldKey: 'chapter-$subjectId-$chapterId',
                value: chaptersForSubject.any((chapter) => chapter['id']?.toString() == chapterId) ? chapterId : null,
                items: [
                  for (final chapter in chaptersForSubject)
                    DropdownMenuItem(
                      value: chapter['id']?.toString(),
                      child: Text(chapter['title']?.toString() ?? 'Chapter', overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) => setState(() => chapterId = value),
              );

    return _sectionCard(
      title: 'Assignment details',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (pairFields)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: courseField),
                const SizedBox(width: 12),
                Expanded(child: subjectField),
              ],
            )
          else ...[
            courseField,
            const SizedBox(height: 16),
            subjectField,
          ],
          const SizedBox(height: 16),
          chapterField,
          if (admin) ...[
            const SizedBox(height: 16),
            if (teachers.isEmpty)
              const Text('Add a teacher before creating this assignment.')
            else
              _dropdownField(
                label: 'Teacher',
                fieldKey: 'teacher-$teacherId',
                value: teachers.any((teacher) => teacher['id']?.toString() == teacherId) ? teacherId : null,
                items: [
                  for (final teacher in teachers)
                    DropdownMenuItem(
                      value: teacher['id']?.toString(),
                      child: Text(
                        (teacher['fullName'] ?? teacher['name'] ?? teacher['email'] ?? 'Teacher').toString(),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) => setState(() => teacherId = value),
              ),
          ],
          const SizedBox(height: 16),
          _fieldLabel('Assignment Description / Instructions'),
          TextField(
            controller: instructions,
            minLines: phone ? 3 : 5,
            maxLines: 8,
            decoration: const InputDecoration(
              hintText: 'Enter assignment instructions…',
              filled: true,
              border: OutlineInputBorder(),
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 16),
          if (pairFields)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _dueDateField()),
                const SizedBox(width: 12),
                Expanded(child: _marksField()),
              ],
            )
          else ...[
            _dueDateField(),
            const SizedBox(height: 16),
            _marksField(),
          ],
        ],
      ),
    );
  }

  Widget _filesCard({required bool phone, required bool showPublish}) {
    return _sectionCard(
      title: 'Question file and thumbnail',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _fieldLabel('Attach Assignment PDF'),
          _pdfDropZone(phone: phone),
          const SizedBox(height: 16),
          _fieldLabel('Thumbnail image'),
          _thumbnailPicker(phone: phone),
          if (showPublish) ...[
            const SizedBox(height: 20),
            _publishButton(),
          ],
        ],
      ),
    );
  }

  Widget _sectionCard({required String title, required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _dropdownField({
    required String label,
    required String fieldKey,
    required String? value,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _fieldLabel(label),
        DropdownButtonFormField<String>(
          key: ValueKey(fieldKey),
          initialValue: value,
          isExpanded: true,
          decoration: const InputDecoration(filled: true, border: OutlineInputBorder()),
          items: items,
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _dueDateField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _fieldLabel('Submission Last Date'),
        InkWell(
          onTap: pickDue,
          borderRadius: BorderRadius.circular(8),
          child: InputDecorator(
            decoration: const InputDecoration(
              filled: true,
              border: OutlineInputBorder(),
              suffixIcon: Icon(Icons.keyboard_arrow_down),
              prefixIcon: Icon(Icons.calendar_today_outlined),
            ),
            child: Text(
              dueAt == null ? 'Select due date' : formatDayLabel(dueAt!.toIso8601String()),
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: dueAt == null ? const Color(0xFF94A3B8) : const Color(0xFF0F172A)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _marksField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _fieldLabel('Maximum Marks'),
        TextField(
          controller: maxMarks,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(filled: true, border: OutlineInputBorder()),
        ),
      ],
    );
  }

  Widget _publishButton() {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF0F172A),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        onPressed: saving ? null : save,
        child: Text(saving ? 'Publishing…' : 'Publish Assignment'),
      ),
    );
  }

  Widget _fieldLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
      );

  Widget _thumbnailPicker({required bool phone}) {
    final hasImage = pickedThumbnailBytes != null && pickedThumbnailBytes!.isNotEmpty;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(phone ? 12 : 16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFCBD5E1), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasImage)
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.memory(
                Uint8List.fromList(pickedThumbnailBytes!),
                width: double.infinity,
                height: phone ? 140 : 180,
                fit: BoxFit.cover,
              ),
            )
          else
            const Row(
              children: [
                Icon(Icons.image_outlined, color: Color(0xFF94A3B8)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Choose a thumbnail image for this assignment',
                    style: TextStyle(color: Color(0xFF64748B)),
                  ),
                ),
              ],
            ),
          if (hasImage) ...[
            const SizedBox(height: 10),
            Text(
              pickedThumbnailName ?? 'Thumbnail',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: phone ? double.infinity : null,
            child: OutlinedButton.icon(
              onPressed: pickThumbnail,
              icon: const Icon(Icons.image_outlined),
              label: Text(hasImage ? 'Change thumbnail' : 'Choose thumbnail'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pdfDropZone({required bool phone}) {
    final hasFile = pickedPdfName != null;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: phone ? 14 : 20, vertical: phone ? 18 : 24),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFCBD5E1), width: 1.2),
      ),
      child: Column(
        children: [
          Icon(Icons.picture_as_pdf_outlined, size: phone ? 32 : 40, color: hasFile ? const Color(0xFFDC2626) : const Color(0xFF94A3B8)),
          const SizedBox(height: 10),
          Text(
            hasFile ? pickedPdfName! : 'Upload PDF',
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: hasFile ? const Color(0xFF0F172A) : const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Choose PDF question paper or document',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: phone ? double.infinity : null,
            child: OutlinedButton.icon(
              onPressed: pickPdf,
              icon: const Icon(Icons.upload_file_outlined),
              label: const Text('Select PDF'),
            ),
          ),
        ],
      ),
    );
  }
}
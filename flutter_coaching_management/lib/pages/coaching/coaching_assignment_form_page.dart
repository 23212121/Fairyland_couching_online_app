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
  final title = TextEditingController();
  final instructions = TextEditingController();
  final maxMarks = TextEditingController(text: '50');
  List<Map<String, dynamic>> batches = [];
  List<Map<String, dynamic>> teachers = [];
  String? batchId;
  String? subjectId;
  String? teacherId;
  DateTime? dueAt;
  String? pickedPdfName;
  List<int>? pickedPdfBytes;
  bool loading = true;
  bool saving = false;
  String? error;

  bool get admin => isAdmin(ref.read(sessionProvider).role);

  Map<String, dynamic>? get selectedBatch {
    for (final batch in batches) {
      if (batch['id']?.toString() == batchId) return batch;
    }
    return null;
  }

  List<Map<String, dynamic>> get subjects {
    final raw = selectedBatch?['subjects'] as List? ?? [];
    return raw.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    title.dispose();
    instructions.dispose();
    maxMarks.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final api = ref.read(apiProvider);
      final batchRows = await api.myClassCatalogBatches();
      var teacherRows = <Map<String, dynamic>>[];
      if (admin) {
        try {
          teacherRows = await api.classCatalogTeachers();
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        batches = batchRows;
        teachers = teacherRows;
        batchId = batchRows.isEmpty ? null : batchRows.first['id']?.toString();
        loading = false;
      });
      _syncSubjectAndTeacher();
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        loading = false;
      });
    }
  }

  void _syncSubjectAndTeacher() {
    final subjectRows = subjects;
    setState(() {
      subjectId = subjectRows.isEmpty ? null : (subjectRows.first['subjectId'] ?? subjectRows.first['id'])?.toString();
      if (admin) {
        teacherId = _teacherForSubject() ?? (teachers.isEmpty ? null : teachers.first['id']?.toString());
      }
    });
  }

  String? _teacherForSubject() {
    for (final subject in subjects) {
      final id = (subject['subjectId'] ?? subject['id'])?.toString();
      if (id == subjectId) return subject['teacherId']?.toString();
    }
    return null;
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

  Future<void> save() async {
    final batch = selectedBatch;
    if (title.text.trim().isEmpty || batch == null) {
      showMessage(context, 'Add a title and choose a batch');
      return;
    }
    if (subjectId == null || subjectId!.isEmpty) {
      showMessage(context, 'Choose a subject');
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
              'title': title.text.trim(),
              'instructions': instructions.text.trim(),
              'classId': batch['classId'],
              'sectionId': batch['id'],
              'subjectId': subjectId,
              if (teacherId != null) 'teacherId': teacherId,
              'maxMarks': int.tryParse(maxMarks.text.trim()) ?? 50,
              'dueAt': dueAt!.toUtc().toIso8601String(),
            },
            pdfBytes: pickedPdfBytes!,
            pdfFileName: pickedPdfName ?? 'assignment.pdf',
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
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Create Assignment'),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF0F172A),
        elevation: 0,
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListView(
                  padding: CoachLayout.pagePadding(context),
                  children: [
                    if (error != null) Text(error!, style: const TextStyle(color: Color(0xFFB91C1C))),
                    const Text(
                      'Create Assignment',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                    ),
                    const SizedBox(height: 20),
                    _fieldLabel('Assignment Title'),
                    TextField(
                      controller: title,
                      decoration: const InputDecoration(
                        hintText: 'Enter assignment title',
                        filled: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (batches.isEmpty)
                      const Text('Create a batch before assigning work.')
                    else ...[
                      _fieldLabel('Select Batch'),
                      DropdownButtonFormField<String>(
                        key: ValueKey('batch-$batchId'),
                        initialValue: batches.any((batch) => batch['id']?.toString() == batchId) ? batchId : null,
                        decoration: const InputDecoration(filled: true, border: OutlineInputBorder()),
                        items: [
                          for (final batch in batches)
                            DropdownMenuItem(
                              value: batch['id']?.toString(),
                              child: Text((batch['displayName'] ?? batch['name'] ?? 'Batch').toString()),
                            ),
                        ],
                        onChanged: (value) {
                          setState(() => batchId = value);
                          _syncSubjectAndTeacher();
                        },
                      ),
                    ],
                    const SizedBox(height: 16),
                    if (subjects.isEmpty)
                      const Text('This batch has no subjects yet.')
                    else ...[
                      _fieldLabel('Select Subject'),
                      DropdownButtonFormField<String>(
                        key: ValueKey('subject-$batchId-$subjectId'),
                        initialValue: subjects.any((subject) => (subject['subjectId'] ?? subject['id'])?.toString() == subjectId)
                            ? subjectId
                            : null,
                        decoration: const InputDecoration(filled: true, border: OutlineInputBorder()),
                        items: [
                          for (final subject in subjects)
                            DropdownMenuItem(
                              value: (subject['subjectId'] ?? subject['id'])?.toString(),
                              child: Text((subject['subjectName'] ?? subject['name'] ?? 'Subject').toString()),
                            ),
                        ],
                        onChanged: (value) {
                          setState(() {
                            subjectId = value;
                            if (admin) teacherId = _teacherForSubject() ?? teacherId;
                          });
                        },
                      ),
                    ],
                    if (admin) ...[
                      const SizedBox(height: 16),
                      if (teachers.isEmpty)
                        const Text('Add a teacher before creating this assignment.')
                      else ...[
                        _fieldLabel('Teacher'),
                        DropdownButtonFormField<String>(
                          key: ValueKey('teacher-$teacherId'),
                          initialValue: teachers.any((teacher) => teacher['id']?.toString() == teacherId) ? teacherId : null,
                          decoration: const InputDecoration(filled: true, border: OutlineInputBorder()),
                          items: [
                            for (final teacher in teachers)
                              DropdownMenuItem(
                                value: teacher['id']?.toString(),
                                child: Text((teacher['fullName'] ?? teacher['name'] ?? teacher['email'] ?? 'Teacher').toString()),
                              ),
                          ],
                          onChanged: (value) => setState(() => teacherId = value),
                        ),
                      ],
                    ],
                    const SizedBox(height: 16),
                    _fieldLabel('Assignment Description / Instructions'),
                    TextField(
                      controller: instructions,
                      minLines: 4,
                      maxLines: 8,
                      decoration: const InputDecoration(
                        hintText: 'Enter assignment instructions…',
                        filled: true,
                        border: OutlineInputBorder(),
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _fieldLabel('Attach Assignment PDF'),
                    _pdfDropZone(),
                    const SizedBox(height: 16),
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
                          style: TextStyle(color: dueAt == null ? const Color(0xFF94A3B8) : const Color(0xFF0F172A)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _fieldLabel('Maximum Marks'),
                    TextField(
                      controller: maxMarks,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(filled: true, border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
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
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _fieldLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
      );

  Widget _pdfDropZone() {
    final hasFile = pickedPdfName != null;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFCBD5E1), width: 1.2),
      ),
      child: Column(
        children: [
          Icon(Icons.picture_as_pdf_outlined, size: 40, color: hasFile ? const Color(0xFFDC2626) : const Color(0xFF94A3B8)),
          const SizedBox(height: 12),
          Text(
            hasFile ? pickedPdfName! : 'Upload PDF',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: hasFile ? const Color(0xFF0F172A) : const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Choose PDF question paper or document',
            style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: pickPdf,
            icon: const Icon(Icons.upload_file_outlined),
            label: const Text('Select PDF'),
          ),
        ],
      ),
    );
  }
}
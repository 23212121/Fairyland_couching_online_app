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
  final title = TextEditingController();
  final instructions = TextEditingController();
  final maxMarks = TextEditingController(text: '50');
  List<Map<String, dynamic>> batches = [];
  List<Map<String, dynamic>> assignedSubjects = [];
  List<Map<String, dynamic>> teachers = [];
  String? batchId;
  String? subjectId;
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

  Map<String, dynamic>? get selectedBatch {
    for (final batch in batches) {
      if (batch['id']?.toString() == batchId) return batch;
    }
    return null;
  }

  List<Map<String, dynamic>> get subjects => assignedSubjects;

  List<Map<String, dynamic>> get batchesForSubject {
    if (subjectId == null || subjectId!.isEmpty) return batches;
    final teacherUserId = ref.read(sessionProvider).userId;
    return batches.where((batch) {
      final raw = batch['subjects'] as List? ?? [];
      for (final item in raw) {
        if (item is! Map) continue;
        final id = (item['subjectId'] ?? item['id'])?.toString();
        if (id != subjectId) continue;
        if (admin) return true;
        final assignedTeacher = item['teacherId']?.toString();
        if (assignedTeacher == null || assignedTeacher.isEmpty || assignedTeacher == teacherUserId) {
          return true;
        }
      }
      return false;
    }).toList();
  }

  String _subjectLabel(Map<String, dynamic> subject) {
    final name = (subject['subjectName'] ?? subject['name'] ?? 'Subject').toString();
    final className = subject['className']?.toString();
    if (className == null || className.isEmpty) return name;
    return '$name · $className';
  }

  String _batchLabel(Map<String, dynamic> batch) {
    final display = batch['displayName']?.toString().trim() ?? '';
    final name = (batch['name'] ?? 'Batch').toString();
    final className = batch['className']?.toString().trim() ?? '';
    final batchName = display.isNotEmpty ? display : name;
    if (className.isEmpty || batchName.contains(className)) return batchName;
    return '$className · $batchName';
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
      var subjectRows = <Map<String, dynamic>>[];
      try {
        subjectRows = await api.classCatalogAllSubjects();
      } catch (_) {}
      var teacherRows = <Map<String, dynamic>>[];
      if (admin) {
        try {
          teacherRows = await api.classCatalogTeachers();
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        batches = batchRows;
        assignedSubjects = subjectRows;
        teachers = teacherRows;
        subjectId = subjectRows.isEmpty ? null : (subjectRows.first['id'] ?? subjectRows.first['subjectId'])?.toString();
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
    final matchingBatches = batchesForSubject;
    setState(() {
      if (matchingBatches.isEmpty) {
        batchId = null;
      } else if (!matchingBatches.any((batch) => batch['id']?.toString() == batchId)) {
        batchId = matchingBatches.first['id']?.toString();
      }
      if (admin) {
        teacherId = _teacherForSubject() ?? (teachers.isEmpty ? null : teachers.first['id']?.toString());
      }
    });
  }

  String? _teacherForSubject() {
    for (final batch in batchesForSubject) {
      final raw = batch['subjects'] as List? ?? [];
      for (final item in raw) {
        if (item is! Map) continue;
        final id = (item['subjectId'] ?? item['id'])?.toString();
        if (id == subjectId) return item['teacherId']?.toString();
      }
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
    Map<String, dynamic>? selectedSubject;
    for (final subject in subjects) {
      if ((subject['id'] ?? subject['subjectId'])?.toString() == subjectId) {
        selectedSubject = subject;
        break;
      }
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
              'classId': selectedSubject?['classId'] ?? batch['classId'],
              'sectionId': batch['id'],
              'subjectId': subjectId,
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
                          'Choose the subject and batch, then attach the question PDF.',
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
    final subjectField = subjects.isEmpty
        ? Text(admin ? 'Add a subject before creating this assignment.' : 'No subjects are assigned to you yet.')
        : _dropdownField(
            label: 'Select Subject',
            fieldKey: 'subject-$subjectId',
            value: subjects.any((subject) => (subject['id'] ?? subject['subjectId'])?.toString() == subjectId) ? subjectId : null,
            items: [
              for (final subject in subjects)
                DropdownMenuItem(
                  value: (subject['id'] ?? subject['subjectId'])?.toString(),
                  child: Text(_subjectLabel(subject), overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (value) {
              setState(() => subjectId = value);
              _syncSubjectAndTeacher();
            },
          );
    final batchField = batches.isEmpty
        ? const Text('Create a batch before assigning work.')
        : batchesForSubject.isEmpty
            ? const Text('No batch is available for this subject.')
            : _dropdownField(
                label: 'Select Batch',
                fieldKey: 'batch-$subjectId-$batchId',
                value: batchesForSubject.any((batch) => batch['id']?.toString() == batchId) ? batchId : null,
                items: [
                  for (final batch in batchesForSubject)
                    DropdownMenuItem(
                      value: batch['id']?.toString(),
                      child: Text(_batchLabel(batch), overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) => setState(() => batchId = value),
              );

    return _sectionCard(
      title: 'Assignment details',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _fieldLabel('Assignment Title'),
          TextField(
            controller: title,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              hintText: 'Enter assignment title',
              filled: true,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          if (pairFields && subjects.isNotEmpty && batchesForSubject.isNotEmpty)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: subjectField),
                const SizedBox(width: 12),
                Expanded(child: batchField),
              ],
            )
          else ...[
            subjectField,
            const SizedBox(height: 16),
            batchField,
          ],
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
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../theme/coach_layout.dart';
import '../../widgets.dart';

class CoachingAssignmentDetailPage extends ConsumerStatefulWidget {
  const CoachingAssignmentDetailPage({super.key, required this.id, this.studentUserId});

  final String id;
  final String? studentUserId;

  @override
  ConsumerState<CoachingAssignmentDetailPage> createState() => _CoachingAssignmentDetailPageState();
}

class _CoachingAssignmentDetailPageState extends ConsumerState<CoachingAssignmentDetailPage> {
  Map<String, dynamic>? assignment;
  List<Map<String, dynamic>> submissions = [];
  final marks = TextEditingController();
  final feedback = TextEditingController();
  String? selectedStudentId;
  String? answerPdfName;
  List<int>? answerPdfBytes;
  bool loading = true;
  bool saving = false;
  String? error;

  bool get staff {
    final role = ref.read(sessionProvider).role;
    return isAdmin(role) || role == 'TEACHER';
  }

  @override
  void initState() {
    super.initState();
    selectedStudentId = widget.studentUserId;
    load();
  }

  @override
  void dispose() {
    marks.dispose();
    feedback.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = assignment == null;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      final row = await api.coachingAssignment(widget.id);
      var submissionRows = <Map<String, dynamic>>[];
      if (staff) {
        submissionRows = await api.coachingAssignmentSubmissions(assignmentId: widget.id);
      }
      if (!mounted) return;
      setState(() {
        assignment = row;
        submissions = submissionRows;
        loading = false;
      });
      _fillGradeFields();
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        loading = false;
      });
    }
  }

  Map<String, dynamic>? get selectedSubmission {
    for (final row in submissions) {
      if (row['studentUserId']?.toString() == selectedStudentId) return row;
    }
    return submissions.cast<Map<String, dynamic>?>().firstWhere(
          (row) => row?['status'] == 'SUBMITTED',
          orElse: () => submissions.isEmpty ? null : submissions.first,
        );
  }

  void _fillGradeFields() {
    final row = selectedSubmission;
    if (row == null) return;
    selectedStudentId = row['studentUserId']?.toString();
    marks.text = row['marks']?.toString() ?? '';
    feedback.text = row['feedback']?.toString() ?? '';
  }

  Future<void> _openPdfUrl(String? url) async {
    if (url == null || url.isEmpty) {
      showMessage(context, 'PDF is not available yet');
      return;
    }
    final uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) showMessage(context, 'Could not open the PDF');
    }
  }

  Future<void> downloadQuestionPdf() async {
    try {
      final row = assignment;
      var url = row?['questionPdfUrl']?.toString();
      if (url == null || url.isEmpty) {
        final fresh = await ref.read(apiProvider).coachingAssignmentQuestionPdfUrl(widget.id);
        url = fresh['url']?.toString();
      }
      await _openPdfUrl(url);
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> downloadAnswerPdf({String? studentUserId}) async {
    try {
      final selected = selectedSubmission;
      var url = selected?['answerPdfUrl']?.toString();
      if (url == null || url.isEmpty) {
        final fresh = await ref.read(apiProvider).coachingAssignmentAnswerPdfUrl(
              widget.id,
              studentUserId: studentUserId ?? selectedStudentId,
            );
        url = fresh['url']?.toString();
      }
      await _openPdfUrl(url);
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> pickAnswerPdf() async {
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
      answerPdfName = file.name;
      answerPdfBytes = bytes;
    });
  }

  Future<void> submitAnswerPdf() async {
    if (answerPdfBytes == null || answerPdfBytes!.isEmpty) {
      showMessage(context, 'Upload your answer PDF first');
      return;
    }
    setState(() => saving = true);
    try {
      await ref.read(apiProvider).submitCoachingAssignmentPdf(
            assignmentId: widget.id,
            pdfBytes: answerPdfBytes!,
            pdfFileName: answerPdfName ?? 'answer.pdf',
          );
      if (!mounted) return;
      showMessage(context, 'Answer PDF submitted');
      setState(() {
        answerPdfBytes = null;
        answerPdfName = null;
      });
      await load();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> grade() async {
    final studentId = selectedStudentId;
    final value = int.tryParse(marks.text.trim());
    if (studentId == null || value == null) {
      showMessage(context, 'Choose a student and enter obtained marks');
      return;
    }
    setState(() => saving = true);
    try {
      await ref.read(apiProvider).gradeCoachingAssignment(widget.id, studentId, value, feedback.text.trim());
      if (!mounted) return;
      showMessage(context, 'Result published');
      await load();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final row = assignment;
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: coachingAlignedAppBar(
        context,
        AppBar(
          automaticallyImplyLeading: false,
          leading: coachingAppBarLeading(context),
          title: Text(staff ? 'Check Submission' : 'View & Submit Assignment'),
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF0F172A),
          elevation: 0,
        ),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : row == null
              ? Center(child: Text(error ?? 'Assignment not found'))
              : ListView(
                  padding: CoachLayout.pagePadding(context),
                  children: [
                    if (error != null) Text(error!, style: const TextStyle(color: Color(0xFFB91C1C))),
                    Text(
                      row['title']?.toString() ?? 'Assignment',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      [
                        row['courseTitle'],
                        row['subjectName'],
                        row['teacherName'],
                      ].where((item) => item != null && item.toString().isNotEmpty).join(' · '),
                      style: const TextStyle(color: Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 8),
                    Text('Submission last date: ${_due(row['dueAt'])} · Max ${row['maxMarks'] ?? 50} marks'),
                    const SizedBox(height: 16),
                    _questionMaterials(row),
                    const SizedBox(height: 16),
                    Card(
                      elevation: 0,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          (row['instructions']?.toString().trim().isNotEmpty ?? false)
                              ? row['instructions'].toString()
                              : 'No extra instructions.',
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (staff) ..._staffBody() else ..._studentBody(row),
                  ],
                ),
    );
  }

  Widget _questionMaterials(Map<String, dynamic> row) {
    final thumbnailUrl = row['thumbnailUrl']?.toString();
    final pdfName = row['questionPdfFileName']?.toString();
    final hasThumbnail = thumbnailUrl != null && thumbnailUrl.isNotEmpty;
    final hasPdf = pdfName != null && pdfName.isNotEmpty;
    if (!hasThumbnail && !hasPdf) {
      return const SizedBox.shrink();
    }
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasThumbnail) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  thumbnailUrl,
                  width: double.infinity,
                  height: 200,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    height: 120,
                    alignment: Alignment.center,
                    color: const Color(0xFFF1F5F9),
                    child: const Text('Thumbnail could not be loaded'),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (hasPdf)
              InkWell(
                onTap: downloadQuestionPdf,
                child: Row(
                  children: [
                    const Icon(Icons.picture_as_pdf_outlined, color: Color(0xFFDC2626)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        pdfName,
                        style: const TextStyle(
                          color: Color(0xFF1D4ED8),
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _studentBody(Map<String, dynamic> row) {
    final status = row['myStatus']?.toString() ?? 'PENDING';
    if (status == 'EVALUATED') {
      return [
        Text(
          'Marks: ${row['myMarks'] ?? '—'} / ${row['maxMarks'] ?? 50}',
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Color(0xFF15803D)),
        ),
        const SizedBox(height: 8),
        Text(
          row['myFeedback']?.toString().trim().isNotEmpty == true ? row['myFeedback'].toString() : 'No teacher feedback yet.',
        ),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: downloadQuestionPdf,
          icon: const Icon(Icons.download_outlined),
          label: const Text('Download Assignment PDF'),
        ),
        if (row['myAnswerPdfFileName'] != null) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => downloadAnswerPdf(),
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: Text('Your answer: ${row['myAnswerPdfFileName']}'),
          ),
        ],
      ];
    }

    return [
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: downloadQuestionPdf,
          icon: const Icon(Icons.download_outlined),
          label: const Text('Download Assignment PDF'),
        ),
      ),
      const SizedBox(height: 20),
      const Text('Upload Answer PDF', style: TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      if (status == 'SUBMITTED') ...[
        if (row['myAnswerPdfFileName'] != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.picture_as_pdf_outlined, color: Color(0xFFDC2626)),
            title: Text(row['myAnswerPdfFileName'].toString()),
            trailing: TextButton(onPressed: () => downloadAnswerPdf(), child: const Text('View')),
          ),
        const Text('Submitted. Your teacher will check your answer and publish the result.'),
      ] else ...[
        _answerUploadZone(),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: saving ? null : submitAnswerPdf,
            child: Text(saving ? 'Uploading…' : 'Submit Answer PDF'),
          ),
        ),
      ],
    ];
  }

  Widget _answerUploadZone() {
    final hasFile = answerPdfName != null;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFCBD5E1)),
      ),
      child: Column(
        children: [
          const Icon(Icons.upload_file_outlined, size: 36, color: Color(0xFF64748B)),
          const SizedBox(height: 8),
          Text(hasFile ? answerPdfName! : 'Upload your completed assignment PDF'),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: pickAnswerPdf, child: const Text('Select PDF')),
        ],
      ),
    );
  }

  List<Widget> _staffBody() {
    final selected = selectedSubmission;
    return [
      OutlinedButton.icon(
        onPressed: downloadQuestionPdf,
        icon: const Icon(Icons.download_outlined),
        label: const Text('Download question PDF'),
      ),
      const SizedBox(height: 16),
      Text(
        '${assignment?['assignedCount'] ?? 0} students · ${assignment?['needsReviewCount'] ?? 0} awaiting evaluation',
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 12),
      if (submissions.isEmpty)
        const Text('No students in this batch yet.')
      else
        for (final row in submissions)
          Card(
            elevation: 0,
            color: row['studentUserId']?.toString() == selectedStudentId ? const Color(0xFFEFF6FF) : Colors.white,
            child: ListTile(
              title: Text(row['studentName']?.toString() ?? 'Student'),
              subtitle: Text(_statusLabel(row['status']?.toString())),
              trailing: row['marks'] == null ? null : Text('${row['marks']}'),
              onTap: () {
                setState(() {
                  selectedStudentId = row['studentUserId']?.toString();
                  marks.text = row['marks']?.toString() ?? '';
                  feedback.text = row['feedback']?.toString() ?? '';
                });
              },
            ),
          ),
      if (selected != null) ...[
        const SizedBox(height: 16),
        Text(selected['studentName']?.toString() ?? 'Student', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 12),
        if (selected['answerPdfFileName'] != null)
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => downloadAnswerPdf(studentUserId: selectedStudentId),
                  icon: const Icon(Icons.visibility_outlined),
                  label: Text('View ${selected['answerPdfFileName']}'),
                ),
              ),
            ],
          )
        else
          const Text('This student has not uploaded an answer PDF yet.'),
        if (selected['status'] == 'SUBMITTED' || selected['status'] == 'EVALUATED') ...[
          const SizedBox(height: 16),
          TextField(
            controller: marks,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: 'Obtained marks (max ${assignment?['maxMarks'] ?? 50})', filled: true),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: feedback,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(labelText: 'Feedback', filled: true, alignLabelWithHint: true),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: saving ? null : grade,
              child: Text(saving ? 'Publishing…' : 'Publish result'),
            ),
          ),
        ],
      ],
    ];
  }

  String _due(dynamic value) {
    if (value == null) return 'not set';
    return formatDayLabel(value);
  }

  String _statusLabel(String? status) {
    return switch (status) {
      'SUBMITTED' => 'Submitted',
      'EVALUATED' => 'Evaluated',
      _ => 'Pending',
    };
  }
}
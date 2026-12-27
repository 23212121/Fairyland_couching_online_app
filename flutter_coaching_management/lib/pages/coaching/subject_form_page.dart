import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../widgets.dart';

class SubjectFormPage extends ConsumerStatefulWidget {
  const SubjectFormPage({super.key, this.subjectId, this.courseId});

  final String? subjectId;
  final String? courseId;

  @override
  ConsumerState<SubjectFormPage> createState() => _SubjectFormPageState();
}

class _SubjectFormPageState extends ConsumerState<SubjectFormPage> {
  final name = TextEditingController();
  final code = TextEditingController();
  final description = TextEditingController();
  final displayOrder = TextEditingController();
  List<Map<String, dynamic>> courses = [];
  String? courseId;
  bool active = true;
  bool loading = true;
  bool saving = false;
  String? error;
  String? existingImageUrl;
  Uint8List? imageBytes;
  String? imageName;

  bool get editing => widget.subjectId != null && widget.subjectId!.isNotEmpty;

  @override
  void initState() {
    super.initState();
    courseId = widget.courseId;
    load();
  }

  @override
  void dispose() {
    name.dispose();
    code.dispose();
    description.dispose();
    displayOrder.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      final loadedCourses = await api.courses();
      Map<String, dynamic>? existing;
      if (editing) {
        existing = await api.managedCourseSubject(widget.subjectId!);
      }
      if (!mounted) return;
      setState(() {
        courses = loadedCourses;
        if (existing != null) {
          courseId = existing['courseId']?.toString();
          name.text = existing['title']?.toString() ?? '';
          code.text = existing['code']?.toString() ?? '';
          description.text = existing['description']?.toString() ?? '';
          displayOrder.text = existing['sortOrder']?.toString() ?? '';
          active = existing['active'] != false;
          existingImageUrl = existing['imageUrl']?.toString();
        } else if (courseId == null && courses.isNotEmpty) {
          courseId = courses.first['id']?.toString();
        }
        loading = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        loading = false;
      });
    }
  }

  Future<void> pickImage() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp'],
      withData: true,
    );
    final file = picked?.files.single;
    if (file == null) return;
    if (file.bytes == null) {
      if (mounted) showMessage(context, 'Could not read this image. Choose a PNG, JPG, or WEBP file.');
      return;
    }
    setState(() {
      imageBytes = file.bytes;
      imageName = file.name;
    });
  }

  Future<void> save() async {
    final admin = isAdmin(ref.read(sessionProvider).role);
    if (!admin) return;
    if (courseId == null || courseId!.isEmpty) {
      showMessage(context, 'Choose a course');
      return;
    }
    if (name.text.trim().isEmpty) {
      showMessage(context, 'Enter a subject name');
      return;
    }
    setState(() => saving = true);
    try {
      final api = ref.read(apiProvider);
      final body = <String, dynamic>{
        'title': name.text.trim(),
        'description': description.text.trim(),
        'code': code.text.trim(),
        'active': active,
        if (displayOrder.text.trim().isNotEmpty) 'sortOrder': int.tryParse(displayOrder.text.trim()),
      };
      final saved = editing
          ? await api.updateCatalogCourseSubject(widget.subjectId!, body)
          : await api.addCatalogCourseSubject(courseId!, body);
      final id = saved['id']?.toString() ?? widget.subjectId;
      if (id != null && imageBytes != null) {
        await api.uploadCatalogCourseSubjectImage(id, bytes: imageBytes!, filename: imageName ?? 'subject.png');
      }
      if (!mounted) return;
      showMessage(context, editing ? 'Subject updated' : 'Subject created');
      if (context.canPop()) {
        context.pop(true);
      } else {
        context.go('/coaching/manage-subjects');
      }
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = isAdmin(ref.watch(sessionProvider).role);
    final title = editing ? (admin ? 'Edit Subject' : 'Subject') : 'Create Subject';
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: fairylandAppBar(context, title: title),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: error!)
              : ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                        ),
                        if (admin)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFDBEAFE),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text('Admin', style: TextStyle(color: Color(0xFF1D4ED8), fontWeight: FontWeight.w700)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      editing ? 'Update this subject under its course.' : 'Add a new subject under an existing course.',
                      style: const TextStyle(color: Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 20),
                    AppDropdownField<String>(
                      label: 'Select Course',
                      isRequired: true,
                      value: courses.any((course) => course['id']?.toString() == courseId) ? courseId : null,
                      enabled: admin && !editing,
                      hint: const Text('Choose Course'),
                      items: [
                        for (final course in courses)
                          DropdownMenuItem(value: course['id']?.toString(), child: Text(course['title']?.toString() ?? 'Course')),
                      ],
                      onChanged: admin && !editing ? (value) => setState(() => courseId = value) : null,
                    ),
                    const AppFormFieldGap(),
                    AppTextField(
                      label: 'Subject Name',
                      hintText: 'Enter subject name',
                      controller: name,
                      isRequired: true,
                      enabled: admin,
                      prefixIconData: Icons.menu_book_outlined,
                    ),
                    const AppFormFieldGap(),
                    AppTextField(
                      label: 'Subject Code',
                      hintText: 'e.g. JAVA-CORE-01',
                      controller: code,
                      enabled: admin,
                      prefixIconData: Icons.tag_outlined,
                    ),
                    const AppFormFieldGap(),
                    AppTextField(
                      label: 'Subject Description',
                      hintText: 'Enter subject description',
                      controller: description,
                      enabled: admin,
                      maxLines: 4,
                      prefixIconData: Icons.notes_outlined,
                    ),
                    const AppFormFieldGap(),
                    const Text('Subject Thumbnail', style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: admin ? pickImage : null,
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          children: [
                            if (imageBytes != null)
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.memory(imageBytes!, height: 96, fit: BoxFit.cover),
                              )
                            else if (existingImageUrl != null && existingImageUrl!.isNotEmpty)
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.network(existingImageUrl!, height: 96, fit: BoxFit.cover),
                              )
                            else
                              const Icon(Icons.add_photo_alternate_outlined, size: 36, color: Color(0xFF64748B)),
                            const SizedBox(height: 8),
                            Text(
                              imageName ?? 'Upload Subject Image',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            const Text('PNG, JPG or WEBP', style: TextStyle(color: Color(0xFF64748B))),
                          ],
                        ),
                      ),
                    ),
                    const AppFormFieldGap(),
                    AppTextField(
                      label: 'Display Order',
                      hintText: 'e.g. 1',
                      controller: displayOrder,
                      enabled: admin,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      prefixIconData: Icons.format_list_numbered,
                    ),
                    const AppFormFieldGap(),
                    const Text('Subject Status', style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: _statusButton('Active', true, admin)),
                        const SizedBox(width: 12),
                        Expanded(child: _statusButton('Inactive', false, admin)),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: saving
                                ? null
                                : () {
                                    if (context.canPop()) {
                                      context.pop();
                                    } else {
                                      context.go('/coaching/manage-subjects');
                                    }
                                  },
                            child: const Text('Cancel'),
                          ),
                        ),
                        if (admin) ...[
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton(
                              onPressed: saving ? null : save,
                              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0F172A)),
                              child: Text(saving ? 'Saving…' : (editing ? 'Save Subject' : 'Create Subject')),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
    );
  }

  Widget _statusButton(String label, bool value, bool admin) {
    final selected = active == value;
    return OutlinedButton(
      onPressed: admin ? () => setState(() => active = value) : null,
      style: OutlinedButton.styleFrom(
        backgroundColor: selected ? const Color(0xFFEFF6FF) : Colors.white,
        foregroundColor: selected ? const Color(0xFF1D4ED8) : const Color(0xFF64748B),
        side: BorderSide(color: selected ? const Color(0xFF93C5FD) : const Color(0xFFE2E8F0)),
        padding: const EdgeInsets.symmetric(vertical: 14),
      ),
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
    );
  }
}

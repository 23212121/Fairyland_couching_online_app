import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api.dart';
import '../../widgets.dart';

const catalogValidityOptions = [30, 90, 180, 365, 400];

Future<void> showCreateCatalogSubjectDialog(BuildContext context, WidgetRef ref, {VoidCallback? onSaved}) async {
  final title = TextEditingController();
  final description = TextEditingController();
  final code = TextEditingController();
  final saved = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Create subject'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTextField(label: 'Subject name', controller: title, prefixIconData: Icons.menu_book_outlined),
            const AppFormFieldGap(),
            AppTextField(label: 'Description', controller: description, prefixIconData: Icons.notes_outlined),
            const AppFormFieldGap(),
            AppTextField(label: 'Code (optional)', controller: code, prefixIconData: Icons.tag_outlined),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Create')),
      ],
    ),
  );
  if (saved != true || title.text.trim().isEmpty) return;
  try {
    await ref.read(apiProvider).createCatalogSubject({
      'title': title.text.trim(),
      'description': description.text.trim(),
      'code': code.text.trim().isEmpty ? null : code.text.trim(),
      'published': true,
    });
    onSaved?.call();
    if (context.mounted) showMessage(context, 'Subject created');
  } catch (err) {
    if (context.mounted) showMessage(context, errorText(err));
  }
}

Future<Map<String, dynamic>?> showCreateCatalogCourseDialog(
  BuildContext context,
  WidgetRef ref, {
  required List<Map<String, dynamic>> subjects,
  String? subjectId,
}) async {
  if (subjects.isEmpty) {
    showMessage(context, 'Create a subject first');
    return null;
  }
  final title = TextEditingController();
  final description = TextEditingController();
  final price = TextEditingController(text: '499');
  final teacher = TextEditingController();
  final banner = TextEditingController();
  String selected = subjectId ?? subjects.first['id']?.toString() ?? '';
  int validity = 400;
  bool free = false;
  bool publish = true;
  final created = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setLocal) => AlertDialog(
        title: const Text('Create course'),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: selected,
                  decoration: const InputDecoration(labelText: 'Subject'),
                  items: [
                    for (final subject in subjects)
                      DropdownMenuItem(value: subject['id']?.toString(), child: Text(subject['title']?.toString() ?? 'Subject')),
                  ],
                  onChanged: (value) => setLocal(() => selected = value ?? selected),
                ),
                const AppFormFieldGap(),
                AppTextField(label: 'Course title', controller: title, prefixIconData: Icons.school_outlined),
                const AppFormFieldGap(),
                AppTextField(label: 'Description', controller: description, prefixIconData: Icons.notes_outlined, maxLines: 3),
                const AppFormFieldGap(),
                AppTextField(label: 'Teacher display name', controller: teacher, prefixIconData: Icons.person_outline),
                const AppFormFieldGap(),
                AppTextField(label: 'Banner image URL', controller: banner, prefixIconData: Icons.image_outlined),
                const AppFormFieldGap(),
                DropdownButtonFormField<int>(
                  value: validity,
                  decoration: const InputDecoration(labelText: 'Validity'),
                  items: [
                    for (final days in catalogValidityOptions) DropdownMenuItem(value: days, child: Text('$days days')),
                  ],
                  onChanged: (value) => setLocal(() => validity = value ?? validity),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Free course'),
                  value: free,
                  onChanged: (value) => setLocal(() => free = value),
                ),
                if (!free) AppTextField(label: 'Price (INR)', controller: price, prefixIconData: Icons.currency_rupee, keyboardType: TextInputType.number),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Publish now (admin only)'),
                  subtitle: const Text('Teacher courses wait for admin approval'),
                  value: publish,
                  onChanged: (value) => setLocal(() => publish = value),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Create course')),
        ],
      ),
    ),
  );
  if (created != true || title.text.trim().isEmpty) return null;
  try {
    final course = await ref.read(apiProvider).createCatalogCourse({
      'catalogSubjectId': selected,
      'title': title.text.trim(),
      'description': description.text.trim(),
      'priceInr': free ? 0 : num.tryParse(price.text.trim()) ?? 0,
      'validityDays': validity,
      'free': free,
      'bannerUrl': banner.text.trim().isEmpty ? null : banner.text.trim(),
      'teacherDisplayName': teacher.text.trim().isEmpty ? null : teacher.text.trim(),
      'publish': publish,
    });
    if (context.mounted) showMessage(context, course['approvalStatus'] == 'PENDING' ? 'Course submitted for admin approval' : 'Course created');
    return course;
  } catch (err) {
    if (context.mounted) showMessage(context, errorText(err));
    return null;
  }
}

Future<bool> showAddChapterDialog(BuildContext context, WidgetRef ref, String courseId) async {
  final title = TextEditingController();
  final description = TextEditingController();
  final saved = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Add chapter'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTextField(label: 'Chapter title', controller: title, prefixIconData: Icons.folder_outlined),
            const AppFormFieldGap(),
            AppTextField(label: 'Description', controller: description, prefixIconData: Icons.notes_outlined),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Add')),
      ],
    ),
  );
  if (saved != true || title.text.trim().isEmpty) return false;
  try {
    await ref.read(apiProvider).addCatalogChapter(courseId, title.text.trim(), description: description.text.trim());
    if (context.mounted) showMessage(context, 'Chapter added');
    return true;
  } catch (err) {
    if (context.mounted) showMessage(context, errorText(err));
    return false;
  }
}

Future<bool> showAddLessonDialog(
  BuildContext context,
  WidgetRef ref, {
  required String courseId,
  String? chapterId,
  List<Map<String, dynamic>> chapters = const [],
}) async {
  final title = TextEditingController();
  final description = TextEditingController();
  final url = TextEditingController();
  final thumb = TextEditingController();
  String source = 'YOUTUBE';
  String? selectedChapter = chapterId;
  bool preview = false;
  bool publish = true;
  PlatformFile? pickedVideo;
  PlatformFile? pickedThumbnail;
  Future<void> pickVideoFile(void Function(void Function()) setLocal) async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.video,
      withData: kIsWeb || defaultTargetPlatform == TargetPlatform.windows,
    );
    if (picked == null || picked.files.isEmpty) return;
    setLocal(() => pickedVideo = picked.files.first);
  }

  Future<void> pickThumbnailFile(void Function(void Function()) setLocal) async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: kIsWeb || defaultTargetPlatform == TargetPlatform.windows,
    );
    if (picked == null || picked.files.isEmpty) return;
    setLocal(() {
      pickedThumbnail = picked.files.first;
      thumb.clear();
    });
  }

  final saved = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setLocal) => AlertDialog(
        title: const Text('Add video'),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (chapters.isNotEmpty)
                  DropdownButtonFormField<String?>(
                    value: selectedChapter,
                    decoration: const InputDecoration(labelText: 'Chapter (optional)'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('No chapter')),
                      for (final chapter in chapters)
                        DropdownMenuItem(value: chapter['id']?.toString(), child: Text(chapter['title']?.toString() ?? 'Chapter')),
                    ],
                    onChanged: (value) => setLocal(() => selectedChapter = value),
                  ),
                const AppFormFieldGap(),
                AppTextField(label: 'Video title', controller: title, prefixIconData: Icons.play_circle_outline),
                const AppFormFieldGap(),
                AppTextField(label: 'Description', controller: description, prefixIconData: Icons.notes_outlined, maxLines: 2),
                const AppFormFieldGap(),
                DropdownButtonFormField<String>(
                  value: source,
                  decoration: const InputDecoration(labelText: 'Video source'),
                  items: const [
                    DropdownMenuItem(value: 'YOUTUBE', child: Text('YouTube')),
                    DropdownMenuItem(value: 'VIMEO', child: Text('Vimeo')),
                    DropdownMenuItem(value: 'LINK', child: Text('External link')),
                    DropdownMenuItem(value: 'UPLOAD', child: Text('Upload file')),
                  ],
                  onChanged: (value) => setLocal(() {
                    source = value ?? source;
                    if (source != 'UPLOAD') {
                      pickedVideo = null;
                      pickedThumbnail = null;
                    }
                  }),
                ),
                const AppFormFieldGap(),
                if (source != 'UPLOAD')
                  AppTextField(label: 'Video URL', controller: url, prefixIconData: Icons.link),
                if (source == 'UPLOAD') ...[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: () => pickVideoFile(setLocal),
                      icon: const Icon(Icons.video_file_outlined),
                      label: Text(pickedVideo == null ? 'Choose video' : pickedVideo!.name),
                    ),
                  ),
                  if (pickedVideo != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '${(pickedVideo!.size / (1024 * 1024)).toStringAsFixed(1)} MB',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                ],
                const AppFormFieldGap(),
                if (source == 'UPLOAD') ...[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Thumbnail (optional)', style: Theme.of(context).textTheme.labelLarge),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => pickThumbnailFile(setLocal),
                        icon: const Icon(Icons.image_outlined),
                        label: Text(pickedThumbnail == null ? 'Choose image' : 'Change image'),
                      ),
                      if (pickedThumbnail?.bytes != null) ...[
                        const SizedBox(width: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.memory(
                            Uint8List.fromList(pickedThumbnail!.bytes!),
                            width: 72,
                            height: 48,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (pickedThumbnail != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(pickedThumbnail!.name, style: Theme.of(context).textTheme.bodySmall),
                      ),
                    ),
                ] else
                  AppTextField(label: 'Thumbnail URL (optional)', controller: thumb, prefixIconData: Icons.image_outlined),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Free preview'),
                  value: preview,
                  onChanged: (value) => setLocal(() => preview = value),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Publish'),
                  value: publish,
                  onChanged: (value) => setLocal(() => publish = value),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save video')),
        ],
      ),
    ),
  );
  if (saved != true || title.text.trim().isEmpty) return false;
  try {
    final api = ref.read(apiProvider);
    if (source == 'UPLOAD') {
      final file = pickedVideo;
      final bytes = file?.bytes;
      if (file == null || bytes == null) {
        if (context.mounted) showMessage(context, 'Choose a video file using the button above');
        return false;
      }
      final thumbFile = pickedThumbnail;
      final thumbBytes = thumbFile?.bytes;
      if (thumbFile != null && thumbBytes == null) {
        if (context.mounted) showMessage(context, 'Could not read thumbnail — choose the image again');
        return false;
      }
      await api.uploadCatalogLesson(
        courseId,
        chapterId: selectedChapter,
        title: title.text.trim(),
        description: description.text.trim(),
        preview: preview,
        publish: publish,
        bytes: bytes,
        filename: file.name,
        thumbnailBytes: thumbBytes,
        thumbnailFilename: thumbFile?.name,
      );
    } else {
      await api.addCatalogLesson(courseId, {
        if (selectedChapter != null) 'chapterId': selectedChapter,
        'title': title.text.trim(),
        'description': description.text.trim(),
        'sourceType': source,
        'externalUrl': url.text.trim(),
        if (thumb.text.trim().isNotEmpty) 'thumbnailUrl': thumb.text.trim(),
        'preview': preview,
        'publish': publish,
      });
    }
    if (context.mounted) showMessage(context, 'Video added');
    return true;
  } catch (err) {
    if (context.mounted) showMessage(context, errorText(err));
    return false;
  }
}

Future<bool> showBulkLessonsDialog(
  BuildContext context,
  WidgetRef ref, {
  required String courseId,
  String? chapterId,
}) async {
  final rows = <_BulkRow>[_BulkRow()];
  final saved = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setLocal) => AlertDialog(
        title: const Text('Bulk add videos'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              children: [
                const Text('Paste YouTube, Vimeo or external links. Reorder, then publish together.'),
                const SizedBox(height: 12),
                for (var i = 0; i < rows.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Text('${i + 1}.'),
                        const SizedBox(width: 8),
                        Expanded(child: TextField(controller: rows[i].title, decoration: const InputDecoration(hintText: 'Video title'))),
                        const SizedBox(width: 8),
                        Expanded(flex: 2, child: TextField(controller: rows[i].url, decoration: const InputDecoration(hintText: 'https://youtube.com/...'))),
                        IconButton(
                          onPressed: rows.length == 1
                              ? null
                              : () => setLocal(() => rows.removeAt(i)),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setLocal(() => rows.add(_BulkRow())),
                    icon: const Icon(Icons.add),
                    label: const Text('Add another video'),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Publish videos')),
        ],
      ),
    ),
  );
  if (saved != true) return false;
  final lessons = <Map<String, dynamic>>[];
  for (var i = 0; i < rows.length; i++) {
    final title = rows[i].title.text.trim();
    final url = rows[i].url.text.trim();
    if (title.isEmpty || url.isEmpty) continue;
    lessons.add({
      if (chapterId != null) 'chapterId': chapterId,
      'title': title,
      'sourceType': url.contains('vimeo') ? 'VIMEO' : url.contains('youtu') ? 'YOUTUBE' : 'LINK',
      'externalUrl': url,
      'sequenceNo': i,
      'preview': false,
      'publish': true,
    });
  }
  if (lessons.isEmpty) return false;
  try {
    await ref.read(apiProvider).bulkCatalogLessons(courseId, lessons);
    if (context.mounted) showMessage(context, '${lessons.length} videos added');
    return true;
  } catch (err) {
    if (context.mounted) showMessage(context, errorText(err));
    return false;
  }
}

class _BulkRow {
  final title = TextEditingController();
  final url = TextEditingController();
}

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../platform_file.dart';
import '../downloads.dart';
import '../video_play.dart';
import '../format.dart';
import '../session.dart';
import '../widgets.dart';

const _fileTypes = ['pdf', 'jpg', 'jpeg', 'png', 'gif', 'webp', 'mp4', 'mov', 'webm', 'mkv', 'avi', 'm4v', 'mp3', 'wav', 'doc', 'docx', 'ppt', 'pptx', 'txt'];

class LibraryPage extends ConsumerStatefulWidget {
  const LibraryPage({super.key, required this.subjectId, this.folderId});

  final String subjectId;
  final String? folderId;

  @override
  ConsumerState<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends ConsumerState<LibraryPage> {
  Map<String, dynamic>? library;
  String? error;
  bool loading = true;
  bool busy = false;
  double uploadProgress = 0;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = library == null;
      error = null;
    });
    try {
      final loaded = await ref.read(apiProvider).library(widget.subjectId, folderId: widget.folderId);
      if (!mounted) return;
      setState(() {
        library = loaded;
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

  void openFolder(String? folderId) {
    final query = folderId == null ? '' : '?folderId=$folderId';
    context.push('/subject/${widget.subjectId}/files$query');
  }

  Future<void> createFolder() async {
    final name = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New folder'),
        content: AppTextField(label: 'Folder name', controller: name, prefixIconData: Icons.folder_outlined),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Create')),
        ],
      ),
    );
    if (saved != true || name.text.trim().isEmpty) return;
    setState(() => busy = true);
    try {
      await ref.read(apiProvider).createFolder(widget.subjectId, name.text.trim(), parentId: widget.folderId);
      await load();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> upload() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: _fileTypes,
      withData: kIsWeb,
    );
    final file = picked?.files.single;
    if (file == null) return;
    if (kIsWeb && file.bytes == null) return;
    if (!kIsWeb && localFilePath(file).isEmpty) return;
    final title = TextEditingController(text: file.name);
    if (!mounted) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Upload file'),
        content: AppTextField(label: 'Title', controller: title, prefixIconData: Icons.insert_drive_file_outlined),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Upload')),
        ],
      ),
    );
    if (saved != true) return;
    setState(() {
      busy = true;
      uploadProgress = 0;
    });
    try {
      await ref.read(apiProvider).uploadMaterial(
            widget.subjectId,
            title.text.trim().isEmpty ? file.name : title.text.trim(),
            localFilePath(file),
            folderId: widget.folderId,
            bytes: kIsWeb ? file.bytes : null,
            filename: file.name,
            onProgress: (sent, total) {
              if (!mounted || total <= 0) return;
              setState(() => uploadProgress = sent / total);
            },
          );
      await load();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          uploadProgress = 0;
        });
      }
    }
  }

  Future<void> removeFolder(Map<String, dynamic> folder) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete folder'),
        content: Text('Delete ${folder['name']}? It must be empty.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(apiProvider).deleteFolder(widget.subjectId, folder['id'].toString());
      await load();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> saveFile(Map<String, dynamic> file) async {
    if (_isVideo(file)) {
      await openMaterialVideo(context, ref, file);
      return;
    }
    try {
      final target = await DownloadLibrary.targetFile(file['fileName']?.toString() ?? 'file');
      await ref.read(apiProvider).download('/api/materials/${file['id']}/file', target.path);
      if (mounted) showMessage(context, 'Saved on this device');
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(sessionProvider).role;
    final canManage = isAdmin(role) || role == 'TEACHER';
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (error != null) return Scaffold(appBar: fairylandAppBar(context, title: 'Files and videos'), body: EmptyView(title: error!));
    final folders = (library?['folders'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final files = (library?['files'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final crumbs = (library?['breadcrumbs'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final locked = library?['locked'] == true;
    return Scaffold(
      appBar: fairylandAppBar(context, title: library?['name']?.toString() ?? 'Files and videos'),
      body: RefreshIndicator(
        onRefresh: load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton(onPressed: widget.folderId == null ? null : () => openFolder(null), child: const Text('Files')),
                for (final crumb in crumbs) ...[
                  const Text('/'),
                  TextButton(onPressed: () => openFolder(crumb['id'].toString()), child: Text(crumb['name']?.toString() ?? 'Folder')),
                ],
              ],
            ),
            if (locked)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text('Files open between the course start and end.'),
              ),
            if (canManage && !locked) ...[
              Row(
                children: [
                  TextButton.icon(onPressed: busy ? null : createFolder, icon: const Icon(Icons.create_new_folder_outlined), label: const Text('New folder')),
                  TextButton.icon(onPressed: busy ? null : upload, icon: const Icon(Icons.upload_file), label: const Text('Upload')),
                ],
              ),
              const Text('Videos, PDF, JPEG, and other course files.'),
              if (busy && uploadProgress >= 0) ...[
                const SizedBox(height: 8),
                LinearProgressIndicator(value: uploadProgress == 0 ? null : uploadProgress),
                const SizedBox(height: 4),
                Text(uploadProgressLabel(uploadProgress), style: Theme.of(context).textTheme.bodySmall),
              ],
            ],
            if (folders.isEmpty && files.isEmpty)
              const Padding(padding: EdgeInsets.only(top: 24), child: EmptyView(title: 'This folder is empty', detail: 'Create a folder or upload a video, PDF, or image.')),
            for (final folder in folders)
              ListTile(
                leading: const Icon(Icons.folder_outlined),
                title: Text(folder['name']?.toString() ?? 'Folder'),
                trailing: canManage
                    ? IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => removeFolder(folder))
                    : const Icon(Icons.chevron_right),
                onTap: () => openFolder(folder['id'].toString()),
              ),
            for (final file in files)
              _isVideo(file)
                  ? VideoRow(
                      name: (file['description']?.toString().isNotEmpty ?? false) ? file['description'].toString() : (file['title']?.toString() ?? 'Video'),
                      imageUrl: file['hasCover'] == true ? '${ref.watch(sessionProvider).apiBase}/api/materials/${file['id']}/image' : null,
                      headers: {if (ref.watch(sessionProvider).accessToken != null) 'Authorization': 'Bearer ${ref.watch(sessionProvider).accessToken}'},
                      onTap: locked ? null : () => saveFile(file),
                    )
                  : ListTile(
                      leading: Icon(_icon(file)),
                      title: Text(file['title']?.toString() ?? 'File'),
                      subtitle: Text(file['fileName']?.toString() ?? ''),
                      trailing: IconButton(icon: const Icon(Icons.download_outlined), onPressed: locked ? null : () => saveFile(file)),
                    ),
          ],
        ),
      ),
    );
  }

  bool _isVideo(Map<String, dynamic> file) {
    final type = file['contentType']?.toString() ?? '';
    final name = file['fileName']?.toString().toLowerCase() ?? '';
    return type.startsWith('video/') || name.endsWith('.mp4') || name.endsWith('.mov') || name.endsWith('.webm') || name.endsWith('.mkv');
  }

  IconData _icon(Map<String, dynamic> file) {
    final type = file['contentType']?.toString() ?? '';
    final name = file['fileName']?.toString().toLowerCase() ?? '';
    if (type.startsWith('video/') || name.endsWith('.mp4') || name.endsWith('.mov') || name.endsWith('.webm')) return Icons.movie_outlined;
    if (type.startsWith('image/') || name.endsWith('.jpg') || name.endsWith('.jpeg') || name.endsWith('.png')) return Icons.image_outlined;
    if (name.endsWith('.pdf') || type == 'application/pdf') return Icons.picture_as_pdf_outlined;
    return Icons.insert_drive_file_outlined;
  }
}

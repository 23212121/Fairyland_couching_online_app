import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../platform_file.dart';
import '../../session.dart';
import '../../widgets.dart';
import 'video_library_constants.dart';

const _imageTypes = ['jpg', 'jpeg', 'png', 'webp', 'gif'];

class VideoLibraryMenusPage extends ConsumerStatefulWidget {
  const VideoLibraryMenusPage({super.key});

  @override
  ConsumerState<VideoLibraryMenusPage> createState() => _VideoLibraryMenusPageState();
}

class _VideoLibraryMenusPageState extends ConsumerState<VideoLibraryMenusPage> {
  List<Map<String, dynamic>> classes = [];
  final Map<String, List<Map<String, dynamic>>> sections = {};
  final Map<String, List<Map<String, dynamic>>> subjects = {};
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() => loading = true);
    try {
      final api = ref.read(apiProvider);
      final roots = await api.menus(className: VideoLibraryNavConstants.menuClassTag);
      final secMap = <String, List<Map<String, dynamic>>>{};
      final subMap = <String, List<Map<String, dynamic>>>{};
      for (final c in roots) {
        final id = c['id']?.toString();
        if (id == null) continue;
        secMap[id] = await api.menus(parentId: id);
        for (final s in secMap[id]!) {
          final sid = s['id']?.toString();
          if (sid != null) subMap[sid] = await api.menus(parentId: sid);
        }
      }
      if (!mounted) return;
      setState(() {
        classes = roots;
        sections
          ..clear()
          ..addAll(secMap);
        subjects
          ..clear()
          ..addAll(subMap);
        loading = false;
      });
    } catch (err) {
      if (mounted) {
        setState(() => loading = false);
        showMessage(context, errorText(err));
      }
    }
  }

  Future<void> _syncFromCatalog() async {
    try {
      final api = ref.read(apiProvider);
      final catalog = await api.classCatalogClasses();
      for (final c in catalog) {
        final cid = c['id']?.toString();
        if (cid == null) continue;
        final className = c['name']?.toString() ?? 'Class';
        final roots = await api.menus(className: VideoLibraryNavConstants.menuClassTag);
        final classMenu = await _ensureMenu(api, roots, className, parentId: null);
        final classMenuId = classMenu['id']?.toString();
        if (classMenuId == null) continue;
        final secs = await api.classCatalogSections(cid);
        final subj = await api.classCatalogSubjects(cid);
        final existingSecs = await api.menus(parentId: classMenuId);
        for (final s in secs) {
          final secLabel = 'Section ${s['name']}';
          final secMenu = await _ensureMenu(api, existingSecs, secLabel, parentId: classMenuId);
          final secId = secMenu['id']?.toString();
          if (secId == null) continue;
          final existingSub = await api.menus(parentId: secId);
          for (final sub in subj) {
            final name = sub['subjectName']?.toString() ?? 'Subject';
            await _ensureMenu(api, existingSub, name, parentId: secId);
          }
        }
      }
      if (mounted) {
        showMessage(context, 'Synced video folders from class catalog.');
        await _reload();
      }
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<Map<String, dynamic>> _ensureMenu(
    Api api,
    List<Map<String, dynamic>> siblings,
    String name, {
    required String? parentId,
  }) async {
    final match = siblings.where((m) => m['name']?.toString().toLowerCase() == name.toLowerCase()).toList();
    if (match.isNotEmpty) return match.first;
    return api.createMenu(
      parentId: parentId,
      name: name,
      className: VideoLibraryNavConstants.menuClassTag,
      showDescription: true,
      description: 'Video folder for $name',
    );
  }

  Future<void> _createMenu({String? parentId, String level = 'Class'}) async {
    final saved = await showDialog<_FolderFormResult>(
      context: context,
      builder: (context) => _FolderFormDialog(level: level),
    );
    if (saved == null) return;
    try {
      await ref.read(apiProvider).createMenu(
            parentId: parentId,
            name: saved.name,
            description: saved.description,
            className: VideoLibraryNavConstants.menuClassTag,
            showDescription: true,
                imagePath: saved.imagePath,
            imageBytes: saved.imageBytes,
            imageName: saved.imageName,
          );
      await _reload();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final apiBase = session.apiBase;
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: fairylandAppBar(
        context,
        title: 'Video library folders',
        actions: [
          TextButton(onPressed: () => context.go('/menu/upload-video'), child: const Text('Upload video')),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Define class → section → subject folders. Each folder can have a cover image and description (like study menus).',
                        style: TextStyle(color: Colors.grey.shade700),
                      ),
                    ),
                    FilledButton.icon(onPressed: _syncFromCatalog, icon: const Icon(Icons.sync), label: const Text('Sync from classes')),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(onPressed: () => _createMenu(level: 'Class'), icon: const Icon(Icons.add), label: const Text('Add class folder')),
                  ],
                ),
                const SizedBox(height: 16),
                if (classes.isEmpty)
                  const EmptyView(title: 'No folders', detail: 'Sync from classes or add a class folder (8, 10, 11, 12…).')
                else
                  for (final c in classes) _classBlock(context, apiBase, c),
              ],
            ),
    );
  }

  Widget _classBlock(BuildContext context, String apiBase, Map<String, dynamic> c) {
    final id = c['id']?.toString() ?? '';
    final secs = sections[id] ?? [];
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _folderRow(apiBase, c, onAddChild: () => _createMenu(parentId: id, level: 'Section')),
            for (final s in secs) ...[
              Padding(
                padding: const EdgeInsets.only(left: 24, top: 8),
                child: _folderRow(apiBase, s, onAddChild: () => _createMenu(parentId: s['id']?.toString(), level: 'Subject')),
              ),
              for (final sub in subjects[s['id']?.toString()] ?? [])
                Padding(
                  padding: const EdgeInsets.only(left: 48, top: 6),
                  child: _folderRow(apiBase, sub, nested: true),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _folderRow(String apiBase, Map<String, dynamic> menu, {VoidCallback? onAddChild, bool nested = false}) {
    final hasImage = menu['hasImage'] == true;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: nested ? 56 : 72,
            height: nested ? 56 : 72,
            color: const Color(0xFFE2E8F0),
            child: hasImage
                ? Image.network('$apiBase/api/menus/${menu['id']}/image', fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.folder_outlined))
                : const Icon(Icons.folder_outlined, size: 32, color: Color(0xFF64748B)),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(menu['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              if (menu['description'] != null && menu['description'].toString().isNotEmpty)
                Text(menu['description'].toString(), style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
            ],
          ),
        ),
        if (onAddChild != null)
          IconButton(tooltip: 'Add subfolder', onPressed: onAddChild, icon: const Icon(Icons.create_new_folder_outlined)),
      ],
    );
  }
}

class _FolderFormResult {
  _FolderFormResult({required this.name, required this.description, this.imagePath, this.imageBytes, this.imageName});
  final String name;
  final String description;
  final String? imagePath;
  final List<int>? imageBytes;
  final String? imageName;
}

class _FolderFormDialog extends StatefulWidget {
  const _FolderFormDialog({required this.level});
  final String level;

  @override
  State<_FolderFormDialog> createState() => _FolderFormDialogState();
}

class _FolderFormDialogState extends State<_FolderFormDialog> {
  final nameCtrl = TextEditingController();
  final descCtrl = TextEditingController();
  PlatformFile? image;

  @override
  void dispose() {
    nameCtrl.dispose();
    descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: _imageTypes, withData: kIsWeb);
    if (picked == null) return;
    setState(() => image = picked.files.single);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('New ${widget.level} folder'),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: _pickImage,
                  child: Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(12)),
                    child: image != null
                        ? (kIsWeb && image!.bytes != null
                            ? Image.memory(image!.bytes!, fit: BoxFit.cover)
                            : const Icon(Icons.image_outlined))
                        : const Icon(Icons.add_photo_alternate_outlined),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    children: [
                      AppTextField(label: 'Name', controller: nameCtrl, isRequired: true),
                      const AppFormFieldGap(height: 8),
                      AppTextField(label: 'Description', controller: descCtrl, maxLines: 3, minLines: 2),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            if (nameCtrl.text.trim().isEmpty) return;
            Navigator.pop(
              context,
              _FolderFormResult(
                name: nameCtrl.text.trim(),
                description: descCtrl.text.trim(),
                imagePath: image != null && !kIsWeb ? localFilePathOrNull(image!) : null,
                imageBytes: kIsWeb ? image?.bytes : null,
                imageName: image?.name,
              ),
            );
          },
          child: const Text('Create'),
        ),
      ],
    );
  }
}

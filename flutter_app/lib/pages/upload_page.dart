import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../downloads.dart';
import '../format.dart';
import '../session.dart';
import '../widgets.dart';

const _videoTypes = ['mp4', 'mov', 'webm', 'mkv', 'avi', 'm4v'];
const _imageTypes = ['jpg', 'jpeg', 'png', 'webp', 'gif'];

class UploadVideosPage extends ConsumerStatefulWidget {
  const UploadVideosPage({super.key});

  @override
  ConsumerState<UploadVideosPage> createState() => _UploadVideosPageState();
}

class _UploadItem {
  _UploadItem(this.file)
      : name = TextEditingController(text: file.name.replaceAll(RegExp(r'\.[^.]+$'), '')),
        description = TextEditingController();
  final PlatformFile file;
  final TextEditingController name;
  final TextEditingController description;
  PlatformFile? image;
  double progress = 0;
  String status = 'Ready';
  String? location;
  bool done = false;
  bool failed = false;
}

class _UploadVideosPageState extends ConsumerState<UploadVideosPage> {
  List<Map<String, dynamic>> courses = [];
  List<Map<String, dynamic>> subjects = [];
  List<Map<String, dynamic>> folders = [];
  List<Map<String, dynamic>> groups = [];
  List<Map<String, dynamic>> menus = [];
  List<Map<String, dynamic>> menuFiles = [];
  String? menuId;
  bool courseFolder = false;
  String? courseId;
  String? subjectId;
  String? folderId;
  final items = <_UploadItem>[];
  String? error;
  bool loading = true;
  bool uploading = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    for (final item in items) {
      item.name.dispose();
      item.description.dispose();
    }
    super.dispose();
  }

  Future<void> load() async {
    try {
      final api = ref.read(apiProvider);
      final role = ref.read(sessionProvider).role;
      final canManage = isAdmin(role) || role == 'TEACHER';
      final loadedCourses = canManage ? (isAdmin(role) ? await api.courses() : await api.myCourses()) : <Map<String, dynamic>>[];
      final loadedMenus = canManage ? await api.menuOptions() : <Map<String, dynamic>>[];
      final loadedGroups = await api.videos();
      if (!mounted) return;
      setState(() {
        courses = loadedCourses;
        menus = loadedMenus;
        groups = loadedGroups;
        courseId = loadedCourses.isEmpty ? null : loadedCourses.first['id'].toString();
        loading = false;
      });
      if (courseId != null) await loadSubjects(courseId!);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        loading = false;
      });
    }
  }

  Future<void> loadSubjects(String id) async {
    final course = await ref.read(apiProvider).course(id);
    final loaded = (course['subjects'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    if (!mounted) return;
    setState(() {
      subjects = loaded;
      subjectId = loaded.isEmpty ? null : loaded.first['id'].toString();
      folders = [];
      folderId = null;
    });
    if (subjectId != null) await loadFolders(subjectId!);
  }

  Future<void> loadFolders(String id) async {
    final library = await ref.read(apiProvider).library(id);
    final loaded = (library['folders'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    if (!mounted) return;
    setState(() {
      folders = loaded;
      folderId = null;
    });
  }

  Map<String, dynamic>? selectedMenu() {
    for (final menu in menus) {
      if (menu['id'].toString() == menuId) return menu;
    }
    return null;
  }

  List<Map<String, dynamic>> foldersHere() {
    final rows = menus.where((menu) {
      final parent = menu['parentId']?.toString();
      if (menuId == null) return parent == null || parent.isEmpty;
      return parent == menuId;
    }).toList();
    rows.sort((a, b) => (a['name'] ?? '').toString().toLowerCase().compareTo((b['name'] ?? '').toString().toLowerCase()));
    return rows;
  }

  List<Map<String, dynamic>> menuCrumbs() {
    final chain = <Map<String, dynamic>>[];
    var cursor = selectedMenu();
    var guard = 0;
    while (cursor != null && guard++ < 8) {
      chain.insert(0, cursor);
      final parent = cursor['parentId']?.toString();
      cursor = null;
      if (parent != null && parent.isNotEmpty) {
        for (final menu in menus) {
          if (menu['id'].toString() == parent) cursor = menu;
        }
      }
    }
    return chain;
  }

  Future<void> openMenu(String? id) async {
    setState(() => menuId = id);
    if (id == null) {
      if (mounted) setState(() => menuFiles = []);
      return;
    }
    try {
      final opened = await ref.read(apiProvider).menu(id);
      final files = (opened['files'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
      if (!mounted) return;
      setState(() => menuFiles = files);
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> reloadMenus() async {
    final loaded = await ref.read(apiProvider).menuOptions();
    if (!mounted) return;
    setState(() => menus = loaded);
    if (menuId != null && loaded.any((menu) => menu['id'].toString() == menuId)) {
      await openMenu(menuId);
    }
  }

  Future<void> pick() async {
    final picked = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.custom,
      allowedExtensions: _videoTypes,
      withData: kIsWeb,
    );
    if (picked == null) return;
    for (final item in items) {
      item.name.dispose();
      item.description.dispose();
    }
    setState(() {
      items
        ..clear()
        ..addAll(picked.files.map(_UploadItem.new));
    });
  }

  Future<void> pickImage(_UploadItem item) async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: _imageTypes,
      withData: kIsWeb,
    );
    final file = picked?.files.single;
    if (file == null) return;
    setState(() => item.image = file);
  }

  Future<void> uploadAll() async {
    if (items.isEmpty || (!courseFolder && menuId == null) || (courseFolder && subjectId == null)) {
      showMessage(context, courseFolder ? 'Choose a subject and at least one video' : 'Open a menu, such as 12 standard then geography, and choose at least one video');
      return;
    }
    setState(() => uploading = true);
    var cursor = 0;
    Future<void> worker() async {
      while (true) {
        final index = cursor;
        if (index >= items.length) return;
        cursor++;
        await uploadOne(items[index]);
      }
    }
    await Future.wait(List.generate(3, (_) => worker()));
    if (!mounted) return;
    if (!courseFolder && menuId != null) {
      await openMenu(menuId);
      if (!mounted) return;
      setState(() => uploading = false);
      return;
    }
    final loaded = await ref.read(apiProvider).videos();
    setState(() {
      uploading = false;
      groups = loaded;
    });
  }

  Future<void> uploadOne(_UploadItem item) async {
    if (item.done) return;
    setState(() {
      item.status = 'Uploading';
      item.failed = false;
    });
    try {
      final image = item.image;
      final title = item.name.text.trim().isEmpty ? item.file.name : item.name.text.trim();
      final saved = !courseFolder && menuId != null
          ? await ref.read(apiProvider).uploadMenuFile(
                menuId!,
                title,
                item.file.path ?? '',
                bytes: kIsWeb ? item.file.bytes : null,
                filename: item.file.name,
                description: item.description.text.trim(),
                imagePath: image == null || kIsWeb ? null : image.path,
                imageBytes: image != null && kIsWeb ? image.bytes : null,
                imageName: image?.name,
              )
          : await ref.read(apiProvider).uploadMaterial(
            subjectId!,
            title,
            item.file.path ?? '',
            folderId: folderId,
            bytes: kIsWeb ? item.file.bytes : null,
            filename: item.file.name,
            description: item.description.text.trim(),
            imagePath: image == null || kIsWeb ? null : image.path,
            imageBytes: image != null && kIsWeb ? image.bytes : null,
            imageName: image?.name,
            onProgress: (sent, total) {
              if (!mounted || total <= 0) return;
              setState(() => item.progress = sent / total);
            },
          );
      if (!mounted) return;
      setState(() {
        item.done = true;
        item.progress = 1;
        item.location = saved['s3Location']?.toString();
        item.status = 'Stored';
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        item.failed = true;
        item.status = errorText(err);
      });
    }
  }

  Future<void> openVideo(Map<String, dynamic> video) async {
    try {
      final file = await DownloadLibrary.targetFile('${video['name'] ?? 'video'}.mp4');
      await ref.read(apiProvider).download('/api/materials/${video['id']}/file', file.path);
      if (mounted) showMessage(context, 'Saved on this device');
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(sessionProvider).role;
    final canManage = isAdmin(role) || role == 'TEACHER';
    final session = ref.watch(sessionProvider);
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (error != null) return Scaffold(appBar: AppBar(title: const Text('Upload')), body: EmptyView(title: error!));
    final headers = {if (session.accessToken != null) 'Authorization': 'Bearer ${session.accessToken}'};
    final current = selectedMenu();
    final inside = foldersHere();
    final crumbs = menuCrumbs();
    String? imageFor(Map<String, dynamic> menu) {
      return menu['hasImage'] == true ? '${session.apiBase}/api/menus/${menu['id']}/image' : null;
    }
    final uploadFields = <Widget>[
      OutlinedButton.icon(onPressed: uploading ? null : pick, icon: const Icon(Icons.video_library_outlined), label: const Text('Choose videos')),
      const SizedBox(height: 8),
      for (final item in items)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.file.name),
                const SizedBox(height: 8),
                TextField(controller: item.name, decoration: const InputDecoration(labelText: 'Name')),
                const SizedBox(height: 8),
                TextField(controller: item.description, maxLines: 2, decoration: const InputDecoration(labelText: 'Description')),
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (item.image?.bytes != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.memory(item.image!.bytes!, width: 72, height: 72, fit: BoxFit.cover),
                      )
                    else
                      const SizedBox(width: 72, height: 72, child: ColoredBox(color: Color(0xFFE4DDD0), child: Icon(Icons.image_outlined))),
                    const SizedBox(width: 12),
                    Expanded(child: Text(item.image?.name ?? 'No cover image')),
                    TextButton(onPressed: uploading ? null : () => pickImage(item), child: const Text('Image')),
                  ],
                ),
                if (item.location != null) Text(item.location!, style: Theme.of(context).textTheme.bodySmall),
                if (item.failed) Text(item.status),
                if (uploading && !item.done && !item.failed) LinearProgressIndicator(value: item.progress == 0 ? null : item.progress),
              ],
            ),
          ),
        ),
      const SizedBox(height: 12),
      FilledButton(onPressed: uploading ? null : uploadAll, child: Text(uploading ? 'Uploading...' : 'Upload ${items.length} video${items.length == 1 ? '' : 's'}')),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(current?['name']?.toString() ?? 'Upload')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (canManage && !courseFolder) ...[
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text('Open a menu such as 12 standard, then geography. The name and description use most of the row, and the image uses the rest. Videos uploaded here are what students open inside that menu.'),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  TextButton(onPressed: uploading ? null : () => openMenu(null), child: const Text('Menus')),
                  for (final crumb in crumbs)
                    TextButton(
                      onPressed: uploading || crumb['id'] == current?['id'] ? null : () => openMenu(crumb['id'].toString()),
                      child: Text(crumb['name']?.toString() ?? 'Menu'),
                    ),
                  TextButton(
                    onPressed: uploading
                        ? null
                        : () async {
                            final created = await context.push<bool>('/menus/new${menuId == null ? '' : '?parentId=$menuId'}');
                            if (created == true) await reloadMenus();
                          },
                    child: const Text('New menu'),
                  ),
                ],
              ),
            ),
            if (current != null)
              MenuFolderCard(
                name: current['name']?.toString() ?? 'Menu',
                description: current['description']?.toString(),
                imageUrl: imageFor(current),
                headers: headers,
              ),
            if (inside.isEmpty && current == null)
              const EmptyView(title: 'No menus yet', detail: 'Create 12 standard, then geography inside it.')
            else
              for (final menu in inside)
                MenuFolderCard(
                  name: menu['name']?.toString() ?? 'Menu',
                  description: menu['description']?.toString(),
                  imageUrl: imageFor(menu),
                  headers: headers,
                  onTap: uploading ? null : () => openMenu(menu['id'].toString()),
                ),
            if (current != null) ...[
              const SectionLabel('Videos'),
              if (menuFiles.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Text('No videos in this menu yet. Students will see videos after you upload them here.'),
                ),
              for (final file in menuFiles)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: VideoRow(
                    name: file['title']?.toString() ?? 'Video',
                    subtitle: file['description']?.toString(),
                    imageUrl: file['hasImage'] == true ? '${session.apiBase}/api/menu-files/${file['id']}/image' : null,
                    headers: headers,
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: uploadFields),
              ),
            ],
            TextButton(onPressed: uploading ? null : () => setState(() => courseFolder = true), child: const Text('Use a course folder instead')),
          ],
          if (canManage && courseFolder) ...[
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('These videos go into a course subject folder.'),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: courseId,
                    decoration: const InputDecoration(labelText: 'Course'),
                    items: [
                      for (final course in courses)
                        DropdownMenuItem(value: course['id'].toString(), child: Text(course['title']?.toString() ?? 'Course')),
                    ],
                    onChanged: uploading
                        ? null
                        : (value) {
                            setState(() => courseId = value);
                            if (value != null) loadSubjects(value);
                          },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey('subject-$courseId'),
                    initialValue: subjectId,
                    decoration: const InputDecoration(labelText: 'Subject'),
                    items: [
                      for (final subject in subjects)
                        DropdownMenuItem(value: subject['id'].toString(), child: Text(subject['title']?.toString() ?? 'Subject')),
                    ],
                    onChanged: uploading
                        ? null
                        : (value) {
                            setState(() => subjectId = value);
                            if (value != null) loadFolders(value);
                          },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    key: ValueKey('folder-$subjectId'),
                    initialValue: folderId,
                    decoration: const InputDecoration(labelText: 'Folder'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Videos folder')),
                      for (final folder in folders)
                        DropdownMenuItem(value: folder['id'].toString(), child: Text(folder['name']?.toString() ?? 'Folder')),
                    ],
                    onChanged: uploading ? null : (value) => setState(() => folderId = value),
                  ),
                  const SizedBox(height: 12),
                  ...uploadFields,
                ],
              ),
            ),
            TextButton(onPressed: uploading ? null : () => setState(() => courseFolder = false), child: const Text('Back to study menus')),
            const SectionLabel('Videos'),
            if (groups.isEmpty) const EmptyView(title: 'No videos yet', detail: 'Videos you can open appear here, grouped by folder.'),
            for (final group in groups) ...[
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 4, left: 16),
                child: Text('${group['courseTitle'] ?? ''} · ${group['subjectTitle'] ?? ''} · ${group['folderName'] ?? ''}', style: Theme.of(context).textTheme.titleSmall),
              ),
              for (final video in (group['videos'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)))
                VideoRow(
                  name: video['name']?.toString() ?? 'Video',
                  imageUrl: video['hasCover'] == true ? '${session.apiBase}/api/materials/${video['id']}/image' : null,
                  headers: headers,
                  onTap: () => openVideo(video),
                ),
            ],
          ],
        ],
      ),
    );
  }
}

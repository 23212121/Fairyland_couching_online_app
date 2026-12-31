import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../picked_video_file.dart';
import '../platform_file.dart';
import '../format.dart';
import '../session.dart';
import '../video_play.dart';
import '../widgets.dart';
import 'video_library/upload_video_session.dart';
import '../services/global_upload_progress.dart';

const _videoTypes = ['mp4', 'mov', 'webm', 'mkv', 'avi', 'm4v'];
const _imageTypes = ['jpg', 'jpeg', 'png', 'webp', 'gif'];

class UploadVideosPage extends ConsumerStatefulWidget {
  const UploadVideosPage({super.key});

  @override
  ConsumerState<UploadVideosPage> createState() => _UploadVideosPageState();
}

class _UploadItem {
  _UploadItem(this.video)
      : name = TextEditingController(text: video.name.replaceAll(RegExp(r'\.[^.]+$'), '')),
        description = TextEditingController();
  PickedVideoFile video;
  final TextEditingController name;
  final TextEditingController description;
  PlatformFile? image;
  double progress = 0;
  String status = 'Ready';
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
  List<Map<String, dynamic>> menuVideos = [];
  Map<String, dynamic>? storage;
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
      final loadedMenus = canManage ? await api.coachingStudyMenus() : <Map<String, dynamic>>[];
      final loadedGroups = await api.videos();
      final loadedMenuVideos = await api.menuVideos();
      final loadedStorage = await api.storageStatus();
      if (!mounted) return;
      setState(() {
        courses = loadedCourses;
        menus = loadedMenus;
        groups = loadedGroups;
        menuVideos = loadedMenuVideos;
        storage = loadedStorage;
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
    final loaded = await ref.read(apiProvider).coachingStudyMenus();
    if (!mounted) return;
    setState(() => menus = loaded);
    if (menuId != null && loaded.any((menu) => menu['id'].toString() == menuId)) {
      await openMenu(menuId);
    }
  }

  Future<void> checkQuality(_UploadItem item) async {
    if (kIsWeb && !item.video.canPreviewOnWeb) {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: _videoTypes,
        withData: true,
      );
      final file = picked?.files.single;
      if (file == null || !mounted) return;
      openPickedVideoPreview(
        context,
        title: item.name.text.trim().isEmpty ? file.name : item.name.text.trim(),
        file: PickedVideoFile.fromPlatform(file),
      );
      return;
    }
    openPickedVideoPreview(
      context,
      title: item.name.text.trim().isEmpty ? item.video.name : item.name.text.trim(),
      file: item.video,
    );
  }

  Future<void> pick() async {
    final picked = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.custom,
      allowedExtensions: _videoTypes,
      withData: !kIsWeb,
      withReadStream: kIsWeb,
    );
    if (picked == null) return;
    for (final item in items) {
      item.name.dispose();
      item.description.dispose();
    }
    setState(() {
      items
        ..clear()
        ..addAll(picked.files.map((f) => _UploadItem(PickedVideoFile.fromPlatform(f))));
    });
  }

  Future<void> pickImage(_UploadItem item) async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: _imageTypes,
      withData: true,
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
    if (!item.video.hasUploadSource) {
      setState(() {
        item.failed = true;
        item.status = kIsWeb
            ? 'Could not read file in browser. Pick again or use a smaller file.'
            : 'Could not read this file.';
      });
      return;
    }
    final global = ref.read(uploadVideoSessionProvider);
    final started = DateTime.now();
    beginGlobalUpload(global, fileLabel: item.video.name, totalBytes: item.video.size);
    setState(() {
      item.status = 'Uploading';
      item.failed = false;
    });
    try {
      final image = item.image;
      final title = item.name.text.trim().isEmpty ? item.video.name : item.name.text.trim();
      final saved = !courseFolder && menuId != null
          ? await ref.read(apiProvider).uploadMenuFile(
                menuId!,
                title,
                item.video.diskPath ?? '',
                picked: item.video,
                filename: item.video.name,
                description: item.description.text.trim(),
                imagePath: image == null || kIsWeb ? null : localFilePathOrNull(image),
                imageBytes: image != null && kIsWeb ? image.bytes : null,
                imageName: image?.name,
                onProgress: (sent, total) {
                  if (!mounted || total <= 0) return;
                  reportGlobalUploadBytes(global, sent: sent, total: total, fileLabel: item.video.name, startedAt: started);
                  setState(() {
                    item.progress = sent / total;
                    item.status = uploadProgressLabel(item.progress);
                  });
                },
              )
          : await ref.read(apiProvider).uploadMaterial(
            subjectId!,
            title,
            item.video.diskPath ?? '',
            picked: item.video,
            folderId: folderId,
            filename: item.video.name,
            description: item.description.text.trim(),
            imagePath: image == null || kIsWeb ? null : localFilePathOrNull(image),
            imageBytes: image != null && kIsWeb ? image.bytes : null,
            imageName: image?.name,
            onProgress: (sent, total) {
              if (!mounted || total <= 0) return;
              reportGlobalUploadBytes(global, sent: sent, total: total, fileLabel: item.video.name, startedAt: started);
              setState(() {
                item.progress = sent / total;
                item.status = uploadProgressLabel(item.progress);
              });
            },
          );
      if (!mounted) return;
      finishGlobalUpload(global);
      setState(() {
        item.done = true;
        item.progress = 1;
        item.status = 'Stored';
      });
    } catch (err) {
      if (!mounted) return;
      finishGlobalUpload(global, failed: true);
      setState(() {
        item.failed = true;
        item.status = errorText(err);
      });
    }
  }

  Future<void> playMaterialVideo(Map<String, dynamic> video) => openMaterialVideo(context, ref, video);

  Future<void> playMenuVideo(Map<String, dynamic> video) => openMenuVideo(context, ref, video);

  Widget storageBanner() {
    final row = storage;
    if (row == null) return const SizedBox.shrink();
    final connected = row['connected'] == true;
    final backend = row['backend']?.toString() ?? 's3';
    final message = row['message']?.toString() ?? '';
    return Card(
      color: connected ? const Color(0xFFE7F3EE) : const Color(0xFFFCEAEA),
      child: ListTile(
        leading: Icon(connected ? Icons.cloud_done_outlined : Icons.cloud_off_outlined, color: connected ? const Color(0xFF0E6B56) : Colors.red),
        title: Text(connected ? 'Cloud storage is ready' : 'Cloud storage is not reachable'),
        subtitle: Text(message.isNotEmpty ? message : backend),
      ),
    );
  }

  Widget libraryTab(Map<String, String> headers) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        storageBanner(),
        const SizedBox(height: 12),
        const SectionLabel('Course videos'),
        if (groups.isEmpty)
          const EmptyView(title: 'No course videos yet', detail: 'Teachers upload course videos from the Upload tab. They appear here for every role.')
        else
          for (final group in groups) ...[
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 4),
              child: Text('${group['courseTitle'] ?? ''} · ${group['subjectTitle'] ?? ''} · ${group['folderName'] ?? ''}', style: Theme.of(context).textTheme.titleSmall),
            ),
            for (final video in (group['videos'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)))
              VideoRow(
                name: video['name']?.toString() ?? 'Video',
                subtitle: videoQualityLabel(
                  fileName: video['name']?.toString(),
                  contentType: video['contentType']?.toString(),
                  sizeBytes: video['sizeBytes'] as num?,
                ),
                imageUrl: video['hasCover'] == true ? '${ref.read(sessionProvider).apiBase}/api/materials/${video['id']}/image' : null,
                headers: headers,
                onTap: () => playMaterialVideo(video),
              ),
          ],
        const SectionLabel('Study menu videos'),
        if (menuVideos.isEmpty)
          const EmptyView(title: 'No study menu videos yet', detail: 'Videos stored under Study menus also appear here for students, teachers, and admins.')
        else
          for (final video in menuVideos)
            VideoRow(
              name: video['title']?.toString() ?? 'Video',
              subtitle: '${video['menuPath'] ?? ''}\n${videoQualityLabel(fileName: video['fileName']?.toString(), contentType: video['contentType']?.toString(), sizeBytes: video['sizeBytes'] as num?)}',
              imageUrl: video['hasImage'] == true ? '${ref.read(sessionProvider).apiBase}/api/menu-files/${video['id']}/image' : null,
              headers: headers,
              onTap: () => playMenuVideo(video),
            ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(sessionProvider).role;
    final canManage = isAdmin(role) || role == 'TEACHER';
    final session = ref.watch(sessionProvider);
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (error != null) return Scaffold(appBar: fairylandAppBar(context, title: 'Videos'), body: EmptyView(title: error!));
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
                Text(item.video.name),
                const SizedBox(height: 4),
                Text(videoQualityLabel(fileName: item.video.name, sizeBytes: item.video.size), style: Theme.of(context).textTheme.bodySmall),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: uploading
                        ? null
                        : () => checkQuality(item),
                    icon: const Icon(Icons.play_circle_outline),
                    label: const Text('Check quality'),
                  ),
                ),
                const SizedBox(height: 8),
                AppTextField(label: 'Name', controller: item.name, prefixIconData: Icons.video_label_outlined),
                const AppFormFieldGap(height: 12),
                AppTextField(label: 'Description', controller: item.description, maxLines: 2, prefixIconData: Icons.notes_outlined),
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
                if (item.failed) Text(item.status),
                if (uploading && !item.done && !item.failed) ...[
                  LinearProgressIndicator(value: item.progress == 0 ? null : item.progress),
                  const SizedBox(height: 4),
                  Text(uploadProgressLabel(item.progress), style: Theme.of(context).textTheme.bodySmall),
                ],
              ],
            ),
          ),
        ),
      const SizedBox(height: 12),
      FilledButton(onPressed: uploading ? null : uploadAll, child: Text(uploading ? 'Uploading...' : 'Upload ${items.length} video${items.length == 1 ? '' : 's'}')),
    ];
    final uploadBody = ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 0), child: storageBanner()),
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
              const EmptyView(title: 'No menus yet', detail: 'Create a study folder. Course, batch, and subject names cannot be used as menus.')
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
                    onTap: () => playMenuVideo(file),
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
                  AppDropdownField<String>(
                    label: 'Course',
                    value: courseId,
                    prefixIconData: Icons.menu_book_outlined,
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
                  const AppFormFieldGap(),
                  AppDropdownField<String>(
                    label: 'Subject',
                    value: subjectId,
                    prefixIconData: Icons.subject_outlined,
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
                  const AppFormFieldGap(),
                  AppDropdownField<String?>(
                    label: 'Folder',
                    value: folderId,
                    prefixIconData: Icons.folder_outlined,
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
          ],
        ],
      );
    final tabs = <Tab>[const Tab(text: 'Library')];
    if (canManage) tabs.add(Tab(text: current?['name']?.toString() ?? 'Upload'));
    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        appBar: fairylandAppBar(
          context,
          title: 'Videos',
          bottom: TabBar(tabs: tabs),
        ),
        body: TabBarView(
          children: [
            libraryTab(headers),
            if (canManage) uploadBody,
          ],
        ),
      ),
    );
  }
}

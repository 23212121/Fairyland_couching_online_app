import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../picked_video_file.dart';
import '../platform_file.dart';
import '../downloads.dart';
import '../video_play.dart';
import '../format.dart';
import '../session.dart';
import '../widgets.dart';
import '../services/global_upload_progress.dart';
import 'video_library/upload_video_session.dart';

const _fileTypes = ['pdf', 'mp4', 'mov', 'webm', 'mkv', 'avi', 'm4v', 'doc', 'docx', 'ppt', 'pptx', 'txt'];
const _imageTypes = ['jpg', 'jpeg', 'png', 'webp', 'gif'];

class StudyMenusPage extends ConsumerStatefulWidget {
  const StudyMenusPage({super.key, this.menuId});

  final String? menuId;

  @override
  ConsumerState<StudyMenusPage> createState() => _StudyMenusPageState();
}

class _PendingFile {
  _PendingFile(this.picked)
      : title = TextEditingController(text: picked.name.replaceAll(RegExp(r'\.[^.]+$'), '')),
        description = TextEditingController();
  final PickedVideoFile picked;
  final TextEditingController title;
  final TextEditingController description;
  PlatformFile? image;

  void dispose() {
    title.dispose();
    description.dispose();
  }
}

class _StudyMenusPageState extends ConsumerState<StudyMenusPage> {
  String? parentId;
  String? selectedId;
  List<Map<String, dynamic>> level = [];
  final expanded = <String>{};
  final pending = <_PendingFile>[];
  Map<String, dynamic>? detail;
  List<Map<String, dynamic>> activity = [];
  bool loading = true;
  bool sending = false;
  String? sendingFileName;
  double sendingProgress = 0;
  String? error;

  @override
  void initState() {
    super.initState();
    loadLevel(selectId: widget.menuId);
  }

  @override
  void didUpdateWidget(covariant StudyMenusPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.menuId != widget.menuId) {
      loadLevel(selectId: widget.menuId);
    }
  }

  @override
  void dispose() {
    for (final item in pending) {
      item.dispose();
    }
    super.dispose();
  }

  bool get canManage {
    final role = ref.read(sessionProvider).role;
    return isAdmin(role) || role == 'TEACHER';
  }

  bool get seeAll => isAdmin(ref.read(sessionProvider).role);

  Future<void> loadLevel({String? selectId}) async {
    setState(() {
      if (detail == null) loading = true;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      final reserved = await api.reservedStudyMenuNames();
      final rows = seeAll
          ? menuTree(menusForStudyPicker(await api.menuOptions(), reservedNames: reserved))
          : menusForStudyPicker(await api.menus(parentId: parentId), reservedNames: reserved);
      final nextId = seeAll
          ? (selectId ?? (rows.any((row) => row['id'] == selectedId) ? selectedId : null))
          : selectId;
      if (!mounted) return;
      setState(() {
        level = rows;
        selectedId = nextId;
        loading = false;
        if (seeAll && nextId != null) _reveal(nextId);
      });
      if (nextId != null) {
        await loadDetail(nextId);
      } else if (mounted) {
        setState(() {
          detail = null;
          activity = [];
        });
      }
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
      });
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> loadDetail(String id) async {
    final api = ref.read(apiProvider);
    final reserved = await api.reservedStudyMenuNames();
    final opened = await api.menu(id);
    final menu = opened['menu'] is Map ? Map<String, dynamic>.from(opened['menu'] as Map) : opened;
    if (isReservedStudyMenuName(menu['name'], reserved)) {
      if (!mounted) return;
      setState(() {
        selectedId = null;
        detail = null;
        activity = [];
      });
      return;
    }
    final children = (opened['children'] as List? ?? [])
        .map((item) => Map<String, dynamic>.from(item as Map))
        .where((item) => !isReservedStudyMenuName(item['name'], reserved))
        .toList();
    opened['children'] = children;
    List<Map<String, dynamic>> logs = [];
    if (canManage) {
      try {
        logs = await api.menuActivity(id);
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      if (selectedId != id) {
        for (final item in pending) {
          item.dispose();
        }
        pending.clear();
      }
      selectedId = id;
      detail = opened;
      activity = logs;
    });
  }

  bool _hasChild(String id) => level.any((row) => row['parentId']?.toString() == id);

  bool _isShown(Map<String, dynamic> item) {
    if (!seeAll) return true;
    var parent = item['parentId']?.toString();
    while (parent != null && parent.isNotEmpty) {
      if (!expanded.contains(parent)) return false;
      String? next;
      for (final row in level) {
        if (row['id'].toString() == parent) next = row['parentId']?.toString();
      }
      parent = next;
    }
    return true;
  }

  void _reveal(String id) {
    String? parent;
    for (final row in level) {
      if (row['id'].toString() == id) parent = row['parentId']?.toString();
    }
    while (parent != null && parent.isNotEmpty) {
      expanded.add(parent);
      String? next;
      for (final row in level) {
        if (row['id'].toString() == parent) next = row['parentId']?.toString();
      }
      parent = next;
    }
  }

  void _collapse(String id) {
    expanded.remove(id);
    for (final row in level) {
      if (row['parentId']?.toString() == id) _collapse(row['id'].toString());
    }
  }

  Future<void> toggleMenu(Map<String, dynamic> item) async {
    final id = item['id'].toString();
    setState(() => selectedId = id);
    await loadDetail(id);
  }

  void toggleExpand(String id) {
    setState(() {
      if (expanded.contains(id)) {
        _collapse(id);
      } else {
        expanded.add(id);
      }
    });
  }

  Future<void> openChild(Map<String, dynamic> child) async {
    if (seeAll) {
      final id = child['id'].toString();
      final parent = selectedId;
      if (parent != null) setState(() => expanded.add(parent));
      await loadDetail(id);
      return;
    }
    setState(() => parentId = selectedId);
    await loadLevel(selectId: child['id'].toString());
  }

  Future<void> openCrumb(Map<String, dynamic> crumb) async {
    setState(() => parentId = crumb['parentId']?.toString());
    await loadLevel(selectId: crumb['id'].toString());
  }

  Future<void> addVideos() async {
    final picked = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.custom,
      allowedExtensions: _fileTypes,
      withData: !kIsWeb,
      withReadStream: kIsWeb,
    );
    if (picked == null || !mounted) return;
    setState(() => pending.addAll(picked.files.map((f) => _PendingFile(PickedVideoFile.fromPlatform(f)))));
  }

  Future<void> pickCover(_PendingFile item) async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: _imageTypes, withData: kIsWeb);
    final file = picked?.files.single;
    if (file == null) return;
    setState(() => item.image = file);
  }

  Future<void> uploadPending() async {
    final menu = detail?['menu'];
    if (menu is! Map || pending.isEmpty) return;
    setState(() {
      sending = true;
      sendingFileName = null;
      sendingProgress = 0;
    });
    var stored = 0;
  final global = ref.read(uploadVideoSessionProvider);
    for (final item in List<_PendingFile>.from(pending)) {
      try {
        final image = item.image;
        if (!item.picked.hasUploadSource) {
          if (mounted) showMessage(context, '${item.picked.name}: could not read file in browser. Try a smaller file.');
          break;
        }
        final started = DateTime.now();
        beginGlobalUpload(global, fileLabel: item.picked.name, totalBytes: item.picked.size);
        setState(() {
          sendingFileName = item.picked.name;
          sendingProgress = 0;
        });
        await ref.read(apiProvider).uploadMenuFile(
              menu['id'].toString(),
              item.title.text.trim().isEmpty ? item.picked.name : item.title.text.trim(),
              item.picked.diskPath ?? '',
              picked: item.picked,
              filename: item.picked.name,
              description: item.description.text.trim(),
              imagePath: image == null || kIsWeb ? null : localFilePathOrNull(image),
              imageBytes: image != null && kIsWeb ? image.bytes : null,
              imageName: image?.name,
              onProgress: (sent, total) {
                if (!mounted || total <= 0) return;
                reportGlobalUploadBytes(global, sent: sent, total: total, fileLabel: item.picked.name, startedAt: started);
                setState(() => sendingProgress = sent / total);
              },
            );
        finishGlobalUpload(global);
        item.dispose();
        pending.remove(item);
        stored++;
      } catch (err) {
        finishGlobalUpload(global, failed: true);
        if (mounted) showMessage(context, errorText(err));
        break;
      }
    }
    if (!mounted) return;
    setState(() {
      sending = false;
      sendingFileName = null;
      sendingProgress = 0;
    });
    if (stored > 0) {
      showMessage(context, 'Stored $stored video${stored == 1 ? '' : 's'} on S3');
      await loadDetail(menu['id'].toString());
      await loadLevel(selectId: menu['id'].toString());
    }
  }

  Future<void> saveFile(Map<String, dynamic> file) async {
    if (isVideoEntry(file)) {
      await openMenuVideo(context, ref, file);
      return;
    }
    try {
      final target = await DownloadLibrary.targetFile(file['fileName']?.toString() ?? 'file');
      await ref.read(apiProvider).download('/api/menu-files/${file['id']}/file', target.path);
      if (mounted) showMessage(context, 'Saved on this device');
      final menu = detail?['menu'];
      if (menu is Map && canManage) await loadDetail(menu['id'].toString());
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> removeMenu(Map<String, dynamic> menu) async {
    try {
      await ref.read(apiProvider).deleteMenu(menu['id'].toString());
      if (!mounted) return;
      setState(() {
        selectedId = null;
        detail = null;
      });
      await loadLevel();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> showRoot() async {
    setState(() {
      parentId = null;
      selectedId = null;
      detail = null;
    });
    await loadLevel();
  }

  Widget _studentPage(Map<String, String> headers, String apiBase) {
    final menu = detail?['menu'] is Map ? Map<String, dynamic>.from(detail!['menu'] as Map) : null;
    final children = (detail?['children'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final files = (detail?['files'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final crumbs = (detail?['breadcrumbs'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final folders = menu == null ? level : children;
    String imageFor(Map<String, dynamic> item) {
      return item['hasImage'] == true ? '$apiBase/api/menus/${item['id']}/image' : '';
    }
    return Scaffold(
      appBar: fairylandAppBar(context, title: menu?['name']?.toString() ?? 'Study menus'),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: error!)
              : ListView(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  children: [
                    if (menu != null)
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Row(
                          children: [
                            TextButton(onPressed: showRoot, child: const Text('Menus')),
                            for (final crumb in crumbs)
                              TextButton(
                                onPressed: crumb['id'] == menu['id'] ? null : () => loadDetail(crumb['id'].toString()),
                                child: Text(crumb['name']?.toString() ?? 'Menu'),
                              ),
                          ],
                        ),
                      ),
                    if (menu != null)
                      MenuFolderCard(
                        name: menu['name']?.toString() ?? 'Menu',
                        description: menu['description']?.toString(),
                        imageUrl: imageFor(menu).isEmpty ? null : imageFor(menu),
                        headers: headers,
                      ),
                    if (folders.isEmpty && menu == null)
                      const EmptyView(title: 'No menus yet', detail: 'Menus added by a teacher or admin, such as 12 standard, then geography, appear here.')
                    else
                      for (final item in folders)
                        MenuFolderCard(
                          name: item['name']?.toString() ?? 'Menu',
                          description: item['description']?.toString(),
                          imageUrl: imageFor(item).isEmpty ? null : imageFor(item),
                          headers: headers,
                          onTap: () => loadDetail(item['id'].toString()),
                        ),
                    if (menu != null) ...[
                      const SectionLabel('Videos'),
                      if (files.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 16),
                          child: Text('No videos in this menu yet.'),
                        ),
                      for (final file in files)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: VideoRow(
                            name: file['title']?.toString() ?? 'Video',
                            subtitle: file['description']?.toString(),
                            imageUrl: file['hasImage'] == true ? '$apiBase/api/menu-files/${file['id']}/image' : null,
                            headers: headers,
                            onTap: () => saveFile(file),
                          ),
                        ),
                    ],
                  ],
                ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final headers = {if (session.accessToken != null) 'Authorization': 'Bearer ${session.accessToken}'};
    if (!canManage) return _studentPage(headers, session.apiBase);
    final menu = detail?['menu'] is Map ? Map<String, dynamic>.from(detail!['menu'] as Map) : null;
    final children = (detail?['children'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final files = (detail?['files'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final crumbs = (detail?['breadcrumbs'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    return Scaffold(
      appBar: fairylandAppBar(
        context,
        title: 'Study menus',
        actions: [
          if (canManage)
            IconButton(
              tooltip: 'New menu',
              onPressed: () async {
                final parent = menu?['id']?.toString() ?? parentId;
                final created = await context.push<bool>('/menus/new${parent == null ? '' : '?parentId=$parent'}');
                if (created == true) await loadLevel(selectId: selectedId);
              },
              icon: const Icon(Icons.add),
            ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: error!)
              : Column(
                  children: [
                    Material(
                      color: Colors.white,
                      child: SizedBox(
                        height: 44,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          children: [
                            TextButton(onPressed: () async {
                              setState(() {
                                parentId = null;
                                selectedId = null;
                              });
                              await loadLevel();
                            }, child: const Text('All')),
                            for (final crumb in crumbs)
                              TextButton(onPressed: () => openCrumb(crumb), child: Text(crumb['name']?.toString() ?? 'Menu')),
                          ],
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            flex: 2,
                            child: level.isEmpty
                                ? const EmptyView(title: 'No menus here', detail: 'Add a study folder, then a chapter inside it. Course, batch, and subject names cannot be used as menus.')
                                : ListView(
                                    children: [
                                      for (final item in level)
                                        if (_isShown(item))
                                          _MenuTile(
                                            menu: item,
                                            selected: item['id'] == selectedId,
                                            indent: seeAll ? ((item['depth'] as num?)?.toInt() ?? 0) : 0,
                                            imageUrl: item['hasImage'] == true ? '${session.apiBase}/api/menus/${item['id']}/image' : null,
                                            headers: headers,
                                            trailing: seeAll && _hasChild(item['id'].toString())
                                                ? IconButton(
                                                    icon: Icon(expanded.contains(item['id'].toString()) ? Icons.expand_more : Icons.chevron_right),
                                                    onPressed: () => toggleExpand(item['id'].toString()),
                                                  )
                                                : null,
                                            onTap: () => toggleMenu(item),
                                          ),
                                    ],
                                  ),
                          ),
                          const VerticalDivider(width: 1),
                          Expanded(
                            flex: 3,
                            child: menu == null
                                ? const EmptyView(title: 'Choose a menu')
                                : ListView(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    children: [
                                      _MenuTile(
                                        menu: menu,
                                        selected: false,
                                        imageUrl: menu['hasImage'] == true ? '${session.apiBase}/api/menus/${menu['id']}/image' : null,
                                        headers: headers,
                                        showDescription: true,
                                      ),
                                      Text(menu['pathLabel']?.toString() ?? '', style: Theme.of(context).textTheme.bodySmall),
                                      if (canManage)
                                        Wrap(
                                          spacing: 8,
                                          children: [
                                            TextButton.icon(onPressed: sending ? null : addVideos, icon: const Icon(Icons.video_library_outlined), label: const Text('Videos')),
                                            if ((menu['childCount'] ?? 0) == 0 && (menu['fileCount'] ?? 0) == 0)
                                              TextButton(onPressed: () => removeMenu(menu), child: const Text('Remove')),
                                          ],
                                        ),
                                      if (children.isNotEmpty) const SectionLabel('Menus inside'),
                                      for (final child in children)
                                        _MenuTile(
                                          menu: child,
                                          selected: false,
                                          imageUrl: child['hasImage'] == true ? '${session.apiBase}/api/menus/${child['id']}/image' : null,
                                          headers: headers,
                                          onTap: () => openChild(child),
                                        ),
                                      if (pending.isNotEmpty) ...[
                                        const SectionLabel('Ready to store on S3'),
                                        for (final item in pending)
                                          Card(
                                            child: Padding(
                                              padding: const EdgeInsets.all(12),
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(item.picked.name),
                                                  const SizedBox(height: 8),
                                                  AppTextField(label: 'Name', controller: item.title, prefixIconData: Icons.label_outline),
                                                  const AppFormFieldGap(height: 12),
                                                  AppTextField(label: 'Description', controller: item.description, maxLines: 2, prefixIconData: Icons.notes_outlined),
                                                  const SizedBox(height: 8),
                                                  Row(
                                                    children: [
                                                      if (item.image?.bytes != null)
                                                        ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.memory(item.image!.bytes!, width: 56, height: 56, fit: BoxFit.cover))
                                                      else
                                                        const SizedBox(width: 56, height: 56, child: ColoredBox(color: Color(0xFFE4DDD0), child: Icon(Icons.image_outlined))),
                                                      const SizedBox(width: 12),
                                                      Expanded(child: Text(item.image?.name ?? 'Cover image')),
                                                      TextButton(onPressed: sending ? null : () => pickCover(item), child: const Text('Image')),
                                                    ],
                                                  ),
                                                  if (sending && sendingFileName == item.picked.name) ...[
                                                    const SizedBox(height: 8),
                                                    LinearProgressIndicator(value: sendingProgress == 0 ? null : sendingProgress),
                                                    const SizedBox(height: 4),
                                                    Text(uploadProgressLabel(sendingProgress), style: Theme.of(context).textTheme.bodySmall),
                                                  ],
                                                ],
                                              ),
                                            ),
                                          ),
                                        FilledButton(
                                          onPressed: sending ? null : uploadPending,
                                          child: Text(
                                            sending
                                                ? uploadProgressLabel(sendingProgress, whenEmpty: 'Uploading…')
                                                : 'Store ${pending.length} on S3',
                                          ),
                                        ),
                                      ],
                                      const SectionLabel('Videos and PDFs'),
                                      if (files.isEmpty) const Padding(padding: EdgeInsets.only(bottom: 12), child: Text('Nothing stored in this menu yet.')),
                                      for (final file in files)
                                        VideoRow(
                                          name: file['title']?.toString() ?? 'File',
                                          subtitle: (file['description']?.toString() ?? '').isNotEmpty
                                              ? file['description'].toString()
                                              : videoQualityLabel(
                                                  fileName: file['fileName']?.toString(),
                                                  contentType: file['contentType']?.toString(),
                                                  sizeBytes: file['sizeBytes'] as num?,
                                                ),
                                          imageUrl: file['hasImage'] == true ? '${session.apiBase}/api/menu-files/${file['id']}/image' : null,
                                          headers: headers,
                                          onTap: () => saveFile(file),
                                        ),
                                      if (canManage && activity.isNotEmpty) ...[
                                        const SectionLabel('Recent opens'),
                                        for (final log in activity)
                                          ListTile(
                                            dense: true,
                                            visualDensity: VisualDensity.compact,
                                            contentPadding: EdgeInsets.zero,
                                            title: Text(log['fileTitle']?.toString() ?? 'File', maxLines: 1, overflow: TextOverflow.ellipsis),
                                            subtitle: Text('${log['userName'] ?? ''} · ${formatWhen(log['createdAt'])}'),
                                          ),
                                      ],
                                    ],
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.menu,
    required this.selected,
    this.imageUrl,
    this.headers,
    this.onTap,
    this.showDescription = false,
    this.indent = 0,
    this.trailing,
  });

  final Map<String, dynamic> menu;
  final bool selected;
  final int indent;
  final String? imageUrl;
  final Map<String, String>? headers;
  final VoidCallback? onTap;
  final bool showDescription;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final description = menu['description']?.toString() ?? '';
    final visible = (showDescription || menu['showDescription'] == true) && description.isNotEmpty;
    return ListTile(
      selected: selected,
      dense: true,
      visualDensity: VisualDensity.compact,
      minTileHeight: 56,
      contentPadding: EdgeInsets.only(left: 8 + indent * 16, right: 8),
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          width: 40,
          height: 40,
          child: imageUrl == null
              ? const ColoredBox(color: Color(0xFFE4DDD0), child: Icon(Icons.folder_outlined, size: 20))
              : Image.network(imageUrl!, headers: headers, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFFE4DDD0), child: Icon(Icons.folder_outlined, size: 20))),
        ),
      ),
      title: Text(menu['name']?.toString() ?? 'Menu', maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        visible ? '$description · ${formatWhen(menu['createdAt'])}' : formatWhen(menu['createdAt']),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: trailing,
      onTap: onTap,
    );
  }
}

class MenuFormPage extends ConsumerStatefulWidget {
  const MenuFormPage({super.key, this.parentId});

  final String? parentId;

  @override
  ConsumerState<MenuFormPage> createState() => _MenuFormPageState();
}

class _MenuFormPageState extends ConsumerState<MenuFormPage> {
  final name = TextEditingController();
  final description = TextEditingController();
  List<Map<String, dynamic>> options = [];
  String? parentId;
  String className = 'Class 12';
  bool showDescription = true;
  PlatformFile? image;
  bool saving = false;
  double saveProgress = 0;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    parentId = widget.parentId;
    load();
  }

  @override
  void dispose() {
    name.dispose();
    description.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final rows = await ref.read(apiProvider).coachingStudyMenus();
      if (!mounted) return;
      setState(() {
        options = rows;
        loading = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() => loading = false);
      showMessage(context, errorText(err));
    }
  }

  Future<void> pickImage() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: _imageTypes, withData: kIsWeb);
    final file = picked?.files.single;
    if (file == null) return;
    setState(() => image = file);
  }

  Future<void> save() async {
    if (name.text.trim().isEmpty) {
      showMessage(context, 'Enter a menu name');
      return;
    }
    final reserved = await ref.read(apiProvider).reservedStudyMenuNames();
    if (!mounted) return;
    if (isReservedStudyMenuName(name.text, reserved)) {
      showMessage(context, 'Course, batch, and subject names cannot be used as menus.');
      return;
    }
    setState(() {
      saving = true;
      saveProgress = 0;
    });
    try {
      await ref.read(apiProvider).createMenu(
            parentId: parentId,
            name: name.text.trim(),
            description: description.text.trim(),
            className: className,
            showDescription: showDescription,
            imagePath: image == null || kIsWeb ? null : localFilePathOrNull(image!),
            imageBytes: image != null && kIsWeb ? image!.bytes : null,
            imageName: image?.name,
            onProgress: (sent, total) {
              if (!mounted || total <= 0) return;
              setState(() => saveProgress = sent / total);
            },
          );
      if (mounted) context.pop(true);
    } catch (err) {
      if (mounted) {
        setState(() => saving = false);
        showMessage(context, errorText(err));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return Scaffold(
      appBar: fairylandAppBar(context, title: 'New menu'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Put a chapter inside a study folder by choosing the menu it belongs to. Course, batch, and subject names cannot be used.'),
          const SizedBox(height: 12),
          AppDropdownField<String?>(
            label: 'Inside menu',
            value: options.any((item) => item['id'] == parentId) ? parentId : null,
            prefixIconData: Icons.account_tree_outlined,
            items: [
              const DropdownMenuItem(value: null, child: Text('Top level')),
              for (final option in options)
                DropdownMenuItem(value: option['id'].toString(), child: Text(option['pathLabel']?.toString() ?? 'Menu')),
            ],
            onChanged: saving ? null : (value) => setState(() => parentId = value),
          ),
          const AppFormFieldGap(),
          AppTextField(label: 'Name', hintText: 'e.g. 12 standard math', controller: name, prefixIconData: Icons.drive_file_rename_outline),
          const AppFormFieldGap(),
          AppDropdownField<String>(
            label: 'Class',
            value: className,
            prefixIconData: Icons.class_outlined,
            items: [
              for (var number = 1; number <= 12; number++)
                DropdownMenuItem(value: 'Class $number', child: Text('Class $number')),
            ],
            onChanged: saving ? null : (value) => setState(() => className = value ?? className),
          ),
          const AppFormFieldGap(),
          AppTextField(label: 'Description', controller: description, maxLines: 3, prefixIconData: Icons.description_outlined),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Show description'),
            value: showDescription,
            onChanged: saving ? null : (value) => setState(() => showDescription = value),
          ),
          Row(
            children: [
              if (image?.bytes != null)
                ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.memory(image!.bytes!, width: 56, height: 56, fit: BoxFit.cover))
              else
                const SizedBox(width: 56, height: 56, child: ColoredBox(color: Color(0xFFE4DDD0), child: Icon(Icons.image_outlined))),
              const SizedBox(width: 12),
              Expanded(child: Text(image?.name ?? 'Cover image')),
              TextButton(onPressed: saving ? null : pickImage, child: const Text('Image')),
            ],
          ),
          const SizedBox(height: 8),
          Text('The time is saved with the menu and shown beside the name.', style: Theme.of(context).textTheme.bodySmall),
          if (saving) ...[
            const SizedBox(height: 12),
            LinearProgressIndicator(value: saveProgress == 0 ? null : saveProgress),
            const SizedBox(height: 4),
            Text(uploadProgressLabel(saveProgress, whenEmpty: 'Uploading…'), style: Theme.of(context).textTheme.bodySmall),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: saving ? null : save,
            child: Text(saving ? uploadProgressLabel(saveProgress, whenEmpty: 'Saving…') : 'Create menu'),
          ),
        ],
      ),
    );
  }
}

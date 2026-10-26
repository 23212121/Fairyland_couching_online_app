import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../widgets.dart';
import 'school_nav_constants.dart';
import 'school_theme.dart';

class SchoolNavigationMenusPage extends ConsumerStatefulWidget {
  const SchoolNavigationMenusPage({super.key});

  @override
  ConsumerState<SchoolNavigationMenusPage> createState() => _SchoolNavigationMenusPageState();
}

class _SchoolNavigationMenusPageState extends ConsumerState<SchoolNavigationMenusPage> {
  List<Map<String, dynamic>> roots = [];
  final Map<String, List<Map<String, dynamic>>> childrenByParent = {};
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      final top = await api.menus(className: SchoolNavConstants.menuClassTag);
      final childMap = <String, List<Map<String, dynamic>>>{};
      for (final m in top) {
        final id = m['id']?.toString();
        if (id == null) continue;
        childMap[id] = await api.menus(parentId: id);
      }
      if (!mounted) return;
      setState(() {
        roots = top;
        childrenByParent
          ..clear()
          ..addAll(childMap);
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

  Future<void> _syncFromCatalog() async {
    try {
      final api = ref.read(apiProvider);
      final classes = await api.classCatalogClasses();
      for (final c in classes) {
        final cid = c['id']?.toString();
        if (cid == null) continue;
        final className = c['name']?.toString() ?? 'Class';
        final classRoute = '/school/manage/classes/sections?classId=$cid';
        final currentRoots = await api.menus(className: SchoolNavConstants.menuClassTag);
        final parent = await _ensureMenu(api, currentRoots, className, classRoute, parentId: null);
        final parentId = parent['id']?.toString();
        if (parentId == null) continue;
        final sections = await api.classCatalogSections(cid);
        final existingKids = childrenByParent[parentId] ?? await api.menus(parentId: parentId);
        for (final s in sections) {
          final sid = s['id']?.toString();
          if (sid == null) continue;
          final secLabel = s['name']?.toString() ?? '';
          final menuName = 'Section $secLabel';
          final route = '/school/manage/classes/students?classId=$cid&sectionId=$sid';
          final match = existingKids.where((k) => k['name']?.toString().toLowerCase() == menuName.toLowerCase()).toList();
          if (match.isEmpty) {
            await api.createMenu(
              parentId: parentId,
              name: menuName,
              className: SchoolNavConstants.menuClassTag,
              routePath: route,
              showDescription: false,
            );
          } else {
            await api.updateMenu(match.first['id'].toString(), routePath: route, name: menuName);
          }
        }
      }
      if (mounted) {
        showMessage(context, 'Synced class and section menus from the catalog.');
        await _reload();
      }
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<Map<String, dynamic>> _ensureMenu(
    Api api,
    List<Map<String, dynamic>> siblings,
    String name,
    String route, {
    required String? parentId,
  }) async {
    final match = siblings.where((m) => m['name']?.toString().toLowerCase() == name.toLowerCase()).toList();
    if (match.isNotEmpty) {
      final id = match.first['id']?.toString();
      if (id != null) {
        await api.updateMenu(id, routePath: route, name: name);
      }
      return match.first;
    }
    return api.createMenu(
      parentId: parentId,
      name: name,
      className: SchoolNavConstants.menuClassTag,
      routePath: route,
      showDescription: false,
    );
  }

  Future<void> _createMenu({String? parentId}) async {
    final saved = await showDialog<_NavMenuFormResult>(
      context: context,
      builder: (context) => _NavMenuFormDialog(title: parentId == null ? 'Create top-level menu' : 'Create submenu'),
    );
    if (saved == null) return;
    try {
      await ref.read(apiProvider).createMenu(
            parentId: parentId,
            name: saved.name,
            description: saved.description,
            className: SchoolNavConstants.menuClassTag,
            routePath: saved.routePath,
            showDescription: saved.description != null && saved.description!.isNotEmpty,
          );
      await _reload();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> _editMenu(Map<String, dynamic> menu) async {
    final saved = await showDialog<_NavMenuFormResult>(
      context: context,
      builder: (context) => _NavMenuFormDialog(
        title: 'Edit menu',
        initialName: menu['name']?.toString(),
        initialDescription: menu['description']?.toString(),
        initialRoute: menu['routePath']?.toString(),
      ),
    );
    if (saved == null) return;
    try {
      await ref.read(apiProvider).updateMenu(
            menu['id'].toString(),
            name: saved.name,
            description: saved.description,
            routePath: saved.routePath,
          );
      await _reload();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> _deleteMenu(Map<String, dynamic> menu) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete menu?'),
        content: Text('Remove "${menu['name']}" and its submenus must be deleted first.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(apiProvider).deleteMenu(menu['id'].toString());
      await _reload();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Navigation menus', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(
                      'Build Students sidebar menus (class → section) and assign page URLs.',
                      style: TextStyle(color: Colors.grey.shade700),
                    ),
                  ],
                ),
              ),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton.icon(onPressed: _syncFromCatalog, icon: const Icon(Icons.sync), label: const Text('Sync from classes')),
                  FilledButton.icon(onPressed: () => _createMenu(), icon: const Icon(Icons.add), label: const Text('Add menu')),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : error != null
                  ? Center(child: Text(error!))
                  : ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        if (roots.isEmpty)
                          const EmptyView(
                            title: 'No navigation menus',
                            detail: 'Add menus or sync from the class catalog to populate Class 11, 12 and sections.',
                          ),
                        for (final root in roots) _menuCard(root, depth: 0),
                        const SizedBox(height: 16),
                        _helpCard(),
                      ],
                    ),
        ),
      ],
    );
  }

  Widget _menuCard(Map<String, dynamic> menu, {required int depth}) {
    final id = menu['id']?.toString() ?? '';
    final kids = childrenByParent[id] ?? [];
    return Card(
      margin: EdgeInsets.only(left: depth * 16.0, bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(depth == 0 ? Icons.folder_outlined : Icons.subdirectory_arrow_right, color: SchoolTheme.primaryBlue),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(menu['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      if (menu['routePath'] != null)
                        SelectableText(menu['routePath'].toString(), style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
                      if (menu['description'] != null && menu['description'].toString().isNotEmpty)
                        Text(menu['description'].toString(), style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Open page',
                  onPressed: () {
                    final path = menu['routePath']?.toString();
                    if (path != null && path.isNotEmpty) context.go(path);
                  },
                  icon: const Icon(Icons.open_in_new),
                ),
                IconButton(tooltip: 'Edit', onPressed: () => _editMenu(menu), icon: const Icon(Icons.edit_outlined)),
                IconButton(tooltip: 'Add child', onPressed: () => _createMenu(parentId: id), icon: const Icon(Icons.add)),
                IconButton(tooltip: 'Delete', onPressed: () => _deleteMenu(menu), icon: const Icon(Icons.delete_outline, color: Colors.red)),
              ],
            ),
            if (kids.isNotEmpty) ...[const SizedBox(height: 8), for (final k in kids) _menuCard(k, depth: depth + 1)],
          ],
        ),
      ),
    );
  }

  Widget _helpCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: SchoolTheme.primaryBlue.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Tips', style: TextStyle(fontWeight: FontWeight.w700)),
          SizedBox(height: 8),
          Text('• Top-level menus appear under Students in the sidebar (e.g. Class 11).'),
          Text('• Submenus open the URL you set (sections or enrolled students).'),
          Text('• Use Sync from classes to generate menus from Manage Classes data.'),
        ],
      ),
    );
  }
}

class _NavMenuFormResult {
  _NavMenuFormResult({required this.name, this.description, this.routePath});
  final String name;
  final String? description;
  final String? routePath;
}

class _NavMenuFormDialog extends StatefulWidget {
  const _NavMenuFormDialog({
    required this.title,
    this.initialName,
    this.initialDescription,
    this.initialRoute,
  });

  final String title;
  final String? initialName;
  final String? initialDescription;
  final String? initialRoute;

  @override
  State<_NavMenuFormDialog> createState() => _NavMenuFormDialogState();
}

class _NavMenuFormDialogState extends State<_NavMenuFormDialog> {
  late final TextEditingController nameCtrl;
  late final TextEditingController descCtrl;
  late final TextEditingController routeCtrl;

  @override
  void initState() {
    super.initState();
    nameCtrl = TextEditingController(text: widget.initialName ?? '');
    descCtrl = TextEditingController(text: widget.initialDescription ?? '');
    routeCtrl = TextEditingController(text: widget.initialRoute ?? '');
  }

  @override
  void dispose() {
    nameCtrl.dispose();
    descCtrl.dispose();
    routeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTextField(label: 'Menu label', controller: nameCtrl, isRequired: true),
            const AppFormFieldGap(height: 12),
            AppTextField(label: 'Description (optional)', controller: descCtrl),
            const AppFormFieldGap(height: 12),
            AppTextField(
              label: 'Page URL',
              controller: routeCtrl,
              hintText: '/school/manage/classes/sections?classId=...',
              helperText: 'App route opened when the menu is clicked',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            final name = nameCtrl.text.trim();
            if (name.isEmpty) return;
            Navigator.pop(
              context,
              _NavMenuFormResult(
                name: name,
                description: descCtrl.text.trim().isEmpty ? null : descCtrl.text.trim(),
                routePath: routeCtrl.text.trim().isEmpty ? null : routeCtrl.text.trim(),
              ),
            );
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

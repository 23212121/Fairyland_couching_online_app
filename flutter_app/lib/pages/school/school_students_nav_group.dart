import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../sidebar_expansion.dart';
import '../../theme/sidebar_colors.dart';
import '../../widgets.dart';
import '../../widgets/sidebar_nav_tile.dart';
import 'school_nav_constants.dart';
import 'school_theme.dart';

class SchoolStudentsNavGroup extends ConsumerStatefulWidget {
  const SchoolStudentsNavGroup({
    super.key,
    required this.currentPath,
    required this.query,
    required this.compact,
    required this.onNavigate,
  });

  final String currentPath;
  final Map<String, String> query;
  final bool compact;
  final VoidCallback onNavigate;

  @override
  ConsumerState<SchoolStudentsNavGroup> createState() => _SchoolStudentsNavGroupState();
}

class _SchoolStudentsNavGroupState extends ConsumerState<SchoolStudentsNavGroup> {
  List<Map<String, dynamic>> roots = [];
  final Map<String, List<Map<String, dynamic>>> children = {};
  bool loading = true;

  bool _routeUnderStudents() {
    if (widget.currentPath == '${SchoolTheme.managePrefix}/students') return true;
    for (final r in roots) {
      if (_routeMatchesMenu(r)) return true;
      final id = r['id']?.toString();
      if (id == null) continue;
      for (final c in children[id] ?? []) {
        if (_routeMatchesMenu(c)) return true;
      }
    }
    return false;
  }

  bool _classRouteActive(Map<String, dynamic> root) {
    final id = root['id']?.toString();
    if (_routeMatchesMenu(root) || _routeMatchesMenuLoose(root)) return true;
    return (children[id] ?? []).any(_routeMatchesMenuLoose);
  }

  bool _routeMatchesMenu(Map<String, dynamic> menu) {
    final raw = menu['routePath']?.toString();
    if (raw == null || raw.isEmpty) return false;
    final uri = Uri.parse(raw);
    if (widget.currentPath != uri.path) return false;
    for (final e in uri.queryParameters.entries) {
      if (widget.query[e.key] != e.value) return false;
    }
    return true;
  }

  bool _routeMatchesMenuLoose(Map<String, dynamic> menu) {
    final raw = menu['routePath']?.toString();
    if (raw == null || raw.isEmpty) return false;
    final uri = Uri.parse(raw);
    return widget.currentPath == uri.path;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final api = ref.read(apiProvider);
      final top = await api.menus(className: SchoolNavConstants.menuClassTag);
      final map = <String, List<Map<String, dynamic>>>{};
      for (final m in top) {
        final id = m['id']?.toString();
        if (id == null) continue;
        map[id] = await api.menus(parentId: id);
      }
      if (!mounted) return;
      setState(() {
        roots = top;
        children
          ..clear()
          ..addAll(map);
        loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => loading = false);
    }
  }

  void _go(String? routePath) {
    if (routePath == null || routePath.isEmpty) return;
    widget.onNavigate();
    context.go(routePath);
  }

  @override
  Widget build(BuildContext context) {
    final expansion = ref.watch(sidebarExpansionProvider);
    final onStudents = _routeUnderStudents();
    final expanded = expansion.isOpen(SidebarExpansion.schoolStudents, underRoute: onStudents);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                ref.read(sidebarExpansionProvider).ensureOpen(SidebarExpansion.schoolStudents);
                widget.onNavigate();
                context.go('${SchoolTheme.managePrefix}/students');
              },
              hoverColor: SidebarColors.hover,
              borderRadius: BorderRadius.circular(10),
              child: Ink(
                decoration: BoxDecoration(
                  color: onStudents && !expanded ? SidebarColors.active : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
                  child: Row(
                    children: [
                      const Icon(Icons.groups_outlined, size: 20, color: SidebarColors.text),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text('Students', style: TextStyle(color: SidebarColors.text, fontWeight: FontWeight.w600, fontSize: 13)),
                      ),
                      if (loading)
                        const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      else
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                          onPressed: () => expansion.toggle(
                            SidebarExpansion.schoolStudents,
                            currentlyOpen: expanded,
                          ),
                          icon: Icon(expanded ? Icons.expand_less : Icons.expand_more, color: SidebarColors.textMuted, size: 22),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (expanded && roots.isNotEmpty)
          for (final root in roots) ...[
            Padding(
              padding: const EdgeInsets.only(left: 14, right: 6),
              child: SidebarNavTile(
                icon: Icons.school_outlined,
                label: root['name']?.toString() ?? '',
                dense: true,
                nested: true,
                selected: _routeMatchesMenu(root),
                onTap: () {
                  final id = root['id']?.toString();
                  if (id != null && (children[id]?.isNotEmpty ?? false)) {
                    ref.read(sidebarExpansionProvider).ensureOpen(SidebarExpansion.studentClass(id));
                  }
                  ref.read(sidebarExpansionProvider).ensureOpen(SidebarExpansion.schoolStudents);
                  _go(root['routePath']?.toString());
                },
              ),
            ),
            if (expansion.isOpen(
                  SidebarExpansion.studentClass(root['id']?.toString() ?? ''),
                  underRoute: _classRouteActive(root),
                ))
              for (final sub in children[root['id']?.toString()] ?? [])
                Padding(
                  padding: const EdgeInsets.only(left: 28, right: 6),
                  child: SidebarNavTile(
                    icon: Icons.arrow_right,
                    label: sub['name']?.toString() ?? '',
                    dense: true,
                    nested: true,
                    selected: _routeMatchesMenu(sub) || _routeMatchesMenuLoose(sub),
                    onTap: () {
                      final path = sub['routePath']?.toString();
                      if (path == null || path.isEmpty) {
                        showMessage(context, 'Set a page URL for this menu under Navigation menus.');
                        return;
                      }
                      final id = root['id']?.toString();
                      if (id != null) {
                        ref.read(sidebarExpansionProvider).ensureOpen(SidebarExpansion.studentClass(id));
                      }
                      ref.read(sidebarExpansionProvider).ensureOpen(SidebarExpansion.schoolStudents);
                      _go(path);
                    },
                  ),
                ),
          ],
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart';
import '../format.dart';
import '../menu_rights.dart';
import '../router_utils.dart';
import '../session.dart';
import '../widgets.dart';

class MenuRightsPage extends ConsumerStatefulWidget {
  const MenuRightsPage({super.key});

  @override
  ConsumerState<MenuRightsPage> createState() => _MenuRightsPageState();
}

class _MenuRightsPageState extends ConsumerState<MenuRightsPage> {
  List<Map<String, dynamic>> rows = [];
  bool loading = true;
  String? busyKey;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final loaded = await ref.read(apiProvider).menuRights();
      await ref.read(menuRightStateProvider).refresh(ref.read(apiProvider));
      if (mounted) setState(() { rows = loaded; loading = false; });
    } catch (error) {
      if (mounted) {
        setState(() => loading = false);
        showMessage(context, errorText(error));
      }
    }
  }

  Future<void> toggle(Map<String, dynamic> row, bool on) async {
    final key = row['menuKey'].toString();
    final assigned = on ? 1 : 0;
    setState(() => busyKey = key);
    try {
      final saved = await ref.read(apiProvider).assignMenuRight(key, assigned);
      await ref.read(menuRightStateProvider).refresh(ref.read(apiProvider));
      if (!mounted) return;
      setState(() {
        busyKey = null;
        rows = [for (final item in rows) item['menuKey'] == key ? saved : item];
      });
    } catch (error) {
      if (mounted) {
        setState(() => busyKey = null);
        showMessage(context, errorText(error));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = isAdmin(ref.watch(sessionProvider).role);
    final body = loading
        ? const Center(child: CircularProgressIndicator())
        : rows.isEmpty
            ? const EmptyView(title: 'No menus configured')
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text('1 means the right is assigned. 0 means it is off.', style: Theme.of(context).textTheme.bodyMedium),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth < 640) {
                        return Column(
                          children: [
                            for (final row in rows)
                              Card(
                                margin: const EdgeInsets.only(bottom: 10),
                                child: ListTile(
                                  title: Text(row['menuName']?.toString() ?? ''),
                                  subtitle: Text('Right ${(row['assigned'] as num?)?.toInt() ?? 0}'),
                                  trailing: Switch(
                                    value: (row['assigned'] as num?)?.toInt() == 1,
                                    onChanged: !admin || busyKey != null || row['menuKey'] == 'menu_rights' ? null : (value) => toggle(row, value),
                                  ),
                                ),
                              ),
                          ],
                        );
                      }
                      return AppTableScroll(
                        child: DataTable(
                          columns: const [
                            DataColumn(label: Text('Menu')),
                            DataColumn(label: Text('Right')),
                            DataColumn(label: Text('On/off')),
                          ],
                          rows: [
                            for (final row in rows)
                              DataRow(cells: [
                                DataCell(Text(row['menuName']?.toString() ?? '')),
                                DataCell(Text('${(row['assigned'] as num?)?.toInt() ?? 0}')),
                                DataCell(Switch(
                                  value: (row['assigned'] as num?)?.toInt() == 1,
                                  onChanged: !admin || busyKey != null || row['menuKey'] == 'menu_rights' ? null : (value) => toggle(row, value),
                                )),
                              ]),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              );
    if (inSchoolManageShell(context)) {
      return ColoredBox(color: const Color(0xFFF5F7FB), child: body);
    }
    return Scaffold(
      appBar: fairylandAppBar(context, title: 'Rights'),
      body: body,
    );
  }
}

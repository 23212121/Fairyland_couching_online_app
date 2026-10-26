import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../session.dart';
import '../widgets.dart';

class SyllabusPage extends ConsumerStatefulWidget {
  const SyllabusPage({super.key});

  @override
  ConsumerState<SyllabusPage> createState() => _SyllabusPageState();
}

class _SyllabusPageState extends ConsumerState<SyllabusPage> {
  List<Map<String, dynamic>> classes = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final rows = await ref.read(apiProvider).syllabus();
      if (!mounted) return;
      setState(() {
        classes = rows;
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

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final headers = {if (session.accessToken != null) 'Authorization': 'Bearer ${session.accessToken}'};
    return Scaffold(
      appBar: fairylandAppBar(context, title: 'Syllabus'),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: error!)
              : ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    const Text('Each class lists the courses that belong to it. A course image is loaded from the S3 bucket.'),
                    const SizedBox(height: 8),
                    for (final item in classes)
                      _ClassBlock(
                        className: item['className']?.toString() ?? 'Class',
                        menus: (item['menus'] as List? ?? []).map((row) => Map<String, dynamic>.from(row as Map)).toList(),
                        apiBase: session.apiBase,
                        headers: headers,
                      ),
                  ],
                ),
    );
  }
}

class _ClassBlock extends StatelessWidget {
  const _ClassBlock({required this.className, required this.menus, required this.apiBase, required this.headers});

  final String className;
  final List<Map<String, dynamic>> menus;
  final String apiBase;
  final Map<String, String> headers;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        initiallyExpanded: menus.isNotEmpty && className == 'Class 12',
        title: Text(className),
        subtitle: Text(menus.isEmpty ? 'No course yet' : '${menus.length} course${menus.length == 1 ? '' : 's'}'),
        children: [
          if (menus.isEmpty)
            const ListTile(title: Text('Add a study menu for this class, with a name, description, and image.')),
          for (final menu in menus)
            ListTile(
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: menu['hasImage'] == true
                      ? Image.network(
                          '$apiBase/api/menus/${menu['id']}/image',
                          headers: headers,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFFE4DDD0), child: Icon(Icons.image_outlined)),
                        )
                      : const ColoredBox(color: Color(0xFFE4DDD0), child: Icon(Icons.menu_book_outlined)),
                ),
              ),
              title: Text(menu['name']?.toString() ?? 'Course'),
              subtitle: Text(
                [
                  if ((menu['description']?.toString() ?? '').isNotEmpty) menu['description'].toString(),
                  menu['pathLabel']?.toString() ?? '',
                ].where((line) => line.isNotEmpty).join('\n'),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () => context.push('/menus?menuId=${menu['id']}'),
            ),
        ],
      ),
    );
  }
}

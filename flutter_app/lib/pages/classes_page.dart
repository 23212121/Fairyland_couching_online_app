import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../widgets.dart';

class ClassesPage extends ConsumerStatefulWidget {
  const ClassesPage({super.key});

  @override
  ConsumerState<ClassesPage> createState() => _ClassesPageState();
}

class _ClassesPageState extends ConsumerState<ClassesPage> {
  List<Map<String, dynamic>> classes = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      final courses = await api.myCourses();
      final details = await Future.wait(courses.map((course) => api.course(course['id'].toString())));
      final found = <Map<String, dynamic>>[];
      for (final course in details) {
        final subjects = (course['subjects'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
        final lists = await Future.wait(subjects.map((subject) => api.classes(subject['id'].toString())));
        for (var i = 0; i < subjects.length; i++) {
          for (final item in lists[i]) {
            found.add({
              ...item,
              'courseTitle': course['title'],
              'subjectTitle': subjects[i]['title'],
            });
          }
        }
      }
      if (mounted) {
        setState(() {
          classes = found;
          loading = false;
        });
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          loading = false;
          error = errorText(err);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final live = <Map<String, dynamic>>[];
    final upcoming = <Map<String, dynamic>>[];
    final completed = <Map<String, dynamic>>[];
    for (final item in classes) {
      final start = DateTime.tryParse(item['startAt']?.toString() ?? '');
      final end = DateTime.tryParse(item['endAt']?.toString() ?? '');
      if (start == null || end == null) continue;
      if (!now.isBefore(start) && !now.isAfter(end)) {
        live.add(item);
      } else if (now.isBefore(start)) {
        upcoming.add(item);
      } else {
        completed.add(item);
      }
    }
    live.sort((a, b) => a['startAt'].toString().compareTo(b['startAt'].toString()));
    upcoming.sort((a, b) => a['startAt'].toString().compareTo(b['startAt'].toString()));
    completed.sort((a, b) => b['startAt'].toString().compareTo(a['startAt'].toString()));

    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          const Material(
            color: Color(0xFFF6F3EC),
            child: TabBar(
              tabs: [
                Tab(text: 'Completed'),
                Tab(text: 'Upcoming'),
                Tab(text: 'Live'),
              ],
            ),
          ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : error != null
                    ? EmptyView(title: error!)
                    : TabBarView(
                        children: [
                          _ClassList(items: completed, empty: 'No completed classes', onRefresh: load),
                          _ClassList(items: upcoming, empty: 'No upcoming classes', onRefresh: load),
                          _ClassList(items: live, empty: 'No live classes right now', onRefresh: load, canJoin: true),
                        ],
                      ),
          ),
        ],
      ),
    );
  }
}

class _ClassList extends StatelessWidget {
  const _ClassList({required this.items, required this.empty, required this.onRefresh, this.canJoin = false});

  final List<Map<String, dynamic>> items;
  final String empty;
  final Future<void> Function() onRefresh;
  final bool canJoin;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: items.isEmpty
          ? ListView(children: [SizedBox(height: 160, child: EmptyView(title: empty))])
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final item = items[index];
                final title = item['title']?.toString() ?? 'Class';
                return Card(
                  child: ListTile(
                    title: Text(title),
                    subtitle: Text('${item['courseTitle'] ?? ''} · ${item['subjectTitle'] ?? ''}\n${formatWhen(item['startAt'])} – ${formatWhen(item['endAt'])}'),
                    isThreeLine: true,
                    trailing: canJoin ? const Icon(Icons.play_circle_outline) : null,
                    onTap: canJoin ? () => context.push('/live/${item['id']}', extra: title) : null,
                  ),
                );
              },
            ),
    );
  }
}

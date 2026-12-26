import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../theme/student_coach_theme.dart';
import '../../widgets.dart';
import '../../widgets/web_text_sync.dart';

class LiveHubPage extends ConsumerStatefulWidget {
  const LiveHubPage({super.key});

  @override
  ConsumerState<LiveHubPage> createState() => _LiveHubPageState();
}

class _LiveHubPageState extends ConsumerState<LiveHubPage> with SingleTickerProviderStateMixin {
  late final TabController tabs;
  List<Map<String, dynamic>> live = [];
  List<Map<String, dynamic>> upcoming = [];
  List<Map<String, dynamic>> completed = [];
  List<Map<String, dynamic>> cancelled = [];
  List<Map<String, dynamic>> courses = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    tabs = TabController(length: 4, vsync: this);
    load();
  }

  @override
  void dispose() {
    tabs.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = live.isEmpty && upcoming.isEmpty && completed.isEmpty;
      error = null;
    });
    final api = ref.read(apiProvider);
    try {
      try {
        final hub = await api.liveClassHub();
        if (!mounted) return;
        setState(() {
          live = _maps(hub['live']);
          upcoming = _maps(hub['upcoming']);
          completed = _maps(hub['completed']);
          cancelled = _maps(hub['cancelled']);
          loading = false;
        });
      } catch (_) {
        await _fallback(api);
      }
      try {
        courses = await api.myCourses();
      } catch (_) {}
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        loading = false;
      });
    }
  }

  Future<void> _fallback(Api api) async {
    final found = <Map<String, dynamic>>[];
    try {
      final mine = await api.myCourses();
      final details = await Future.wait(mine.map((course) => api.course(course['id'].toString())));
      for (final course in details) {
        final subjects = [for (final item in course['subjects'] as List? ?? []) Map<String, dynamic>.from(item as Map)];
        final lists = await Future.wait(subjects.map((subject) => api.classes(subject['id'].toString())));
        for (var i = 0; i < subjects.length; i++) {
          for (final item in lists[i]) {
            found.add({
              ...Map<String, dynamic>.from(item),
              'courseTitle': course['title'],
              'subjectName': subjects[i]['title'],
              'subjectTitle': subjects[i]['title'],
            });
          }
        }
      }
    } catch (_) {}
    final now = DateTime.now();
    live = [];
    upcoming = [];
    completed = [];
    cancelled = [];
    for (final row in found) {
      final start = DateTime.tryParse(row['startAt']?.toString() ?? '')?.toLocal();
      final end = DateTime.tryParse(row['endAt']?.toString() ?? '')?.toLocal();
      final status = (row['status']?.toString() ?? '').toUpperCase();
      if (status == 'CANCELLED') {
        cancelled.add(row);
      } else if (status == 'LIVE' || (start != null && end != null && !now.isBefore(start) && !now.isAfter(end))) {
        live.add({...row, 'status': 'LIVE', 'joinable': true});
      } else if (end != null && now.isAfter(end)) {
        completed.add({...row, 'status': 'ENDED'});
      } else {
        upcoming.add({...row, 'status': 'SCHEDULED'});
      }
    }
    if (!mounted) return;
    setState(() => loading = false);
  }

  List<Map<String, dynamic>> _maps(dynamic raw) => [
        for (final item in raw as List? ?? [])
          if (item is Map) Map<String, dynamic>.from(item),
      ];

  bool get _staff {
    final role = ref.read(sessionProvider).role;
    return isAdmin(role) || isTeacher(role);
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final staff = isAdmin(session.role) || isTeacher(session.role);
    return ColoredBox(
      color: StudentCoachColors.pageBg,
      child: Column(
        children: [
          TabBar(
            controller: tabs,
            isScrollable: true,
            tabs: [
              Tab(text: 'Live Now (${live.length})'),
              Tab(text: 'Upcoming (${upcoming.length})'),
              Tab(text: 'Completed (${completed.length})'),
              Tab(text: staff ? 'Cancelled (${cancelled.length})' : 'My courses'),
            ],
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(error!, style: const TextStyle(color: AppColors.error)),
            ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator(color: StudentCoachColors.header))
                : TabBarView(
                    controller: tabs,
                    children: [
                      _list(live, empty: 'No live class is running for you right now.'),
                      _list(upcoming, empty: 'No upcoming live classes.'),
                      _list(completed, empty: 'No completed live classes yet.'),
                      staff
                          ? _list(cancelled, empty: 'No cancelled classes.')
                          : _coursesTab(),
                    ],
                  ),
          ),
          if (staff)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => _create(),
                    icon: const Icon(Icons.add),
                    label: const Text('Create live class'),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _coursesTab() {
    if (courses.isEmpty) {
      return const EmptyView(title: 'No enrolled courses', detail: 'Buy or get assigned a subject to attend live classes.');
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final course in courses)
          Card(
            child: ListTile(
              title: Text(course['title']?.toString() ?? 'Course'),
              subtitle: Text(
                'Payment ${course['accessState'] ?? course['paymentStatus'] ?? '—'} · ${course['free'] == true ? 'Free' : 'Paid'}',
              ),
            ),
          ),
      ],
    );
  }

  Widget _list(List<Map<String, dynamic>> rows, {required String empty}) {
    if (rows.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 80),
          EmptyView(title: empty),
        ],
      );
    }
    return RefreshIndicator(
      onRefresh: load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        itemCount: rows.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, i) => _LiveCard(
          item: rows[i],
          staff: _staff,
          onJoin: () => _join(rows[i]),
          onStart: () => _action(() => ref.read(apiProvider).startLiveClass(rows[i]['id'].toString())),
          onCancel: () => _action(() => ref.read(apiProvider).cancelLiveClass(rows[i]['id'].toString())),
        ),
      ),
    );
  }

  Future<void> _action(Future<void> Function() run) async {
    try {
      await run();
      await load();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  void _join(Map<String, dynamic> item) {
    context.push('/live/${item['id']}', extra: item['title']?.toString() ?? 'Live class');
  }

  Future<void> _create() async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _CreateLiveClassSheet(),
    );
    if (created == true) await load();
  }
}

class _LiveCard extends StatelessWidget {
  const _LiveCard({
    required this.item,
    required this.staff,
    required this.onJoin,
    required this.onStart,
    required this.onCancel,
  });

  final Map<String, dynamic> item;
  final bool staff;
  final VoidCallback onJoin;
  final VoidCallback onStart;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final status = (item['status']?.toString() ?? 'SCHEDULED').toUpperCase();
    final live = status == 'LIVE' || status == 'PAUSED';
    final title = item['title']?.toString() ?? 'Live class';
    final subject = item['subjectName']?.toString() ?? item['subjectTitle']?.toString() ?? '';
    final topic = item['topic']?.toString() ?? '';
    final cls = [item['className'], item['sectionName']].where((v) => v != null && v.toString().isNotEmpty).join(' · ');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (live)
                  Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: const Color(0xFFEF4444), borderRadius: BorderRadius.circular(8)),
                    child: const Text('LIVE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 11)),
                  ),
                Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
              ],
            ),
            const SizedBox(height: 6),
            Text([subject, topic, cls].where((v) => v.isNotEmpty).join(' · '), style: const TextStyle(color: Color(0xFF64748B))),
            const SizedBox(height: 4),
            Text(formatWhen(item['startAt']), style: const TextStyle(fontWeight: FontWeight.w600, color: StudentCoachColors.link)),
            if (staff) Text('${item['eligibleCount'] ?? 0} eligible students', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (live && item['joinable'] != false)
                  FilledButton(onPressed: onJoin, child: Text(staff ? 'Enter classroom' : 'Join live class')),
                if (staff && status == 'SCHEDULED') FilledButton(onPressed: onStart, child: const Text('Start live class')),
                if (staff && status == 'SCHEDULED') OutlinedButton(onPressed: onCancel, child: const Text('Cancel')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CreateLiveClassSheet extends ConsumerStatefulWidget {
  const _CreateLiveClassSheet();

  @override
  ConsumerState<_CreateLiveClassSheet> createState() => _CreateLiveClassSheetState();
}

class _CreateLiveClassSheetState extends ConsumerState<_CreateLiveClassSheet> {
  final title = TextEditingController();
  final topic = TextEditingController();
  final description = TextEditingController();
  final className = TextEditingController();
  final sectionName = TextEditingController();
  String? subjectId;
  String accessType = 'PAID';
  String selection = 'ALL';
  bool recording = false;
  DateTime start = DateTime.now().add(const Duration(minutes: 15));
  DateTime end = DateTime.now().add(const Duration(minutes: 75));
  List<Map<String, dynamic>> subjects = [];
  List<Map<String, dynamic>> teachers = [];
  String? teacherId;
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _loadSubjects();
  }

  @override
  void dispose() {
    title.dispose();
    topic.dispose();
    description.dispose();
    className.dispose();
    sectionName.dispose();
    super.dispose();
  }

  Future<void> _loadSubjects() async {
    final rows = <Map<String, dynamic>>[];
    String? loadError;
    try {
      final catalog = await ref.read(apiProvider).classCatalogAllSubjects();
      for (final subject in catalog) {
        final name = subject['subjectName']?.toString() ?? subject['title']?.toString() ?? 'Subject';
        final batch = subject['className']?.toString() ?? '';
        rows.add({
          'id': subject['id'],
          'title': batch.isEmpty ? name : '$batch · $name',
        });
      }
    } catch (err) {
      loadError = errorText(err);
    }
    if (rows.isEmpty) {
      try {
        final courses = await ref.read(apiProvider).courses();
        final details = await Future.wait(courses.map((course) => ref.read(apiProvider).course(course['id'].toString())));
        for (final course in details) {
          for (final item in course['subjects'] as List? ?? []) {
            final subject = Map<String, dynamic>.from(item as Map);
            rows.add({
              'id': subject['id'],
              'title': '${course['title']} · ${subject['title']}',
            });
          }
        }
        if (rows.isNotEmpty) loadError = null;
      } catch (_) {}
    }
    if (isAdmin(ref.read(sessionProvider).role)) {
      try {
        teachers = await ref.read(apiProvider).users(role: 'TEACHER');
        teacherId = teachers.isEmpty ? null : teachers.first['id']?.toString();
      } catch (err) {
        loadError ??= errorText(err);
        teachers = [];
        teacherId = null;
      }
    }
    if (!mounted) return;
    setState(() {
      subjects = rows;
      subjectId = rows.isEmpty ? null : rows.first['id']?.toString();
      error = rows.isEmpty ? loadError : null;
      loading = false;
    });
  }

  Future<void> _save() async {
    FocusManager.instance.primaryFocus?.unfocus();
    await Future<void>.delayed(const Duration(milliseconds: 80));
    if (!mounted) return;
    title.text = WebTextSync.valueFor(label: 'Class title', isRequired: true) ?? title.text;
    className.text = WebTextSync.valueFor(label: 'Class (e.g. Class 10)') ?? className.text;
    sectionName.text = WebTextSync.valueFor(label: 'Section') ?? sectionName.text;
    topic.text = WebTextSync.valueFor(label: 'Topic') ?? topic.text;
    description.text = WebTextSync.valueFor(label: 'Description') ?? description.text;
    if (subjectId == null || title.text.trim().isEmpty) {
      setState(() => error = 'Enter a title and choose a subject.');
      return;
    }
    if (selection == 'SELECTED') {
      setState(() => error = 'Choose All eligible students, or assign specific students after scheduling.');
      return;
    }
    final admin = isAdmin(ref.read(sessionProvider).role);
    if (admin && (teacherId == null || teacherId!.isEmpty)) {
      setState(() => error = teachers.isEmpty ? 'Create a teacher account first.' : 'Choose the teacher who will host this class.');
      return;
    }
    try {
      await ref.read(apiProvider).scheduleClass({
        'subjectId': subjectId,
        'title': title.text.trim(),
        'topic': topic.text.trim(),
        'description': description.text.trim(),
        'className': className.text.trim(),
        'sectionName': sectionName.text.trim(),
        'accessType': accessType,
        'studentSelection': selection,
        'recordingEnabled': recording,
        'startAt': start.toUtc().toIso8601String(),
        'endAt': end.toUtc().toIso8601String(),
        if (admin && teacherId != null) 'teacherId': teacherId,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (err) {
      setState(() => error = errorText(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: 20, right: 20, top: 8, bottom: 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Create live class', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            if (loading) const LinearProgressIndicator(),
            if (error != null) Text(error!, style: const TextStyle(color: AppColors.error)),
            AppTextField(label: 'Class title', controller: title, isRequired: true),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: subjectId,
              decoration: const InputDecoration(labelText: 'Subject'),
              items: [
                for (final row in subjects)
                  DropdownMenuItem(value: row['id'].toString(), child: Text(row['title']?.toString() ?? 'Subject')),
              ],
              onChanged: subjects.isEmpty ? null : (value) => setState(() => subjectId = value),
            ),
            if (isAdmin(ref.watch(sessionProvider).role)) ...[
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: teacherId,
                decoration: const InputDecoration(labelText: 'Teacher'),
                items: [
                  for (final teacher in teachers)
                    DropdownMenuItem(
                      value: teacher['id']?.toString(),
                      child: Text(teacher['fullName']?.toString() ?? teacher['email']?.toString() ?? 'Teacher'),
                    ),
                ],
                onChanged: teachers.isEmpty ? null : (value) => setState(() => teacherId = value),
              ),
            ],
            AppTextField(label: 'Class (e.g. Class 10)', controller: className),
            AppTextField(label: 'Section', controller: sectionName),
            AppTextField(label: 'Topic', controller: topic),
            AppTextField(label: 'Description', controller: description, maxLines: 2),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: accessType,
              decoration: const InputDecoration(labelText: 'Access type'),
              items: const [
                DropdownMenuItem(value: 'PAID', child: Text('Paid / enrolled')),
                DropdownMenuItem(value: 'FREE', child: Text('Free course')),
                DropdownMenuItem(value: 'SCHOOL', child: Text('School enrolled')),
              ],
              onChanged: (value) => setState(() => accessType = value ?? 'PAID'),
            ),
            DropdownButtonFormField<String>(
              value: selection,
              decoration: const InputDecoration(labelText: 'Students'),
              items: const [
                DropdownMenuItem(value: 'ALL', child: Text('All eligible students')),
                DropdownMenuItem(value: 'SELECTED', child: Text('Selected students only')),
              ],
              onChanged: (value) => setState(() => selection = value ?? 'ALL'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Enable recording'),
              value: recording,
              onChanged: (value) => setState(() => recording = value),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Start'),
              subtitle: Text(formatWhen(start.toIso8601String())),
              onTap: () async {
                final next = await _pickDateTime(start);
                if (next != null) setState(() => start = next);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('End'),
              subtitle: Text(formatWhen(end.toIso8601String())),
              onTap: () async {
                final next = await _pickDateTime(end);
                if (next != null) setState(() => end = next);
              },
            ),
            FilledButton(onPressed: _save, child: const Text('Schedule live class')),
          ],
        ),
      ),
    );
  }

  Future<DateTime?> _pickDateTime(DateTime initial) async {
    final date = await showDatePicker(context: context, initialDate: initial, firstDate: DateTime.now().subtract(const Duration(days: 1)), lastDate: DateTime.now().add(const Duration(days: 365)));
    if (date == null || !mounted) return null;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(initial));
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }
}

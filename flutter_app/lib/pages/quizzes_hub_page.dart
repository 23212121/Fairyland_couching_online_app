import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../theme/student_coach_theme.dart';
import '../widgets.dart';

/// Lists quizzes from enrolled/assigned subjects so Khelo Quiz actually works.
class QuizzesHubPage extends ConsumerStatefulWidget {
  const QuizzesHubPage({super.key, this.embedded = false, this.title = 'Khelo Quiz'});

  final bool embedded;
  final String title;

  @override
  ConsumerState<QuizzesHubPage> createState() => _QuizzesHubPageState();
}

class _QuizzesHubPageState extends ConsumerState<QuizzesHubPage> {
  List<Map<String, dynamic>> rows = [];
  List<Map<String, dynamic>> subjects = [];
  bool loading = true;
  String? error;

  bool get staff {
    final role = ref.read(sessionProvider).role;
    return isAdmin(role) || role == 'TEACHER';
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = rows.isEmpty;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      final loaded = await api.allQuizzes();
      final subjectRows = <Map<String, dynamic>>[];
      if (staff) {
        final courses = isAdmin(ref.read(sessionProvider).role) ? await api.courses() : await api.myCourses();
        for (final course in courses) {
          final id = course['id']?.toString();
          if (id == null) continue;
          try {
            final detail = await api.course(id);
            for (final item in (detail['subjects'] as List? ?? [])) {
              final subject = Map<String, dynamic>.from(item as Map);
              subjectRows.add({
                ...subject,
                'courseTitle': detail['title'] ?? course['title'],
              });
            }
          } catch (_) {}
        }
      }
      if (!mounted) return;
      setState(() {
        rows = loaded;
        subjects = subjectRows;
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

  Future<void> _create() async {
    if (subjects.isEmpty) {
      showMessage(context, 'Add a subject to a course first, then create a quiz.');
      return;
    }
    String? subjectId = subjects.first['id']?.toString();
    final picked = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Create quiz'),
        content: AppDropdownField<String>(
          label: 'Subject',
          value: subjectId,
          isExpanded: true,
          prefixIconData: Icons.menu_book_outlined,
          items: [
            for (final subject in subjects)
              DropdownMenuItem(
                value: subject['id'].toString(),
                child: Text(
                  '${subject['title'] ?? 'Subject'} · ${subject['courseTitle'] ?? ''}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (value) => subjectId = value,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(context, subjectId),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    await context.push('/quiz-form?subjectId=$picked');
    await load();
  }

  void _open(Map<String, dynamic> row) {
    final id = row['id']?.toString();
    if (id == null) return;
    final role = ref.read(sessionProvider).role;
    if (role == 'STUDENT') {
      context.push('/quiz/$id');
    } else {
      context.push('/quiz/$id/results');
    }
  }

  Widget _body() {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (error != null) return EmptyView(title: error!);
    if (rows.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: 320,
            child: EmptyView(
              title: staff ? 'No quizzes yet' : 'No quiz for you yet',
              detail: staff
                  ? 'Create a quiz on a subject. Enrolled students can play it from Khelo Quiz.'
                  : 'When your teacher publishes a quiz for your course, it shows here. You can also open Tests and use the Quizzes tab.',
            ),
          ),
        ],
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      itemCount: rows.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final row = rows[index];
        final status = row['attemptStatus']?.toString() ?? '';
        final submitted = status == 'SUBMITTED';
        return Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: CircleAvatar(
              backgroundColor: StudentCoachColors.statTests.withValues(alpha: 0.14),
              child: const Icon(Icons.quiz_outlined, color: StudentCoachColors.statTests),
            ),
            title: Text(row['title']?.toString() ?? 'Quiz', style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(
              [
                row['subjectTitle'] ?? row['courseTitle'] ?? '',
                '${row['timeLimitMinutes'] ?? '—'} min',
                if (submitted) 'Score ${row['score'] ?? '—'} / ${row['total'] ?? '—'}',
                if (!submitted) '${formatWhen(row['openAt'])} – ${formatWhen(row['closeAt'])}',
              ].where((part) => part.toString().trim().isNotEmpty).join(' · '),
            ),
            trailing: TextButton(
              onPressed: () => _open(row),
              child: Text(staff ? 'Results' : (submitted ? 'Review' : 'Start')),
            ),
            onTap: () => _open(row),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final body = ColoredBox(color: StudentCoachColors.pageBg, child: _body());
    if (widget.embedded) {
      return Column(
        children: [
          if (staff)
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: TextButton.icon(onPressed: _create, icon: const Icon(Icons.add), label: const Text('New quiz')),
              ),
            ),
          Expanded(child: body),
        ],
      );
    }
    return Scaffold(
      appBar: fairylandAppBar(
        context,
        title: widget.title,
        actions: [
          if (staff) IconButton(tooltip: 'New quiz', onPressed: _create, icon: const Icon(Icons.add)),
        ],
      ),
      body: RefreshIndicator(onRefresh: load, child: body),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../widgets.dart';
import 'student_home_dashboard.dart';

class ClassesPage extends ConsumerStatefulWidget {
  const ClassesPage({super.key});

  @override
  ConsumerState<ClassesPage> createState() => _ClassesPageState();
}

class _ClassesPageState extends ConsumerState<ClassesPage> {
  List<Map<String, dynamic>> classes = [];
  late DateTime selectedDay;
  bool loading = true;
  String? error;

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  void initState() {
    super.initState();
    selectedDay = _dateOnly(DateTime.now());
    load();
  }

  static DateTime _dateOnly(DateTime value) => DateTime(value.year, value.month, value.day);

  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> load() async {
    setState(() {
      loading = classes.isEmpty;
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
              ...Map<String, dynamic>.from(item),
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

  List<DateTime> _dateStrip() {
    final today = _dateOnly(DateTime.now());
    return List.generate(12, (index) => today.add(Duration(days: index - 2)));
  }

  _ClassUiStatus _statusFor(Map<String, dynamic> item, DateTime now) {
    final start = _parseLocal(item['startAt']);
    final end = _parseLocal(item['endAt']);
    if (start == null || end == null) return _ClassUiStatus.upcoming;
    if (!now.isBefore(start) && !now.isAfter(end)) return _ClassUiStatus.live;
    if (now.isBefore(start)) return _ClassUiStatus.upcoming;
    return _ClassUiStatus.completed;
  }

  static DateTime? _parseLocal(dynamic value) {
    final parsed = DateTime.tryParse(value?.toString() ?? '');
    return parsed?.toLocal();
  }

  static String _timeRange(Map<String, dynamic> item) {
    final start = _parseLocal(item['startAt']);
    final end = _parseLocal(item['endAt']);
    if (start == null || end == null) return '';
    return '${_clock(start)} - ${_clock(end)}';
  }

  static String _clock(DateTime dt) {
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final minute = dt.minute.toString().padLeft(2, '0');
    final suffix = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $suffix';
  }

  List<Map<String, dynamic>> _classesForSelectedDay() {
    final now = DateTime.now();
    final filtered = classes.where((item) {
      final start = _parseLocal(item['startAt']);
      if (start == null) return false;
      return _sameDay(_dateOnly(start), selectedDay);
    }).toList();

    filtered.sort((a, b) {
      final sa = _statusFor(a, now);
      final sb = _statusFor(b, now);
      if (sa == _ClassUiStatus.live && sb != _ClassUiStatus.live) return -1;
      if (sb == _ClassUiStatus.live && sa != _ClassUiStatus.live) return 1;
      return a['startAt'].toString().compareTo(b['startAt'].toString());
    });
    return filtered;
  }

  void _openDetails(Map<String, dynamic> item) {
    final subject = item['subjectTitle']?.toString() ?? 'Subject';
    final topic = item['title']?.toString() ?? 'Class';
    final course = item['courseTitle']?.toString() ?? '';
    final status = _statusFor(item, DateTime.now());
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(subject, style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(topic, style: Theme.of(ctx).textTheme.bodyLarge?.copyWith(color: const Color(0xFF64748B))),
              if (course.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(course, style: Theme.of(ctx).textTheme.bodyMedium),
              ],
              const SizedBox(height: 12),
              Text(_timeRange(item), style: Theme.of(ctx).textTheme.titleMedium?.copyWith(color: StudentCoachColors.link, fontWeight: FontWeight.w700)),
              Text(formatWhen(item['startAt']), style: Theme.of(ctx).textTheme.bodySmall?.copyWith(color: const Color(0xFF94A3B8))),
              const SizedBox(height: 20),
              if (status == _ClassUiStatus.live)
                FilledButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _join(item);
                  },
                  style: FilledButton.styleFrom(backgroundColor: StudentCoachColors.join, padding: const EdgeInsets.symmetric(vertical: 14)),
                  child: const Text('Join live class'),
                )
              else
                OutlinedButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(status == _ClassUiStatus.upcoming ? 'Class not started yet' : 'Class ended'),
                ),
            ],
          ),
        );
      },
    );
  }

  void _join(Map<String, dynamic> item) {
    final title = item['title']?.toString() ?? 'Live class';
    context.push('/live/${item['id']}', extra: title);
  }

  @override
  Widget build(BuildContext context) {
    final dayItems = _classesForSelectedDay();
    final now = DateTime.now();
    final today = _dateOnly(now);

    return ColoredBox(
      color: StudentCoachColors.pageBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 88,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              itemCount: _dateStrip().length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final day = _dateStrip()[index];
                final selected = _sameDay(day, selectedDay);
                final isToday = _sameDay(day, today);
                final weekday = isToday ? 'Today' : _weekdays[day.weekday - 1];
                final dateLabel = '${_months[day.month - 1]} ${day.day}';
                return Material(
                  color: selected ? StudentCoachColors.header : Colors.white,
                  elevation: selected ? 0 : 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: selected ? StudentCoachColors.header : const Color(0xFFE5E7EB)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => setState(() => selectedDay = day),
                    child: SizedBox(
                      width: 76,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            weekday,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: selected ? Colors.white : const Color(0xFF64748B),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            dateLabel,
                            style: TextStyle(
                              fontSize: 12,
                              color: selected ? Colors.white.withValues(alpha: 0.92) : const Color(0xFF94A3B8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE5E7EB)),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator(color: StudentCoachColors.header))
                : error != null
                    ? EmptyView(title: error!)
                    : RefreshIndicator(
                        color: StudentCoachColors.header,
                        onRefresh: load,
                        child: dayItems.isEmpty
                            ? ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                children: const [
                                  SizedBox(height: 120),
                                  EmptyView(title: 'No classes on this day', detail: 'Pick another date or check your enrolled courses.'),
                                ],
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                                itemCount: dayItems.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 14),
                                itemBuilder: (context, index) {
                                  final item = dayItems[index];
                                  final status = _statusFor(item, now);
                                  return _LiveClassListCard(
                                    item: item,
                                    status: status,
                                    timeLabel: _timeRange(item),
                                    onJoin: () => _join(item),
                                    onDetails: () => _openDetails(item),
                                  );
                                },
                              ),
                      ),
          ),
        ],
      ),
    );
  }
}

enum _ClassUiStatus { live, upcoming, completed }

class _LiveClassListCard extends StatelessWidget {
  const _LiveClassListCard({
    required this.item,
    required this.status,
    required this.timeLabel,
    required this.onJoin,
    required this.onDetails,
  });

  final Map<String, dynamic> item;
  final _ClassUiStatus status;
  final String timeLabel;
  final VoidCallback onJoin;
  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) {
    final subject = item['subjectTitle']?.toString() ?? 'Subject';
    final topic = item['title']?.toString() ?? 'Live session';
    final host = _hostLabel(item);
    final theme = _SubjectTheme.forTitle(subject);

    final isLive = status == _ClassUiStatus.live;
    final isUpcoming = status == _ClassUiStatus.upcoming;

    return Material(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFFE5E7EB))),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _SubjectIconBox(theme: theme, showLiveDot: isLive),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(subject, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
                      const SizedBox(height: 4),
                      Text(topic, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: const Color(0xFF64748B))),
                      const SizedBox(height: 6),
                      Text(
                        timeLabel,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700, color: StudentCoachColors.link),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 16,
                            backgroundColor: theme.color.withValues(alpha: 0.15),
                            child: Icon(Icons.person_outline, size: 18, color: theme.color),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(host, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (isLive)
                  FilledButton(
                    onPressed: onJoin,
                    style: FilledButton.styleFrom(
                      backgroundColor: StudentCoachColors.join,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                    ),
                    child: const Text('Join'),
                  )
                else if (isUpcoming)
                  OutlinedButton(
                    onPressed: onDetails,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: StudentCoachColors.join,
                      side: const BorderSide(color: StudentCoachColors.join),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                    ),
                    child: const Text('View\nDetails', textAlign: TextAlign.center),
                  )
                else
                  OutlinedButton(
                    onPressed: onDetails,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF94A3B8),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                    ),
                    child: const Text('Ended'),
                  ),
              ],
            ),
          ),
          if (isUpcoming)
            Positioned(
              top: 12,
              right: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFEDE9FE),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text('Upcoming', style: TextStyle(color: StudentCoachColors.join, fontWeight: FontWeight.w700, fontSize: 11)),
              ),
            ),
        ],
      ),
    );
  }

  static String _hostLabel(Map<String, dynamic> item) {
    final course = item['courseTitle']?.toString() ?? '';
    if (course.isNotEmpty) return '$course · Teacher';
    return 'Your teacher';
  }
}

class _SubjectIconBox extends StatelessWidget {
  const _SubjectIconBox({required this.theme, required this.showLiveDot});

  final _SubjectTheme theme;
  final bool showLiveDot;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: theme.color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(theme.icon, color: theme.color, size: 28),
        ),
        if (showLiveDot)
          Positioned(
            top: -6,
            left: -4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, size: 6, color: Colors.white),
                  SizedBox(width: 4),
                  Text('LIVE', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _SubjectTheme {
  const _SubjectTheme(this.color, this.icon);

  final Color color;
  final IconData icon;

  static _SubjectTheme forTitle(String title) {
    final lower = title.toLowerCase();
    if (lower.contains('math')) {
      return const _SubjectTheme(Color(0xFF3B82F6), Icons.calculate_outlined);
    }
    if (lower.contains('sci') || lower.contains('chem') || lower.contains('phys')) {
      return const _SubjectTheme(Color(0xFF0EA5E9), Icons.science_outlined);
    }
    if (lower.contains('english') || lower.contains('hindi')) {
      return const _SubjectTheme(Color(0xFFF97316), Icons.menu_book_outlined);
    }
    if (lower.contains('social') || lower.contains('history') || lower.contains('geo')) {
      return const _SubjectTheme(Color(0xFF22C55E), Icons.public_outlined);
    }
    return const _SubjectTheme(StudentCoachColors.header, Icons.school_outlined);
  }
}

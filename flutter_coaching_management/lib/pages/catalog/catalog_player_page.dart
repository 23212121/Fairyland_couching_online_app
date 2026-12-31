import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../api.dart';
import '../../session.dart';
import '../../video_player_page.dart';
import '../../widgets.dart';
import 'catalog_embed.dart';
import 'catalog_format.dart';

class CatalogPlayerPage extends ConsumerStatefulWidget {
  const CatalogPlayerPage({super.key, required this.lessonId, this.title});

  final String lessonId;
  final String? title;

  @override
  ConsumerState<CatalogPlayerPage> createState() => _CatalogPlayerPageState();
}

class _CatalogPlayerPageState extends ConsumerState<CatalogPlayerPage> {
  static const _bg = Color(0xFF071018);
  static const _card = Color(0xFF101A27);
  static const _line = Color(0xFF1C3340);
  static const _accent = Color(0xFF22C55E);
  static const _muted = Color(0xFF94A3B8);

  Map<String, dynamic>? play;
  Map<String, dynamic>? course;
  String? error;
  bool loading = true;
  String? openChapterId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant CatalogPlayerPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lessonId != widget.lessonId) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      loading = play == null;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      final loaded = await api.catalogPlay(widget.lessonId);
      Map<String, dynamic>? detail;
      final courseId = loaded['courseId']?.toString();
      if (courseId != null && courseId.isNotEmpty) {
        try {
          detail = await api.catalogCourse(courseId);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        play = loaded;
        course = detail;
        openChapterId = loaded['chapterId']?.toString() ?? _chapterIdForLesson(detail, widget.lessonId);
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

  String? _chapterIdForLesson(Map<String, dynamic>? detail, String lessonId) {
    if (detail == null) return null;
    for (final chapter in catalogChapters(detail)) {
      for (final lesson in catalogLessonsOf(chapter)) {
        if (lesson['id']?.toString() == lessonId) return chapter['id']?.toString();
      }
    }
    return null;
  }

  List<Map<String, dynamic>> get _chapters {
    final detail = course;
    if (detail == null) return const [];
    final chapters = [
      for (final chapter in catalogChapters(detail))
        {
          ...chapter,
          'lessons': catalogLessonsOf(chapter),
        },
    ];
    final loose = catalogLooseLessons(detail);
    if (loose.isNotEmpty) {
      chapters.add({
        'id': 'ungrouped',
        'title': 'Other lessons',
        'lessons': loose,
      });
    }
    return chapters;
  }

  List<Map<String, dynamic>> get _allLessons {
    return [
      for (final chapter in _chapters) ...catalogLessonsOf(chapter),
    ];
  }

  Map<String, dynamic>? get _currentLesson {
    for (final lesson in _allLessons) {
      if (lesson['id']?.toString() == widget.lessonId) return lesson;
    }
    return null;
  }

  Map<String, dynamic>? get _nextLesson {
    final lessons = _allLessons;
    final index = lessons.indexWhere((lesson) => lesson['id']?.toString() == widget.lessonId);
    if (index < 0) return null;
    for (var i = index + 1; i < lessons.length; i++) {
      if (lessons[i]['locked'] != true) return lessons[i];
    }
    return null;
  }

  Future<void> _openLink(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) showMessage(context, 'Could not open this link');
    }
  }

  Future<void> _markWatched() async {
    if (ref.read(sessionProvider).role != 'STUDENT') return;
    try {
      await ref.read(apiProvider).catalogProgress(widget.lessonId, completed: true);
      final courseId = play?['courseId']?.toString();
      if (courseId != null && courseId.isNotEmpty) {
        final detail = await ref.read(apiProvider).catalogCourse(courseId);
        if (mounted) setState(() => course = detail);
      }
    } catch (_) {}
  }

  void _openLesson(Map<String, dynamic> lesson) {
    if (lesson['locked'] == true) {
      showMessage(context, 'Buy this course to watch the lecture');
      return;
    }
    final id = lesson['id']?.toString();
    if (id == null || id == widget.lessonId) return;
    context.go('/content/lesson/$id', extra: lesson['title']?.toString());
  }

  @override
  Widget build(BuildContext context) {
    final title = play?['title']?.toString() ?? widget.title ?? 'Lecture';
    if (loading) {
      return const ColoredBox(
        color: _bg,
        child: Center(child: CircularProgressIndicator(color: _accent)),
      );
    }
    if (error != null) {
      return ColoredBox(
        color: _bg,
        child: EmptyView(title: error!),
      );
    }

    final card = catalogCard(course ?? {});
    final courseTitle = card['title']?.toString() ?? 'Course';
    final description = play?['description']?.toString() ?? _currentLesson?['description']?.toString() ?? '';
    final wide = MediaQuery.sizeOf(context).width >= 1100;

    return ColoredBox(
      color: _bg,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Online Video Lessons',
                  style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800),
                ),
              ),
              Text(courseTitle, style: const TextStyle(color: _muted, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 16),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 7, child: _lessonColumn(title, description)),
                const SizedBox(width: 16),
                SizedBox(width: 340, child: _curriculumCard()),
              ],
            )
          else ...[
            _lessonColumn(title, description),
            const SizedBox(height: 16),
            _curriculumCard(),
          ],
        ],
      ),
    );
  }

  Widget _lessonColumn(String title, String description) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _playerCard(title),
        const SizedBox(height: 14),
        _infoCard(title, description),
        const SizedBox(height: 18),
        const Text(
          'Your Learning Progress',
          style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        _progressRow(),
      ],
    );
  }

  Widget _playerCard(String title) {
    final source = play?['sourceType']?.toString() ?? 'LINK';
    final url = play?['playUrl']?.toString() ?? '';
    final linkLesson = source == 'LINK' || url.toLowerCase().contains('.pdf');
    return Container(
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Row(
              children: [
                const Icon(Icons.school_outlined, color: _accent, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          AspectRatio(
            aspectRatio: 16 / 9,
            child: url.isEmpty
                ? const Center(child: Text('This lesson has no video or file link', style: TextStyle(color: _muted)))
                : source == 'UPLOAD'
                    ? S3MediaPlayerPage(
                        key: ValueKey(widget.lessonId),
                        title: title,
                        playUrl: url,
                        accessToken: ref.read(sessionProvider).accessToken,
                        embedded: true,
                        onCompleted: _markWatched,
                      )
                    : linkLesson
                        ? Center(
                            child: FilledButton.icon(
                              onPressed: () => _openLink(url),
                              icon: const Icon(Icons.open_in_new),
                              label: const Text('Open PDF or link'),
                            ),
                          )
                        : CatalogEmbed(url: url, title: title),
          ),
        ],
      ),
    );
  }

  Widget _infoCard(String title, String description) {
    final next = _nextLesson;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                if (description.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(description, style: const TextStyle(color: _muted, height: 1.4)),
                ],
              ],
            ),
          ),
          if (next != null) ...[
            const SizedBox(width: 12),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: const Color(0xFF052E16),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              ),
              onPressed: () => _openLesson(next),
              child: const Text('NEXT LESSON', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _progressRow() {
    final card = catalogCard(course ?? {});
    final lessons = _allLessons;
    final completed = lessons.where((lesson) => lesson['completed'] == true).length;
    final total = lessons.isEmpty ? ((card['videoCount'] as num?)?.toInt() ?? 0) : lessons.length;
    final percent = total == 0
        ? ((card['progressPercent'] as num?)?.toInt() ?? 0)
        : ((completed / total) * 100).round();
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = constraints.maxWidth < 760;
        final cards = [
          _progressCard(
            child: Column(
              children: [
                const Text('Overall Progress', style: TextStyle(color: _muted, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                SizedBox(
                  width: 120,
                  height: 120,
                  child: CustomPaint(
                    painter: _RingPainter(percent / 100),
                    child: Center(
                      child: Text('$percent%', style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          _progressCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Lessons Completed: $completed/$total', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                const SizedBox(height: 16),
                SizedBox(
                  height: 110,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < math.min(_chapters.length, 8); i++)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: _chapterBar(_chapters[i], i),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _progressCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Chapter Performance', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                for (final chapter in _chapters.take(3)) ...[
                  Text(chapter['title']?.toString() ?? 'Chapter', style: const TextStyle(color: _muted, fontSize: 12)),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: _chapterRatio(chapter),
                      minHeight: 8,
                      color: _accent,
                      backgroundColor: const Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        ];
        if (stacked) {
          return Column(
            children: [
              for (final cardWidget in cards) ...[cardWidget, const SizedBox(height: 12)],
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              Expanded(child: cards[i]),
              if (i < cards.length - 1) const SizedBox(width: 12),
            ],
          ],
        );
      },
    );
  }

  Widget _chapterBar(Map<String, dynamic> chapter, int index) {
    final ratio = _chapterRatio(chapter);
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: FractionallySizedBox(
              heightFactor: ratio.clamp(0.08, 1),
              widthFactor: 0.7,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: _accent,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text('${index + 1}', style: const TextStyle(color: _muted, fontSize: 11)),
      ],
    );
  }

  double _chapterRatio(Map<String, dynamic> chapter) {
    final lessons = catalogLessonsOf(chapter);
    if (lessons.isEmpty) return 0;
    final done = lessons.where((lesson) => lesson['completed'] == true).length;
    return done / lessons.length;
  }

  Widget _progressCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line),
      ),
      child: child,
    );
  }

  Widget _curriculumCard() {
    final card = catalogCard(course ?? {});
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Course Curriculum', style: TextStyle(color: _muted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(
            card['title']?.toString() ?? 'Course',
            style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          const Text('Chapters', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (_chapters.isEmpty)
            const Text('No chapters yet', style: TextStyle(color: _muted))
          else
            for (var i = 0; i < _chapters.length; i++) _chapterTile(_chapters[i], i),
        ],
      ),
    );
  }

  Widget _chapterTile(Map<String, dynamic> chapter, int index) {
    final id = chapter['id']?.toString() ?? '$index';
    final lessons = catalogLessonsOf(chapter);
    final done = lessons.where((lesson) => lesson['completed'] == true).length;
    final open = openChapterId == id || lessons.any((lesson) => lesson['id']?.toString() == widget.lessonId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFF0C1622),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: open ? _accent.withValues(alpha: 0.7) : _line),
        ),
        child: Column(
          children: [
            ListTile(
              dense: true,
              title: Text(
                '${index + 1}. ${chapter['title'] ?? 'Chapter'} ($done/${lessons.length})',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
              ),
              trailing: Icon(open ? Icons.expand_less : Icons.expand_more, color: _muted),
              onTap: () => setState(() => openChapterId = open && openChapterId == id ? null : id),
            ),
            if (open)
              for (var i = 0; i < lessons.length; i++) _lessonTile(lessons[i], i),
          ],
        ),
      ),
    );
  }

  Widget _lessonTile(Map<String, dynamic> lesson, int index) {
    final current = lesson['id']?.toString() == widget.lessonId;
    final completed = lesson['completed'] == true;
    final locked = lesson['locked'] == true;
    final status = locked
        ? 'Locked'
        : current
            ? 'In Progress'
            : completed
                ? 'Completed'
                : 'Ready';
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: Material(
        color: current ? const Color(0xFF123024) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: ListTile(
          dense: true,
          onTap: () => _openLesson(lesson),
          title: Text(
            '${(index + 1).toString().padLeft(2, '0')}: ${lesson['title'] ?? 'Lesson'}',
            style: TextStyle(
              color: current ? _accent : Colors.white,
              fontWeight: current ? FontWeight.w800 : FontWeight.w600,
              fontSize: 13,
            ),
          ),
          subtitle: Text(status, style: TextStyle(color: current ? _accent : _muted, fontSize: 12)),
          trailing: Icon(
            locked
                ? Icons.lock_outline
                : current
                    ? Icons.play_circle_fill
                    : completed
                        ? Icons.check_circle
                        : Icons.play_circle_outline,
            color: locked ? _muted : _accent,
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.value);

  final double value;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 8;
    final track = Paint()
      ..color = const Color(0xFF1E293B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    final fill = Paint()
      ..color = const Color(0xFF22C55E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, track);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * value.clamp(0, 1),
      false,
      fill,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) => oldDelegate.value != value;
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../theme/student_coach_theme.dart';
import '../../widgets.dart';
import 'catalog_dialogs.dart';
import 'catalog_format.dart';
import 'student_course_cards.dart';

class CatalogCoursePage extends ConsumerStatefulWidget {
  const CatalogCoursePage({super.key, required this.courseId, this.manage = false});

  final String courseId;
  final bool manage;

  @override
  ConsumerState<CatalogCoursePage> createState() => _CatalogCoursePageState();
}

class _CatalogCoursePageState extends ConsumerState<CatalogCoursePage> {
  Map<String, dynamic>? detail;
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = detail == null;
      error = null;
    });
    try {
      final loaded = await ref.read(apiProvider).catalogCourse(widget.courseId);
      if (!mounted) return;
      setState(() {
        detail = loaded;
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

  Map<String, dynamic> get card => catalogCard(detail ?? {});

  bool get entitled => detail?['entitled'] == true;

  List<Map<String, dynamic>> _studentLessons(List<Map<String, dynamic>> lessons) {
    final role = ref.read(sessionProvider).role;
    final manage = isAdmin(role) || role == 'TEACHER';
    if (manage || entitled) return lessons;
    return [
      for (final lesson in lessons)
        if (lesson['preview'] == true && lesson['locked'] != true) lesson,
    ];
  }

  List<Map<String, dynamic>> _visibleChapters() {
    return [
      for (final chapter in catalogChapters(detail ?? {}))
        if (_studentLessons(catalogLessonsOf(chapter)).isNotEmpty || (isAdmin(ref.read(sessionProvider).role) || ref.read(sessionProvider).role == 'TEACHER'))
          {
            ...chapter,
            'lessons': _studentLessons(catalogLessonsOf(chapter)),
            'videoCount': _studentLessons(catalogLessonsOf(chapter)).length,
          },
    ];
  }

  List<Map<String, dynamic>> _visibleChaptersFor(String? subjectId) {
    return [
      for (final chapter in _visibleChapters())
        if (subjectId == null || chapter['subjectId']?.toString() == subjectId) chapter,
    ];
  }

  Widget _chapterBlock(Map<String, dynamic> chapter, bool manage) {
    return _ChapterBlock(
      chapter: chapter,
      manage: manage,
      onPlay: playLesson,
      onAddVideo: manage
          ? () async {
              if (await showAddLessonDialog(
                context,
                ref,
                courseId: widget.courseId,
                chapterId: chapter['id']?.toString(),
                chapters: catalogChapters(detail!),
              )) {
                await load();
              }
            }
          : null,
      onBulk: manage
          ? () async {
              if (await showBulkLessonsDialog(context, ref, courseId: widget.courseId, chapterId: chapter['id']?.toString())) {
                await load();
              }
            }
          : null,
      onDeleteLesson: manage
          ? (id) async {
              try {
                await ref.read(apiProvider).deleteCatalogLesson(id);
                await load();
              } catch (err) {
                if (mounted) showMessage(context, errorText(err));
              }
            }
          : null,
    );
  }

  List<Map<String, dynamic>> _visibleLooseLessons() => _studentLessons(catalogLooseLessons(detail ?? {}));

  int _visibleVideoCount() {
    var count = _visibleLooseLessons().length;
    for (final chapter in _visibleChapters()) {
      count += catalogLessonsOf(chapter).length;
    }
    return count;
  }

  Future<void> buy() async {
    try {
      if (card['free'] == true) {
        await ref.read(apiProvider).enrollFreeCourse(widget.courseId);
        if (mounted) {
          showMessage(context, 'Course unlocked');
          await load();
        }
        return;
      }
      if (!mounted) return;
      await context.push('/content/course/${widget.courseId}/pay');
      await load();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  Future<void> playLesson(Map<String, dynamic> lesson) async {
    if (lesson['locked'] == true) {
      showMessage(context, 'Buy this course to watch the lecture');
      return;
    }
    await context.push('/content/lesson/${lesson['id']}', extra: lesson['title']?.toString());
    if (mounted) await load();
  }

  Future<void> openLesson(String lessonId, String? title) async {
    await context.push('/content/lesson/$lessonId', extra: title);
    if (mounted) await load();
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(sessionProvider).role;
    final staff = isAdmin(role) || role == 'TEACHER';
    final manage = staff && (widget.manage || role != 'STUDENT');
    return Scaffold(
      backgroundColor: StudentCoachColors.pageBg,
      appBar: fairylandAppBar(
        context,
        title: card['title']?.toString() ?? 'Course',
        actions: [
          if (staff && !widget.manage)
            TextButton(
              onPressed: () => context.push('/content/course/${widget.courseId}/manage'),
              child: const Text('Manage'),
            ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: error!)
              : RefreshIndicator(
                  onRefresh: load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: CoachLayout.pagePadding(context),
                    children: [
                      _Header(
                        card: card,
                        entitled: entitled,
                        manage: manage,
                        visibleVideoCount: _visibleVideoCount(),
                        onBuy: buy,
                        onContinue: () async {
                          final lessonId = detail?['continueLessonId']?.toString();
                          if (lessonId != null && lessonId.isNotEmpty) {
                            await openLesson(lessonId, detail?['continueLessonTitle']?.toString());
                            return;
                          }
                          final chapters = catalogChapters(detail ?? {});
                          for (final chapter in chapters) {
                            final lessons = catalogLessonsOf(chapter);
                            if (lessons.isNotEmpty) {
                              await playLesson(lessons.first);
                              return;
                            }
                          }
                        },
                        onApprove: () async {
                          try {
                            await ref.read(apiProvider).approveCatalogCourse(widget.courseId);
                            if (!mounted) return;
                            showMessage(context, 'Course published');
                            await load();
                          } catch (err) {
                            if (mounted) showMessage(context, errorText(err));
                          }
                        },
                        admin: isAdmin(role),
                      ),
                      const SizedBox(height: 12),
                      if (entitled && detail?['continueLessonId'] != null)
                        _ContinueCard(
                          title: detail?['continueLessonTitle']?.toString() ?? 'Continue',
                          onResume: () => openLesson(detail!['continueLessonId'].toString(), detail?['continueLessonTitle']?.toString()),
                        ),
                      if (manage) ...[
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (isAdmin(role))
                              FilledButton.tonalIcon(
                                onPressed: () async {
                                  await context.push('/coaching/manage-subjects/new?courseId=${widget.courseId}');
                                  if (mounted) await load();
                                },
                                icon: const Icon(Icons.menu_book_outlined),
                                label: const Text('Add subject'),
                              ),
                            FilledButton.tonalIcon(
                              onPressed: () async {
                                if (await showAddChapterDialog(
                                  context,
                                  ref,
                                  widget.courseId,
                                  subjects: [
                                    for (final subject in catalogCourseSubjects(detail ?? {}))
                                      if (subject['active'] != false) subject,
                                  ],
                                )) {
                                  await load();
                                }
                              },
                              icon: const Icon(Icons.create_new_folder_outlined),
                              label: const Text('Add chapter'),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: () async {
                                if (await showAddLessonDialog(context, ref, courseId: widget.courseId, chapters: catalogChapters(detail!))) {
                                  await load();
                                }
                              },
                              icon: const Icon(Icons.video_call_outlined),
                              label: const Text('Add video'),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: () async {
                                if (await showBulkLessonsDialog(context, ref, courseId: widget.courseId)) await load();
                              },
                              icon: const Icon(Icons.library_add_outlined),
                              label: const Text('Bulk videos'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                      ],
                      if (!manage && !entitled)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 12),
                          child: Text(
                            'Free preview videos are listed below. Buy this course to unlock every paid lecture.',
                            style: TextStyle(color: Color(0xFF64748B)),
                          ),
                        ),
                      if (catalogCourseSubjects(detail ?? {}).isNotEmpty)
                        for (final subject in catalogCourseSubjects(detail ?? {})) ...[
                          Padding(
                            padding: const EdgeInsets.only(top: 8, bottom: 8),
                            child: Text(
                              subject['title']?.toString() ?? 'Subject',
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                            ),
                          ),
                          for (final chapter in _visibleChaptersFor(subject['id']?.toString()))
                            _chapterBlock(chapter, manage),
                        ]
                      else
                        for (final chapter in _visibleChapters())
                          _chapterBlock(chapter, manage),
                      if (_visibleLooseLessons().isNotEmpty)
                        _ChapterBlock(
                          chapter: {'title': 'Course videos', 'lessons': _visibleLooseLessons(), 'videoCount': _visibleLooseLessons().length},
                          manage: manage,
                          onPlay: playLesson,
                          onAddVideo: manage
                              ? () async {
                                  if (await showAddLessonDialog(context, ref, courseId: widget.courseId, chapters: catalogChapters(detail!))) {
                                    await load();
                                  }
                                }
                              : null,
                        ),
                    ],
                  ),
                ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.card,
    required this.entitled,
    required this.manage,
    required this.visibleVideoCount,
    required this.onBuy,
    required this.onContinue,
    required this.onApprove,
    required this.admin,
  });

  final Map<String, dynamic> card;
  final bool entitled;
  final bool manage;
  final int visibleVideoCount;
  final VoidCallback onBuy;
  final VoidCallback onContinue;
  final VoidCallback onApprove;
  final bool admin;

  @override
  Widget build(BuildContext context) {
    final banner = card['bannerUrl']?.toString();
    final access = card['access']?.toString();
    final pending = card['approvalStatus'] == 'PENDING';
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CourseBanner(url: banner),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    card['title']?.toString() ?? 'Course',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: CoachLayout.isPhone(context) ? 18 : 20),
                  ),
                ),
                if (manage)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      pending ? 'Pending' : (card['published'] == true ? 'Published' : 'Draft'),
                      style: TextStyle(color: pending ? const Color(0xFF9A3412) : const Color(0xFF15803D), fontSize: 12),
                    ),
                    backgroundColor: pending ? const Color(0xFFFFEDD5) : const Color(0xFFDCFCE7),
                    side: BorderSide.none,
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              entitled || manage
                  ? '${card['videoCount'] ?? visibleVideoCount} videos · ${card['chapterCount'] ?? 0} chapters · ${card['free'] == true ? 'Free' : money(card['priceInr'])}'
                  : '$visibleVideoCount free video${visibleVideoCount == 1 ? '' : 's'} · buy to unlock all lectures · ${card['free'] == true ? 'Free' : money(card['priceInr'])}',
              style: const TextStyle(color: Color(0xFF64748B)),
            ),
            if (card['teacherName'] != null) Text('Teacher: ${card['teacherName']}', style: const TextStyle(color: Color(0xFF475569))),
            if (card['validityDays'] != null) Text('Validity: ${card['validityDays']} days from purchase', style: const TextStyle(color: Color(0xFF64748B), fontSize: 13)),
            if ((card['description'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(card['description'].toString()),
            ],
            const SizedBox(height: 12),
            if (admin && pending)
              SizedBox(width: double.infinity, child: FilledButton(onPressed: onApprove, child: const Text('Approve & publish'))),
            if (!manage && entitled) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(20)),
                child: const Text('Purchased', style: TextStyle(color: Color(0xFF15803D), fontWeight: FontWeight.w700, fontSize: 12)),
              ),
              const SizedBox(height: 12),
              LinearProgressIndicator(
                value: (((card['progressPercent'] as num?)?.toInt() ?? 0) / 100).clamp(0, 1),
                minHeight: 8,
                borderRadius: BorderRadius.circular(8),
                backgroundColor: const Color(0xFFE2E8F0),
              ),
              const SizedBox(height: 6),
              Text(
                '${card['progressPercent'] ?? 0}% complete · ${card['completedVideos'] ?? 0} of ${card['videoCount'] ?? 0} videos',
                style: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0F172A),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                  ),
                  onPressed: access == 'ACTIVE' || access == null ? onContinue : null,
                  child: Text(access == 'NOT_STARTED' ? 'Starts soon' : 'Continue Learning'),
                ),
              ),
            ],
            if (!manage && !entitled)
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: onBuy,
                  child: Text(access == 'ENDED' ? 'Renew course' : (card['free'] == true ? 'Enroll free' : 'Buy Course')),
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

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({required this.title, required this.onResume});
  final String title;
  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: ListTile(
          leading: const CircleAvatar(child: Icon(Icons.play_arrow)),
          title: const Text('Continue Watching'),
          subtitle: Text(title),
          trailing: CoachLayout.isPhone(context)
              ? IconButton(onPressed: onResume, icon: const Icon(Icons.play_arrow))
              : FilledButton.tonal(onPressed: onResume, child: const Text('Resume')),
        ),
      ),
    );
  }
}

class _ChapterBlock extends StatelessWidget {
  const _ChapterBlock({
    required this.chapter,
    required this.manage,
    required this.onPlay,
    this.onAddVideo,
    this.onBulk,
    this.onDeleteLesson,
  });

  final Map<String, dynamic> chapter;
  final bool manage;
  final void Function(Map<String, dynamic> lesson) onPlay;
  final VoidCallback? onAddVideo;
  final VoidCallback? onBulk;
  final Future<void> Function(String id)? onDeleteLesson;

  @override
  Widget build(BuildContext context) {
    final lessons = catalogLessonsOf(chapter);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: ExpansionTile(
          initiallyExpanded: true,
          title: Text(chapter['title']?.toString() ?? 'Chapter', style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text('${chapter['videoCount'] ?? lessons.length} Videos'),
          children: [
            for (final lesson in lessons)
              ListTile(
                leading: Icon(lesson['locked'] == true ? Icons.lock_outline : Icons.play_circle_outline, color: lesson['preview'] == true ? const Color(0xFF15803D) : null),
                title: Text(lesson['title']?.toString() ?? 'Video'),
                subtitle: Text([
                  catalogDuration(lesson['durationSeconds']),
                  if (lesson['sourceType']?.toString() == 'LINK') 'Link',
                  if (lesson['preview'] == true) 'Preview',
                  lesson['status']?.toString() ?? '',
                ].where((part) => part.isNotEmpty).join(' · ')),
                trailing: manage
                    ? PopupMenuButton<String>(
                        onSelected: (value) async {
                          if (value == 'delete') await onDeleteLesson?.call(lesson['id'].toString());
                          if (value == 'play') onPlay(lesson);
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'play', child: Text('Play')),
                          PopupMenuItem(value: 'delete', child: Text('Delete')),
                        ],
                      )
                    : Text(catalogDuration(lesson['durationSeconds']), style: const TextStyle(color: Color(0xFF64748B))),
                onTap: () => onPlay(lesson),
              ),
            if (manage)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: OutlinedButton.icon(
                  onPressed: onAddVideo,
                  icon: const Icon(Icons.add),
                  label: const Text('Add Video'),
                ),
              ),
            if (manage && onBulk != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: TextButton(onPressed: onBulk, child: const Text('Bulk upload links')),
              ),
          ],
        ),
      ),
    );
  }
}

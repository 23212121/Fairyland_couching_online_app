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

  void playLesson(Map<String, dynamic> lesson) {
    if (lesson['locked'] == true) {
      showMessage(context, 'Buy this course to watch the lecture');
      return;
    }
    context.push('/content/lesson/${lesson['id']}', extra: lesson['title']?.toString());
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
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Material(
                      color: StudentCoachColors.pageBg,
                      child: Padding(
                        padding: CoachLayout.pagePadding(context).copyWith(bottom: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _Header(
                              card: card,
                              entitled: entitled,
                              manage: manage,
                              onBuy: buy,
                              onContinue: () {
                                final lessonId = detail?['continueLessonId']?.toString();
                                if (lessonId != null && lessonId.isNotEmpty) {
                                  context.push('/content/lesson/$lessonId', extra: detail?['continueLessonTitle']);
                                  return;
                                }
                                final chapters = catalogChapters(detail ?? {});
                                for (final chapter in chapters) {
                                  final lessons = catalogLessonsOf(chapter);
                                  if (lessons.isNotEmpty) {
                                    playLesson(lessons.first);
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
                            }, admin: isAdmin(role)),
                            const SizedBox(height: 12),
                            if (entitled && detail?['continueLessonId'] != null)
                              _ContinueCard(
                                title: detail?['continueLessonTitle']?.toString() ?? 'Continue',
                                onResume: () => context.push('/content/lesson/${detail!['continueLessonId']}', extra: detail?['continueLessonTitle']),
                              ),
                            if (manage) ...[
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  FilledButton.tonalIcon(
                                    onPressed: () async {
                                      if (await showAddChapterDialog(context, ref, widget.courseId)) await load();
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
                          ],
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: load,
                        child: ListView(
                          padding: CoachLayout.pagePadding(context).copyWith(top: 12),
                          children: [
                            for (final chapter in catalogChapters(detail!))
                              _ChapterBlock(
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
                              ),
                            if (catalogLooseLessons(detail!).isNotEmpty)
                              _ChapterBlock(
                                chapter: {'title': 'Course videos', 'lessons': catalogLooseLessons(detail!), 'videoCount': catalogLooseLessons(detail!).length},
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
                    ),
                  ],
                ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.card,
    required this.entitled,
    required this.manage,
    required this.onBuy,
    required this.onContinue,
    required this.onApprove,
    required this.admin,
  });

  final Map<String, dynamic> card;
  final bool entitled;
  final bool manage;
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
              '${card['videoCount'] ?? 0} videos · ${card['chapterCount'] ?? 0} chapters · ${card['free'] == true ? 'Free' : money(card['priceInr'])}',
              style: const TextStyle(color: Color(0xFF64748B)),
            ),
            if (card['teacherName'] != null) Text('Teacher: ${card['teacherName']}', style: const TextStyle(color: Color(0xFF475569))),
            if (card['validityDays'] != null) Text('Validity: ${card['validityDays']} days from purchase', style: const TextStyle(color: Color(0xFF64748B), fontSize: 13)),
            if ((card['description'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: CoachLayout.courseContentMaxHeight),
                child: SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: Text(card['description'].toString()),
                ),
              ),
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
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: CoachLayout.courseContentMaxHeight),
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: Column(
                  children: [
                    for (final lesson in lessons)
                      ListTile(
                leading: Icon(lesson['locked'] == true ? Icons.lock_outline : Icons.play_circle_outline, color: lesson['preview'] == true ? const Color(0xFF15803D) : null),
                title: Text(lesson['title']?.toString() ?? 'Video'),
                subtitle: Text([
                  catalogDuration(lesson['durationSeconds']),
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
                  ],
                ),
              ),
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

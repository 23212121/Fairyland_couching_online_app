import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../api.dart';
import '../../session.dart';
import '../../video_player_page.dart';
import '../../widgets.dart';
import '../../widgets/fairyland_video_frame.dart';
import 'catalog_embed.dart';

class CatalogPlayerPage extends ConsumerStatefulWidget {
  const CatalogPlayerPage({super.key, required this.lessonId, this.title});

  final String lessonId;
  final String? title;

  @override
  ConsumerState<CatalogPlayerPage> createState() => _CatalogPlayerPageState();
}

class _CatalogPlayerPageState extends ConsumerState<CatalogPlayerPage> {
  Map<String, dynamic>? play;
  String? error;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final loaded = await ref.read(apiProvider).catalogPlay(widget.lessonId);
      if (!mounted) return;
      setState(() {
        play = loaded;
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

  Future<void> _openLink(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) showMessage(context, 'Could not open this link');
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = play?['title']?.toString() ?? widget.title ?? 'Lecture';
    if (loading) {
      return Scaffold(appBar: fairylandAppBar(context, title: title), body: const Center(child: CircularProgressIndicator()));
    }
    if (error != null) {
      return Scaffold(appBar: fairylandAppBar(context, title: title), body: EmptyView(title: error!));
    }
    final source = play?['sourceType']?.toString() ?? 'LINK';
    final url = play?['playUrl']?.toString() ?? '';
    final student = ref.watch(sessionProvider).role == 'STUDENT';
    Future<void> markWatched() async {
      if (!student) return;
      try {
        await ref.read(apiProvider).catalogProgress(widget.lessonId, completed: true);
      } catch (_) {}
    }
    if (source == 'UPLOAD') {
      return S3MediaPlayerPage(
        title: title,
        playUrl: url,
        accessToken: ref.read(sessionProvider).accessToken,
        onCompleted: student ? markWatched : null,
      );
    }
    final linkLesson = source == 'LINK' || url.toLowerCase().contains('.pdf');
    return Scaffold(
      appBar: fairylandAppBar(context, title: title, actions: [
        if (url.isNotEmpty)
          IconButton(
            tooltip: 'Open link',
            onPressed: () => _openLink(url),
            icon: const Icon(Icons.open_in_new),
          ),
        if (student)
          IconButton(
            tooltip: 'Done',
            onPressed: () async {
              await markWatched();
              if (context.mounted) context.pop();
            },
            icon: const Icon(Icons.check),
          ),
      ]),
      body: Column(
        children: [
          Expanded(
            child: url.isEmpty
                ? const EmptyView(title: 'This lesson has no video or file link')
                : linkLesson
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.picture_as_pdf_outlined, size: 56, color: Theme.of(context).colorScheme.primary),
                              const SizedBox(height: 16),
                              Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
                              const SizedBox(height: 8),
                              const Text('This lesson opens as a PDF or external link.', textAlign: TextAlign.center),
                              const SizedBox(height: 20),
                              FilledButton.icon(
                                onPressed: () => _openLink(url),
                                icon: const Icon(Icons.open_in_new),
                                label: const Text('Open PDF or link'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView(
                        padding: EdgeInsets.symmetric(
                          horizontal: FairylandVideoLayout.usesFixedFrame(FairylandVideoLayout.deviceFor(MediaQuery.sizeOf(context).width)) ? 16 : 0,
                          vertical: 16,
                        ),
                        children: [
                          FairylandVideoFrame(
                            builder: (_) => CatalogEmbed(url: url, title: title),
                          ),
                        ],
                      ),
          ),
          if (student)
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton(
                  onPressed: () async {
                    await markWatched();
                    if (context.mounted) context.pop();
                  },
                  child: const Text('Mark as watched'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

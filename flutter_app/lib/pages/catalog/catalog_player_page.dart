import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../session.dart';
import '../../video_player_page.dart';
import '../../widgets.dart';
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
      );
    }
    return Scaffold(
      appBar: fairylandAppBar(context, title: title, actions: [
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
          Expanded(child: CatalogEmbed(url: url, title: title)),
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

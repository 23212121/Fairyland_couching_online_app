import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../session.dart';
import '../widgets.dart';
import 'downloads_page.dart';
import 'support_chat_page.dart';

class MenuScaffold extends StatelessWidget {
  const MenuScaffold({super.key, required this.title, required this.body});
  final String title;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    return FairylandPageScaffold(title: title, body: body);
  }
}

class DownloadsMenuPage extends StatelessWidget {
  const DownloadsMenuPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const MenuScaffold(title: 'Downloads', body: DownloadsPage());
  }
}

class SavedItemsPage extends ConsumerStatefulWidget {
  const SavedItemsPage({super.key});

  @override
  ConsumerState<SavedItemsPage> createState() => _SavedItemsPageState();
}

class _SavedItemsPageState extends ConsumerState<SavedItemsPage> {
  static const _key = 'saved_course_ids';
  List<Map<String, dynamic>> courses = [];
  Set<String> saved = {};
  String? error;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final ids = prefs.getStringList(_key) ?? [];
      final loaded = await ref.read(apiProvider).courses();
      if (!mounted) return;
      setState(() {
        saved = ids.toSet();
        courses = loaded;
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

  Future<void> toggle(String id) async {
    final next = {...saved};
    if (!next.add(id)) next.remove(id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, next.toList());
    if (mounted) setState(() => saved = next);
  }

  @override
  Widget build(BuildContext context) {
    final items = courses.where((course) => saved.contains(course['id'].toString())).toList();
    return MenuScaffold(
      title: 'Saved Items',
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: error!)
              : ListView(
                  children: [
                    if (items.isEmpty) const EmptyView(title: 'No saved items', detail: 'Save a course from the list below.'),
                    for (final course in courses)
                      ListTile(
                        title: Text(course['title']?.toString() ?? 'Course'),
                        subtitle: Text(saved.contains(course['id'].toString()) ? 'Saved' : 'Not saved'),
                        trailing: IconButton(
                          icon: Icon(saved.contains(course['id'].toString()) ? Icons.bookmark : Icons.bookmark_outline),
                          onPressed: () => toggle(course['id'].toString()),
                        ),
                        onTap: () => context.push('/course/${course['id']}'),
                      ),
                  ],
                ),
    );
  }
}

class CourseMenuPage extends ConsumerStatefulWidget {
  const CourseMenuPage({super.key, required this.title, required this.detail, this.enrolledOnly = false});
  final String title;
  final String detail;
  final bool enrolledOnly;

  @override
  ConsumerState<CourseMenuPage> createState() => _CourseMenuPageState();
}

class _CourseMenuPageState extends ConsumerState<CourseMenuPage> {
  late Future<List<Map<String, dynamic>>> future = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    final api = ref.read(apiProvider);
    final courses = widget.enrolledOnly ? await api.myCourses() : await api.courses();
    return courses;
  }

  @override
  Widget build(BuildContext context) {
    return MenuScaffold(
      title: widget.title,
      body: FutureBuilder(
        future: future,
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError) return EmptyView(title: errorText(snapshot.error!));
          final courses = snapshot.data!;
          if (courses.isEmpty) return EmptyView(title: 'Nothing here yet', detail: widget.detail);
          return ListView(
            children: [
              Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 0), child: Text(widget.detail)),
              for (final course in courses)
                ListTile(
                  title: Text(course['title']?.toString() ?? 'Course'),
                  subtitle: Text(course['description']?.toString() ?? ''),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/course/${course['id']}'),
                ),
            ],
          );
        },
      ),
    );
  }
}

class AskDoubtPage extends ConsumerStatefulWidget {
  const AskDoubtPage({super.key});

  @override
  ConsumerState<AskDoubtPage> createState() => _AskDoubtPageState();
}

class _AskDoubtPageState extends ConsumerState<AskDoubtPage> {
  final text = TextEditingController();
  List<Map<String, dynamic>> courses = [];
  String? courseId;
  String? error;
  bool loading = true;
  bool sending = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final loaded = await ref.read(apiProvider).myCourses();
      if (!mounted) return;
      setState(() {
        courses = loaded;
        courseId = loaded.isEmpty ? null : loaded.first['id'].toString();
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

  Future<void> send() async {
    final body = text.text.trim();
    if (courseId == null || body.isEmpty) {
      showMessage(context, 'Choose a course and write your doubt');
      return;
    }
    setState(() => sending = true);
    try {
      await ref.read(apiProvider).sendMessage(courseId!, body);
      text.clear();
      if (mounted) showMessage(context, 'Doubt sent to the course chat');
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MenuScaffold(
      title: 'Ask Doubt',
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: error!)
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (courses.isEmpty)
                      const Text('Join a course before asking a doubt.')
                    else
                      AppDropdownField<String>(
                        label: 'Course',
                        value: courseId,
                        prefixIconData: Icons.menu_book_outlined,
                        items: [
                          for (final course in courses)
                            DropdownMenuItem(value: course['id'].toString(), child: Text(course['title']?.toString() ?? 'Course')),
                        ],
                        onChanged: (value) => setState(() => courseId = value),
                      ),
                    const AppFormFieldGap(),
                    AppTextField(label: 'Your doubt', controller: text, minLines: 3, maxLines: 6, prefixIconData: Icons.help_outline),
                    const SizedBox(height: 12),
                    FilledButton(onPressed: sending ? null : send, child: const Text('Send')),
                  ],
                ),
    );
  }
}

class WishlistPage extends ConsumerStatefulWidget {
  const WishlistPage({super.key});

  @override
  ConsumerState<WishlistPage> createState() => _WishlistPageState();
}

class _WishlistPageState extends ConsumerState<WishlistPage> {
  static const _key = 'wishlist_course_ids';
  List<Map<String, dynamic>> courses = [];
  Set<String> wished = {};
  String? error;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final loaded = await ref.read(apiProvider).courses();
      if (!mounted) return;
      setState(() {
        wished = (prefs.getStringList(_key) ?? []).toSet();
        courses = loaded;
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

  Future<void> toggle(String id) async {
    final next = {...wished};
    if (!next.add(id)) next.remove(id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, next.toList());
    if (mounted) setState(() => wished = next);
  }

  @override
  Widget build(BuildContext context) {
    return MenuScaffold(
      title: 'Wishlist',
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: error!)
              : ListView(
                  children: [
                    if (courses.where((course) => wished.contains(course['id'].toString())).isEmpty)
                      const EmptyView(title: 'Wishlist is empty', detail: 'Tap the heart on a course to keep it here.'),
                    for (final course in courses)
                      ListTile(
                        title: Text(course['title']?.toString() ?? 'Course'),
                        trailing: IconButton(
                          icon: Icon(wished.contains(course['id'].toString()) ? Icons.favorite : Icons.favorite_outline),
                          onPressed: () => toggle(course['id'].toString()),
                        ),
                        onTap: () => context.push('/course/${course['id']}'),
                      ),
                  ],
                ),
    );
  }
}

class DigitalOmrPage extends StatefulWidget {
  const DigitalOmrPage({super.key});

  @override
  State<DigitalOmrPage> createState() => _DigitalOmrPageState();
}

class _DigitalOmrPageState extends State<DigitalOmrPage> {
  static const options = ['A', 'B', 'C', 'D'];
  final answers = List<String?>.filled(10, null);

  @override
  Widget build(BuildContext context) {
    return MenuScaffold(
      title: 'Digital OMR',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Mark one bubble for each question. Open a subject quiz when you are ready to submit.'),
          const SizedBox(height: 12),
          for (var i = 0; i < answers.length; i++)
            ListTile(
              title: Text('Question ${i + 1}'),
              subtitle: Wrap(
                spacing: 8,
                children: [
                  for (final option in options)
                    ChoiceChip(
                      label: Text(option),
                      selected: answers[i] == option,
                      onSelected: (_) => setState(() => answers[i] = option),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class HelpdeskPage extends StatelessWidget {
  const HelpdeskPage({super.key});

  @override
  Widget build(BuildContext context) => const SupportDeskPage();
}

class ScanQrPage extends StatefulWidget {
  const ScanQrPage({super.key});

  @override
  State<ScanQrPage> createState() => _ScanQrPageState();
}

class _ScanQrPageState extends State<ScanQrPage> {
  final code = TextEditingController();

  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }

  void open() {
    final value = code.text.trim();
    if (value.isEmpty) {
      showMessage(context, 'Enter the course code from the QR');
      return;
    }
    context.push('/course/$value');
  }

  @override
  Widget build(BuildContext context) {
    return MenuScaffold(
      title: 'Scan QR code',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Icon(Icons.qr_code_2, size: 96),
          const SizedBox(height: 12),
          const Text('Point a course QR at this screen later, or type the course code printed with it.'),
          const SizedBox(height: 12),
          AppTextField(label: 'Course code', controller: code, prefixIconData: Icons.qr_code_2),
          const SizedBox(height: 12),
          FilledButton(onPressed: open, child: const Text('Open course')),
        ],
      ),
    );
  }
}

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  late final TextEditingController server;

  @override
  void initState() {
    super.initState();
    server = TextEditingController(text: ref.read(sessionProvider).apiBase);
  }

  @override
  void dispose() {
    server.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MenuScaffold(
      title: 'Settings',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppTextField(label: 'Server address', controller: server, prefixIconData: Icons.dns_outlined, helperText: 'API base URL for this device'),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () async {
              await ref.read(sessionProvider).setApiBase(server.text);
              if (context.mounted) showMessage(context, 'Server address saved');
            },
            child: const Text('Save'),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => ref.read(apiProvider).logout(),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../theme/app_theme.dart';

enum NoticePanelTab { inbox, general, archived }

enum NoticePageTab { all, tasks, archived }

class NoticeItem {
  NoticeItem(Map<String, dynamic> raw, {this.kind = 'NOTICE'})
      : id = raw['id']?.toString() ?? '',
        title = raw['title']?.toString() ?? 'Notification',
        body = raw['body']?.toString() ?? '',
        read = raw['read'] == true,
        type = (raw['type'] ?? raw['audience'] ?? 'NOTICE').toString().toUpperCase(),
        createdAt = raw['createdAt'],
        author = raw['createdByName']?.toString() ?? '',
        referenceId = raw['referenceId']?.toString() ?? '';

  final String id;
  final String title;
  final String body;
  final bool read;
  final String type;
  final dynamic createdAt;
  final String author;
  final String kind;
  final String referenceId;

  bool get isAnnouncement => kind == 'ANNOUNCEMENT' || type == 'ANNOUNCEMENT';
  bool get isTask {
    const tasks = {'VIDEO', 'CLASS', 'CLASS_REMINDER', 'CLASS_LIVE', 'LEAVE', 'REQUEST', 'ACCESS', 'ASSIGNMENT', 'QUIZ', 'PAYMENT'};
    return tasks.contains(type);
  }

  String get actor {
    if (author.trim().isNotEmpty) return author.trim();
    final words = title.trim().split(RegExp(r'\s+'));
    if (words.length >= 3 && _actionVerbs.any((verb) => title.toLowerCase().contains(verb))) {
      return words.first;
    }
    return _typeActor(type);
  }

  String get actionText {
    final name = actor;
    if (title.toLowerCase().startsWith(name.toLowerCase())) {
      return title.substring(name.length).trim();
    }
    return title;
  }

  String get sourceLabel {
    if (isAnnouncement) return 'Announcement';
    switch (type) {
      case 'VIDEO':
        return 'Videos';
      case 'CLASS':
      case 'CLASS_REMINDER':
      case 'CLASS_LIVE':
        return 'Classes';
      case 'LEAVE':
        return 'Leave';
      case 'PAYMENT':
        return 'Payments';
      case 'QUIZ':
        return 'Tests';
      case 'WELCOME':
        return 'Fairyland';
      default:
        return 'Inbox';
    }
  }

  Color get avatarColor {
    const palette = [
      Color(0xFF0E6B56),
      Color(0xFF2563EB),
      Color(0xFFB8893A),
      Color(0xFF7C3AED),
      Color(0xFF0F766E),
      Color(0xFFE77D66),
    ];
    final seed = actor.isEmpty ? type : actor;
    return palette[seed.codeUnits.fold<int>(0, (sum, c) => sum + c) % palette.length];
  }

  String get initial {
    final source = actor.trim().isNotEmpty ? actor : title;
    return source.isEmpty ? 'N' : source.substring(0, 1).toUpperCase();
  }

  bool get showAcceptDecline =>
      type == 'LEAVE' || type == 'REQUEST' || type == 'ACCESS' || type == 'SHARE';

  bool get showReply => type == 'CHAT' || type == 'COMMENT' || title.toLowerCase().contains('mention');

  bool get showOpen => type == 'VIDEO' || type == 'CLASS' || type == 'CLASS_REMINDER' || type == 'CLASS_LIVE' || type == 'QUIZ';

  static const _actionVerbs = [
    'edited',
    'mentioned',
    'shared',
    'left a comment',
    'asked',
    'changed',
    'published',
    'scheduled',
  ];

  static String _typeActor(String type) {
    switch (type) {
      case 'ANNOUNCEMENT':
        return 'Announcement';
      case 'VIDEO':
        return 'Video library';
      case 'CLASS':
      case 'CLASS_REMINDER':
      case 'CLASS_LIVE':
        return 'Class';
      case 'PAYMENT':
        return 'Accounts';
      case 'WELCOME':
        return 'Fairyland';
      case 'LEAVE':
        return 'HR';
      case 'QUIZ':
        return 'Tests';
      default:
        return 'Fairyland';
    }
  }
}

Future<List<NoticeItem>> loadNoticeItems(Api api) async {
  var noticesRaw = <Map<String, dynamic>>[];
  var announcementsRaw = <Map<String, dynamic>>[];
  try {
    noticesRaw = await api.notifications();
  } catch (_) {}
  try {
    announcementsRaw = await api.announcements();
  } catch (_) {}
  final notices = [
    for (final row in noticesRaw) NoticeItem(row),
  ];
  final announcements = [
    for (final row in announcementsRaw) NoticeItem(row, kind: 'ANNOUNCEMENT'),
  ];
  final seen = {for (final item in notices) item.id};
  final merged = [
    ...notices,
    ...announcements.where((item) => item.id.isEmpty || !seen.contains(item.id)),
  ];
  merged.sort((a, b) {
    final left = DateTime.tryParse(a.createdAt?.toString() ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);
    final right = DateTime.tryParse(b.createdAt?.toString() ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);
    return right.compareTo(left);
  });
  return merged;
}

class NotificationBellButton extends ConsumerStatefulWidget {
  const NotificationBellButton({
    super.key,
    this.light = false,
    this.onViewAll,
  });

  final bool light;
  final VoidCallback? onViewAll;

  @override
  ConsumerState<NotificationBellButton> createState() => _NotificationBellButtonState();
}

class _NotificationBellButtonState extends ConsumerState<NotificationBellButton> {
  int unread = 0;
  Timer? _badgeClock;

  @override
  void initState() {
    super.initState();
    _refreshBadge();
    _badgeClock = Timer.periodic(const Duration(seconds: 5), (_) => _refreshBadge());
  }

  @override
  void dispose() {
    _badgeClock?.cancel();
    super.dispose();
  }

  Future<void> _refreshBadge() async {
    try {
      final notes = await ref.read(apiProvider).notifications();
      if (!mounted) return;
      setState(() => unread = notes.where((n) => n['read'] != true).length);
    } catch (_) {}
  }

  Future<void> _open() async {
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.12),
      builder: (context) => _NotificationDropdownDialog(
        lightHeader: widget.light,
        onViewAll: () {
          Navigator.pop(context);
          if (widget.onViewAll != null) {
            widget.onViewAll!();
          } else {
            context.go('/home?tab=inbox');
          }
        },
        onChanged: _refreshBadge,
      ),
    );
    if (mounted) _refreshBadge();
  }

  @override
  Widget build(BuildContext context) {
    final iconColor = widget.light ? Colors.white : AppColors.ink;
    return IconButton(
      tooltip: 'Notifications',
      onPressed: _open,
      icon: Badge(
        isLabelVisible: unread > 0,
        backgroundColor: const Color(0xFFE11D48),
        label: Text(unread > 99 ? '99+' : '$unread'),
        child: Icon(Icons.notifications_none_outlined, color: iconColor),
      ),
    );
  }
}

class _NotificationDropdownDialog extends ConsumerStatefulWidget {
  const _NotificationDropdownDialog({
    required this.onViewAll,
    required this.onChanged,
    this.lightHeader = false,
  });

  final VoidCallback onViewAll;
  final VoidCallback onChanged;
  final bool lightHeader;

  @override
  ConsumerState<_NotificationDropdownDialog> createState() => _NotificationDropdownDialogState();
}

class _NotificationDropdownDialogState extends ConsumerState<_NotificationDropdownDialog> {
  List<NoticeItem> items = [];
  bool loading = true;
  NoticePanelTab tab = NoticePanelTab.inbox;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = items.isEmpty);
    try {
      final loaded = await loadNoticeItems(ref.read(apiProvider));
      if (!mounted) return;
      setState(() {
        items = loaded;
        loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => loading = false);
    }
  }

  List<NoticeItem> get filtered {
    switch (tab) {
      case NoticePanelTab.inbox:
        return items.where((item) => !item.read && !item.isAnnouncement).toList();
      case NoticePanelTab.general:
        return items.where((item) => item.isAnnouncement || item.type == 'WELCOME').toList();
      case NoticePanelTab.archived:
        return items.where((item) => item.read).toList();
    }
  }

  int get inboxCount => items.where((item) => !item.read && !item.isAnnouncement).length;
  int get generalCount => items.where((item) => item.isAnnouncement || item.type == 'WELCOME').length;

  Future<void> _markAll() async {
    final unread = items.where((item) => !item.read && item.id.isNotEmpty && !item.isAnnouncement);
    for (final item in unread) {
      try {
        await ref.read(apiProvider).markRead(item.id);
      } catch (_) {}
    }
    widget.onChanged();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final panelWidth = width < 440 ? width - 24 : 400.0;
    return Align(
      alignment: Alignment.topRight,
      child: Padding(
        padding: const EdgeInsets.only(top: 56, right: 12),
        child: Material(
          color: Colors.white,
          elevation: 16,
          shadowColor: const Color(0x33000000),
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            width: panelWidth,
            height: 560,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 12, 8),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text('Notifications', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink)),
                      ),
                      TextButton(
                        onPressed: inboxCount == 0 ? null : _markAll,
                        child: const Text('Mark all as read'),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    children: [
                      _PanelTab(
                        label: 'Inbox',
                        count: inboxCount,
                        selected: tab == NoticePanelTab.inbox,
                        onTap: () => setState(() => tab = NoticePanelTab.inbox),
                      ),
                      _PanelTab(
                        label: 'General',
                        count: generalCount,
                        selected: tab == NoticePanelTab.general,
                        onTap: () => setState(() => tab = NoticePanelTab.general),
                      ),
                      _PanelTab(
                        label: 'Archived',
                        selected: tab == NoticePanelTab.archived,
                        onTap: () => setState(() => tab = NoticePanelTab.archived),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Notification settings',
                        onPressed: () {
                          Navigator.pop(context);
                          context.push('/menu/settings');
                        },
                        icon: const Icon(Icons.settings_outlined, size: 20, color: AppColors.helper),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: loading
                      ? const Center(child: CircularProgressIndicator())
                      : filtered.isEmpty
                          ? const Center(
                              child: Padding(
                                padding: EdgeInsets.all(24),
                                child: Text('No notifications in this tab', textAlign: TextAlign.center, style: TextStyle(color: AppColors.helper)),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              itemCount: filtered.length,
                              separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
                              itemBuilder: (context, index) {
                                final item = filtered[index];
                                return _DropdownNoticeTile(
                                  item: item,
                                  onOpen: () => _openItem(item),
                                  onAccept: () => _decide(item, true),
                                  onDecline: () => _decide(item, false),
                                );
                              },
                            ),
                ),
                const Divider(height: 1),
                TextButton(
                  onPressed: widget.onViewAll,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text('View all notifications'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openItem(NoticeItem item) async {
    if (!item.read && item.id.isNotEmpty && !item.isAnnouncement) {
      try {
        await ref.read(apiProvider).markRead(item.id);
      } catch (_) {}
    }
    if (!mounted) return;
    Navigator.pop(context);
    _routeFor(context, item);
    widget.onChanged();
  }

  Future<void> _decide(NoticeItem item, bool accept) async {
    if (item.id.isNotEmpty && !item.isAnnouncement) {
      try {
        await ref.read(apiProvider).markRead(item.id);
      } catch (_) {}
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(accept ? 'Accepted' : 'Declined')));
    widget.onChanged();
    await _load();
  }
}

class _PanelTab extends StatelessWidget {
  const _PanelTab({required this.label, required this.selected, required this.onTap, this.count});

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primary : AppColors.helper;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          children: [
            Text(label, style: TextStyle(color: color, fontWeight: selected ? FontWeight.w800 : FontWeight.w600)),
            if (count != null && count! > 0) ...[
              const SizedBox(width: 6),
              Text('$count', style: TextStyle(color: color, fontWeight: FontWeight.w800)),
            ],
          ],
        ),
      ),
    );
  }
}

class _DropdownNoticeTile extends StatelessWidget {
  const _DropdownNoticeTile({
    required this.item,
    required this.onOpen,
    required this.onAccept,
    required this.onDecline,
  });

  final NoticeItem item;
  final VoidCallback onOpen;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onOpen,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: item.avatarColor.withValues(alpha: 0.16),
              child: Text(item.initial, style: TextStyle(color: item.avatarColor, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: item.actor, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                        if (item.actionText.isNotEmpty)
                          TextSpan(text: ' ${item.actionText}', style: const TextStyle(color: AppColors.label, fontWeight: FontWeight.w500)),
                      ],
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (item.body.trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      item.body,
                      style: const TextStyle(color: AppColors.label, fontSize: 13, height: 1.35),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    '${formatRelative(item.createdAt)} • ${item.sourceLabel}',
                    style: const TextStyle(color: AppColors.helper, fontSize: 12),
                  ),
                  if (item.showAcceptDecline) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        OutlinedButton(
                          onPressed: onDecline,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.ink,
                            side: const BorderSide(color: AppColors.border),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            minimumSize: const Size(0, 36),
                          ),
                          child: const Text('Decline'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: onAccept,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            minimumSize: const Size(0, 36),
                          ),
                          child: const Text('Accept'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (!item.read)
              const Padding(
                padding: EdgeInsets.only(left: 8, top: 8),
                child: CircleAvatar(radius: 5, backgroundColor: AppColors.primary),
              ),
          ],
        ),
      ),
    );
  }
}

class NotificationsPageBody extends ConsumerStatefulWidget {
  const NotificationsPageBody({
    super.key,
    this.onOpenVideos,
    this.canCompose = false,
    this.onCompose,
    this.pageColor,
  });

  final VoidCallback? onOpenVideos;
  final bool canCompose;
  final VoidCallback? onCompose;
  final Color? pageColor;

  @override
  ConsumerState<NotificationsPageBody> createState() => _NotificationsPageBodyState();
}

class _NotificationsPageBodyState extends ConsumerState<NotificationsPageBody> {
  List<NoticeItem> items = [];
  bool loading = true;
  String? error;
  NoticePageTab tab = NoticePageTab.all;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = items.isEmpty;
      error = null;
    });
    try {
      final loaded = await loadNoticeItems(ref.read(apiProvider));
      if (!mounted) return;
      setState(() {
        items = loaded;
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

  List<NoticeItem> get filtered {
    switch (tab) {
      case NoticePageTab.all:
        return items;
      case NoticePageTab.tasks:
        return items.where((item) => item.isTask && !item.read).toList();
      case NoticePageTab.archived:
        return items.where((item) => item.read).toList();
    }
  }

  int get unreadCount => items.where((item) => !item.read).length;

  Future<void> _open(NoticeItem item) async {
    if (!item.read && item.id.isNotEmpty && !item.isAnnouncement) {
      try {
        await ref.read(apiProvider).markRead(item.id);
      } catch (_) {}
    }
    if (!mounted) return;
    _routeFor(context, item, onOpenVideos: widget.onOpenVideos);
    await _load();
  }

  Future<void> _decide(NoticeItem item, bool accept) async {
    if (item.id.isNotEmpty && !item.isAnnouncement) {
      try {
        await ref.read(apiProvider).markRead(item.id);
      } catch (_) {}
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(accept ? 'Accepted' : 'Declined')));
    await _load();
  }

  Future<void> _markAll() async {
    for (final item in items.where((row) => !row.read && row.id.isNotEmpty && !row.isAnnouncement)) {
      try {
        await ref.read(apiProvider).markRead(item.id);
      } catch (_) {}
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (loading && items.isEmpty) {
      return ColoredBox(
        color: widget.pageColor ?? Colors.white,
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    return ColoredBox(
      color: widget.pageColor ?? Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 22, 28, 0),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Notifications',
                    style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: Color(0xFF111827), letterSpacing: -0.6),
                  ),
                ),
                if (unreadCount > 0)
                  TextButton(
                    onPressed: _markAll,
                    child: const Text('Mark all as read'),
                  ),
                if (widget.canCompose) ...[
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: widget.onCompose,
                    icon: const Icon(Icons.campaign_outlined, size: 18),
                    label: const Text('Announce'),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Row(
              children: [
                _PageTab(
                  icon: Icons.notifications_none_rounded,
                  label: 'All',
                  badge: unreadCount,
                  selected: tab == NoticePageTab.all,
                  onTap: () => setState(() => tab = NoticePageTab.all),
                ),
                _PageTab(
                  icon: Icons.assignment_outlined,
                  label: 'Tasks',
                  selected: tab == NoticePageTab.tasks,
                  onTap: () => setState(() => tab = NoticePageTab.tasks),
                ),
                _PageTab(
                  icon: Icons.inventory_2_outlined,
                  label: 'Archived',
                  selected: tab == NoticePageTab.archived,
                  onTap: () => setState(() => tab = NoticePageTab.archived),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE5E7EB)),
          if (error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 16, 28, 0),
              child: Text(error!, style: const TextStyle(color: AppColors.error)),
            ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.notifications_none, size: 48, color: AppColors.primary.withValues(alpha: 0.45)),
                        const SizedBox(height: 12),
                        const Text('You are up to date', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Color(0xFF111827))),
                        const SizedBox(height: 4),
                        const Text('New class, video and leave alerts will show here.', style: TextStyle(color: AppColors.helper)),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.only(bottom: 40),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFFF3F4F6)),
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      return _PageNoticeTile(
                        item: item,
                        onOpen: () => _open(item),
                        onAccept: () => _decide(item, true),
                        onDecline: () => _decide(item, false),
                        onReply: () => _open(item),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _PageTab extends StatelessWidget {
  const _PageTab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? badge;

  @override
  Widget build(BuildContext context) {
    final color = selected ? const Color(0xFF111827) : const Color(0xFF6B7280);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 12, 16, 0),
        child: Column(
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: color),
                const SizedBox(width: 8),
                Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: color)),
                if (badge != null && badge! > 0) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFCE7F3),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$badge',
                      style: const TextStyle(color: Color(0xFF9D174D), fontSize: 12, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              height: 2,
              width: 72,
              color: selected ? const Color(0xFF111827) : Colors.transparent,
            ),
          ],
        ),
      ),
    );
  }
}

class _PageNoticeTile extends StatefulWidget {
  const _PageNoticeTile({
    required this.item,
    required this.onOpen,
    required this.onAccept,
    required this.onDecline,
    required this.onReply,
  });

  final NoticeItem item;
  final VoidCallback onOpen;
  final VoidCallback onAccept;
  final VoidCallback onDecline;
  final VoidCallback onReply;

  @override
  State<_PageNoticeTile> createState() => _PageNoticeTileState();
}

class _PageNoticeTileState extends State<_PageNoticeTile> {
  bool hover = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final highlight = hover || !item.read;
    return MouseRegion(
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) => setState(() => hover = false),
      child: Material(
        color: highlight ? const Color(0xFFF3F4F6) : Colors.white,
        child: InkWell(
          onTap: widget.onOpen,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 28, 18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 22,
                  child: item.read
                      ? null
                      : const Padding(
                          padding: EdgeInsets.only(top: 18),
                          child: CircleAvatar(radius: 5, backgroundColor: Color(0xFF2563EB)),
                        ),
                ),
                CircleAvatar(
                  radius: 24,
                  backgroundColor: item.avatarColor,
                  child: Text(item.initial, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: item.actor,
                              style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF111827), fontSize: 16),
                            ),
                            if (item.actionText.isNotEmpty)
                              TextSpan(
                                text: ' ${item.actionText}',
                                style: const TextStyle(color: Color(0xFF4B5563), fontSize: 16, height: 1.35),
                              ),
                          ],
                        ),
                      ),
                      if (item.body.trim().isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                          decoration: const BoxDecoration(
                            border: Border(left: BorderSide(color: Color(0xFFD1D5DB), width: 3)),
                          ),
                          child: Text(
                            item.body,
                            style: const TextStyle(color: Color(0xFF6B7280), height: 1.45, fontSize: 14),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      if (item.showAcceptDecline)
                        Row(
                          children: [
                            OutlinedButton(
                              onPressed: widget.onDecline,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF111827),
                                side: const BorderSide(color: Color(0xFFD1D5DB)),
                                backgroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                minimumSize: const Size(0, 40),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              child: const Row(
                                children: [
                                  Icon(Icons.close, size: 16),
                                  SizedBox(width: 6),
                                  Text('Decline'),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              onPressed: widget.onAccept,
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF111827),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                minimumSize: const Size(0, 40),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              child: const Row(
                                children: [
                                  Icon(Icons.check, size: 16),
                                  SizedBox(width: 6),
                                  Text('Accept'),
                                ],
                              ),
                            ),
                          ],
                        )
                      else if (item.showReply)
                        OutlinedButton(
                          onPressed: widget.onReply,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF111827),
                            side: const BorderSide(color: Color(0xFFD1D5DB)),
                            backgroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            minimumSize: const Size(0, 36),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          child: const Text('Reply'),
                        ),
                      const SizedBox(height: 10),
                      Text(
                        '${formatRelative(item.createdAt)}   |   ${item.sourceLabel}',
                        style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 12, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void _routeFor(BuildContext context, NoticeItem item, {VoidCallback? onOpenVideos}) {
  switch (item.type) {
    case 'VIDEO':
      if (onOpenVideos != null) {
        onOpenVideos();
      } else {
        context.push('/menu/videos');
      }
      return;
    case 'CLASS':
    case 'CLASS_REMINDER':
    case 'CLASS_LIVE':
      context.go('/home?tab=classes');
      return;
    case 'LEAVE':
      context.go('/hrm/leave');
      return;
    case 'PAYMENT':
      context.go('/home');
      return;
    case 'QUIZ':
      context.go('/tests');
      return;
    case 'CHAT':
      if (item.referenceId.isNotEmpty) {
        context.push('/teacher-chat/thread', extra: {'userId': item.referenceId, 'name': 'Chat'});
      } else {
        context.go('/teacher-chat');
      }
      return;
    default:
      return;
  }
}

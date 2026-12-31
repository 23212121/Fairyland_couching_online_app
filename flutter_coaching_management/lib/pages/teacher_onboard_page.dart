import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../widgets.dart';

bool _teacherIsWorking(Map<String, dynamic> row) {
  final end = row['endDate'];
  if (end == null || end.toString().isEmpty) return true;
  final parsed = DateTime.tryParse(end.toString());
  if (parsed == null) return true;
  final today = DateTime.now();
  final endDay = DateTime(parsed.year, parsed.month, parsed.day);
  final todayDay = DateTime(today.year, today.month, today.day);
  return !endDay.isBefore(todayDay);
}

class TeacherOnboardPage extends ConsumerStatefulWidget {
  const TeacherOnboardPage({super.key, this.embeddedInSchoolManage = false});

  final bool embeddedInSchoolManage;

  @override
  ConsumerState<TeacherOnboardPage> createState() => _TeacherOnboardPageState();
}

class _TeacherOnboardPageState extends ConsumerState<TeacherOnboardPage> {
  List<Map<String, dynamic>> rows = [];
  bool loading = true;
  String? error;
  bool workingOnly = true;
  bool _addActionHandled = false;
  bool _onboardDialogOpen = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _openAddActionIfRequested();
  }

  void _openAddActionIfRequested() {
    if (_addActionHandled || loading || _onboardDialogOpen) return;
    final action = GoRouterState.of(context).uri.queryParameters['action'];
    if (action != 'add' && action != 'onboard') return;
    _addActionHandled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) openOnboardDialog();
    });
  }

  Future<void> load() async {
    setState(() {
      loading = rows.isEmpty;
      error = null;
    });
    try {
      final loaded = await ref.read(apiProvider).teacherOnboarding();
      if (!mounted) return;
      setState(() {
        rows = loaded;
        loading = false;
      });
      _openAddActionIfRequested();
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        loading = false;
      });
      _openAddActionIfRequested();
    }
  }

  List<Map<String, dynamic>> get _visible {
    if (!workingOnly) return rows;
    return rows.where(_teacherIsWorking).toList();
  }

  Future<void> openOnboardDialog({Map<String, dynamic>? existing}) async {
    if (_onboardDialogOpen) return;
    if (!isAdmin(ref.read(sessionProvider).role)) {
      showMessage(context, 'Only an administrator can onboard a teacher');
      return;
    }
    _onboardDialogOpen = true;
    try {
      final saved = await showDialog<bool>(
        context: context,
        useRootNavigator: false,
        barrierDismissible: true,
        builder: (dialogContext) => _OnboardTeacherDialog(existing: existing),
      );
      if (saved == true) await load();
    } finally {
      _onboardDialogOpen = false;
    }
  }

  void _chatTeacher(Map<String, dynamic> row) {
    final userId = row['userId']?.toString();
    if (userId == null || userId.isEmpty) {
      showMessage(context, 'Set username and password for this teacher first, then use Chat.');
      return;
    }
    context.push('/menu/helpdesk/chat', extra: {
      'userId': userId,
      'name': row['fullName']?.toString() ?? 'Teacher',
      'direct': true,
    });
  }

  Future<void> _setTeacherLogin(Map<String, dynamic> row) async {
    if (!isAdmin(ref.read(sessionProvider).role)) return;
    final id = row['id']?.toString();
    if (id == null || id.isEmpty) return;
    if (row['userId'] != null && row['userId'].toString().isNotEmpty) {
      showMessage(context, 'Login already set for ${row['loginEmail'] ?? 'this teacher'}. Use People to manage the account.');
      return;
    }
    final email = TextEditingController(text: row['loginEmail']?.toString() ?? '');
    final password = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Teacher login'),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Create sign-in for the teacher portal and chat.'),
              const SizedBox(height: 12),
              AppTextField(
                label: 'Username (email)',
                controller: email,
                keyboardType: TextInputType.emailAddress,
                prefixIconData: Icons.alternate_email,
              ),
              const AppFormFieldGap(),
              AppTextField(
                label: 'Password',
                controller: password,
                obscureText: true,
                prefixIconData: Icons.lock_outline,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (saved != true || !mounted) return;
    try {
      final account = await ref.read(apiProvider).createUser({
        'fullName': row['fullName']?.toString() ?? 'Teacher',
        'email': email.text.trim(),
        'password': password.text,
        'role': 'TEACHER',
        'phone': row['phone']?.toString(),
      });
      await ref.read(apiProvider).linkTeacherOnboardingUser(id, account['id'].toString());
      if (mounted) {
        showMessage(context, 'Teacher login created');
        await load();
      }
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = isAdmin(ref.watch(sessionProvider).role);
    final visible = _visible;
    final workingCount = rows.where(_teacherIsWorking).length;

    final body = loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        EmptyView(title: error!),
                        const SizedBox(height: 16),
                        FilledButton(onPressed: load, child: const Text('Retry')),
                      ],
                    ),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: Row(
                        children: [
                          Icon(Icons.groups_outlined, size: 22, color: Colors.grey.shade700),
                          const SizedBox(width: 8),
                          Text(
                            '$workingCount working · ${rows.length} total',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey.shade700, fontWeight: FontWeight.w500),
                          ),
                          const Spacer(),
                          if (admin)
                            IconButton(
                              tooltip: 'Onboard teacher',
                              onPressed: openOnboardDialog,
                              icon: const Icon(Icons.person_add_alt_1_outlined),
                            ),
                          FilterChip(
                            avatar: Icon(
                              workingOnly ? Icons.check_circle : Icons.filter_alt_outlined,
                              size: 18,
                              color: workingOnly ? const Color(0xFF0E6B56) : Colors.grey.shade600,
                            ),
                            label: const Text('Working only'),
                            selected: workingOnly,
                            showCheckmark: false,
                            onSelected: (v) => setState(() => workingOnly = v),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: visible.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    EmptyView(
                                      title: workingOnly ? 'No working teachers yet' : 'No teachers onboarded yet',
                                      detail: admin ? 'Tap + to add teacher details and start onboarding.' : 'Ask an administrator to onboard teachers.',
                                    ),
                                    if (admin) ...[
                                      const SizedBox(height: 20),
                                      FilledButton.icon(
                                        onPressed: openOnboardDialog,
                                        icon: const Icon(Icons.person_add_alt_1_outlined),
                                        label: const Text('Onboard teacher'),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            )
                          : RefreshIndicator(
                              onRefresh: load,
                              child: ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: EdgeInsets.fromLTRB(16, 8, 16, widget.embeddedInSchoolManage ? 88 : 24),
                                children: [
                                  _TeacherBoardTable(
                                    rows: visible,
                                    admin: admin,
                                    onEdit: (row) => openOnboardDialog(existing: row),
                                    onChat: _chatTeacher,
                                    onSetLogin: _setTeacherLogin,
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ],
                );

    if (widget.embeddedInSchoolManage) {
      final fab = admin
          ? FloatingActionButton(
              tooltip: 'Onboard teacher',
              onPressed: openOnboardDialog,
              child: const Icon(Icons.person_add_alt_1_outlined),
            )
          : null;
      return ColoredBox(
        color: Colors.transparent,
        child: Stack(
          fit: StackFit.expand,
          children: [
            body,
            if (fab != null) Positioned(right: 20, bottom: 20, child: fab),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: coachingAlignedAppBar(
        context,
        AppBar(
        automaticallyImplyLeading: false,
        leading: coachingAppBarLeading(context),
        title: const Text('Teachers'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'More',
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'profiles', child: Text('Teacher profiles (HRM, subjects)')),
            ],
            onSelected: (value) {
              if (value == 'profiles') context.push('/hrm');
            },
          ),
          if (admin)
            IconButton(
              tooltip: 'Onboard teacher',
              icon: const Icon(Icons.person_add_alt_1_outlined),
              onPressed: openOnboardDialog,
            ),
        ],
      ),
      ),
      body: body,
    );
  }
}

String _initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.characters.first.toUpperCase();
  return '${parts.first.characters.first}${parts.last.characters.first}'.toUpperCase();
}

class _TeacherBoardTable extends StatelessWidget {
  const _TeacherBoardTable({
    required this.rows,
    required this.admin,
    required this.onEdit,
    required this.onChat,
    required this.onSetLogin,
  });

  final List<Map<String, dynamic>> rows;
  final bool admin;
  final void Function(Map<String, dynamic> row) onEdit;
  final void Function(Map<String, dynamic> row) onChat;
  final void Function(Map<String, dynamic> row) onSetLogin;

  static const _headerBg = Color(0xFF0E6B56);
  static const _border = Color(0xFFE5E7EB);
  static const _zebra = Color(0xFFFAFAF8);
  static const _iconTint = Color(0xFF0E6B56);

  @override
  Widget build(BuildContext context) {
    final bodySmall = Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey.shade800, height: 1.35);
    final width = MediaQuery.sizeOf(context).width;
    if (width < 900) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _TeacherCard(
              row: rows[i],
              index: i + 1,
              bodySmall: bodySmall,
              admin: admin,
              onEdit: () => onEdit(rows[i]),
              onChat: () => onChat(rows[i]),
              onSetLogin: () => onSetLogin(rows[i]),
            ),
          ],
        ],
      );
    }
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE7F3EE),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.table_view_outlined, size: 22, color: _iconTint),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Teacher directory', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                      Text('Onboarded staff at FAIRYLAND', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey.shade600)),
                    ],
                  ),
                ),
                Icon(Icons.fact_check_outlined, size: 18, color: Colors.grey.shade600),
                const SizedBox(width: 6),
                Text('${rows.length} records', style: Theme.of(context).textTheme.labelLarge?.copyWith(color: Colors.grey.shade700)),
              ],
            ),
          ),
          const Divider(height: 1, color: _border),
          AppTableScroll(
            minWidth: 1300,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    color: _headerBg,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    child: Row(
                      children: [
                        const _HeadCell('#', width: 48, icon: Icons.tag_outlined),
                        const _HeadCell('Teacher ID', width: 128, icon: Icons.fingerprint_outlined),
                        const _HeadCell('Name', width: 180, flex: true, icon: Icons.person_outline),
                        const _HeadCell('Phone', width: 138, icon: Icons.phone_outlined),
                        const _HeadCell('Qualification', width: 148, icon: Icons.menu_book_outlined),
                        const _HeadCell('Highest qualification', width: 168, icon: Icons.school_outlined),
                        const _HeadCell('Joining', width: 118, icon: Icons.event_available_outlined),
                        const _HeadCell('End date', width: 118, icon: Icons.event_busy_outlined),
                        const _HeadCell('Contract', width: 124, icon: Icons.description_outlined),
                        const _HeadCell('Status', width: 108, icon: Icons.circle_outlined),
                        if (admin) const _HeadCell('Action', width: 72, icon: Icons.more_horiz),
                      ],
                    ),
                  ),
                  for (var i = 0; i < rows.length; i++) ...[
                    if (i > 0) const Divider(height: 1, thickness: 1, color: _border),
                    _TeacherDataRow(
                      index: i + 1,
                      row: rows[i],
                      zebra: i.isOdd,
                      bodySmall: bodySmall,
                      admin: admin,
                      onEdit: () => onEdit(rows[i]),
                      onChat: () => onChat(rows[i]),
                      onSetLogin: () => onSetLogin(rows[i]),
                    ),
                  ],
                ],
              ),
          ),
        ],
      ),
    );
  }
}

class _TeacherCard extends StatelessWidget {
  const _TeacherCard({
    required this.row,
    required this.index,
    this.bodySmall,
    required this.admin,
    required this.onEdit,
    required this.onChat,
    required this.onSetLogin,
  });

  final Map<String, dynamic> row;
  final int index;
  final TextStyle? bodySmall;
  final bool admin;
  final VoidCallback onEdit;
  final VoidCallback onChat;
  final VoidCallback onSetLogin;

  @override
  Widget build(BuildContext context) {
    final name = row['fullName']?.toString() ?? '—';
    final active = _teacherIsWorking(row);
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: _TeacherBoardTable._border)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: const Color(0xFFE7F3EE),
                  child: Text(_initials(name), style: const TextStyle(color: Color(0xFF0E6B56), fontWeight: FontWeight.w700)),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                if (admin)
                  _TeacherActionsMenu(
                    hasLogin: row['userId'] != null && row['userId'].toString().isNotEmpty,
                    loginEmail: row['loginEmail']?.toString(),
                    onEdit: onEdit,
                    onChat: onChat,
                    onSetLogin: onSetLogin,
                  )
                else
                  _StatusChip(active: active),
              ],
            ),
            if (!admin) const SizedBox.shrink() else ...[
              const SizedBox(height: 4),
              _StatusChip(active: active),
            ],
            const SizedBox(height: 10),
            if (row['teacherCode'] != null)
              _TeacherCardLine(icon: Icons.fingerprint_outlined, text: row['teacherCode'].toString()),
            _TeacherCardLine(icon: Icons.phone_outlined, text: row['phone']?.toString() ?? '—'),
            if (row['loginEmail'] != null && row['loginEmail'].toString().isNotEmpty)
              _TeacherCardLine(icon: Icons.alternate_email, text: row['loginEmail'].toString()),
            _TeacherCardLine(icon: Icons.menu_book_outlined, text: row['qualification']?.toString() ?? '—'),
            _TeacherCardLine(icon: Icons.school_outlined, text: row['highestQualification']?.toString() ?? '—'),
            _TeacherCardLine(icon: Icons.event_outlined, text: 'Join ${formatDayLabel(row['joiningDate'])}'),
          ],
        ),
      ),
    );
  }
}

class _TeacherCardLine extends StatelessWidget {
  const _TeacherCardLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(icon, size: 18, color: const Color(0xFF0E6B56)),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

class _HeadCell extends StatelessWidget {
  const _HeadCell(this.label, {this.width, this.flex = false, this.icon});

  final String label;
  final double? width;
  final bool flex;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 15, color: Colors.white.withValues(alpha: 0.92)),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: Text(
            label.toUpperCase(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              height: 1.2,
            ),
          ),
        ),
      ],
    );
    if (flex) {
      return Expanded(flex: 2, child: content);
    }
    return SizedBox(width: width, child: content);
  }
}

class _IconCell extends StatelessWidget {
  const _IconCell({required this.icon, required this.text, this.width, this.highlight = false, this.iconColor});

  final IconData icon;
  final String text;
  final double? width;
  final bool highlight;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final tint = iconColor ?? _TeacherBoardTable._iconTint;
    final child = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 17, color: tint.withValues(alpha: 0.85)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              height: 1.35,
              fontWeight: highlight ? FontWeight.w600 : FontWeight.w500,
              color: highlight ? const Color(0xFF0E6B56) : Colors.grey.shade800,
            ),
          ),
        ),
      ],
    );
    return SizedBox(width: width, child: child);
  }
}

class _TeacherActionsMenu extends StatelessWidget {
  const _TeacherActionsMenu({
    required this.hasLogin,
    this.loginEmail,
    required this.onEdit,
    required this.onChat,
    required this.onSetLogin,
  });

  final bool hasLogin;
  final String? loginEmail;
  final VoidCallback onEdit;
  final VoidCallback onChat;
  final VoidCallback onSetLogin;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Actions',
      icon: const Icon(Icons.more_vert),
      onSelected: (value) {
        switch (value) {
          case 'edit':
            onEdit();
          case 'chat':
            onChat();
          case 'login':
            onSetLogin();
        }
      },
      itemBuilder: (context) => [
        const PopupMenuItem(value: 'edit', child: Text('Edit')),
        const PopupMenuItem(value: 'chat', child: Text('Chat')),
        PopupMenuItem(
          value: 'login',
          enabled: !hasLogin,
          child: Text(hasLogin ? 'Login: ${loginEmail ?? 'set'}' : 'Set username & password'),
        ),
      ],
    );
  }
}

class _TeacherDataRow extends StatelessWidget {
  const _TeacherDataRow({
    required this.index,
    required this.row,
    required this.zebra,
    this.bodySmall,
    required this.admin,
    required this.onEdit,
    required this.onChat,
    required this.onSetLogin,
  });

  final int index;
  final Map<String, dynamic> row;
  final bool zebra;
  final TextStyle? bodySmall;
  final bool admin;
  final VoidCallback onEdit;
  final VoidCallback onChat;
  final VoidCallback onSetLogin;

  @override
  Widget build(BuildContext context) {
    final name = row['fullName']?.toString() ?? '—';
    final active = _teacherIsWorking(row);
    final contract = row['contractType']?.toString();
    final endRaw = row['endDate'];
    final endLabel = endRaw == null || endRaw.toString().isEmpty ? 'Open' : formatDayLabel(endRaw);

    return Container(
      color: zebra ? _TeacherBoardTable._zebra : Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 48,
            child: Row(
              children: [
                Icon(Icons.confirmation_number_outlined, size: 16, color: Colors.grey.shade500),
                const SizedBox(width: 4),
                Text(
                  index.toString().padLeft(2, '0'),
                  style: TextStyle(fontWeight: FontWeight.w700, color: Colors.grey.shade700, fontFeatures: const [FontFeature.tabularFigures()]),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 128,
            child: Text(
              row['teacherCode']?.toString() ?? '—',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: Color(0xFF0E6B56)),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Expanded(
            flex: 2,
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: const Color(0xFFE7F3EE),
                  child: name.trim().isEmpty
                      ? const Icon(Icons.person_outline, size: 22, color: Color(0xFF0E6B56))
                      : Text(
                          _initials(name),
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF0E6B56)),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(Icons.badge_outlined, size: 14, color: Colors.grey.shade500),
                          const SizedBox(width: 4),
                          Text('Teacher', style: bodySmall?.copyWith(fontSize: 12)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _IconCell(icon: Icons.phone_outlined, text: row['phone']?.toString() ?? '—', width: 138),
          _IconCell(icon: Icons.menu_book_outlined, text: row['qualification']?.toString() ?? '—', width: 148),
          _IconCell(icon: Icons.school_outlined, text: row['highestQualification']?.toString() ?? '—', width: 168),
          _IconCell(icon: Icons.event_available_outlined, text: formatDayLabel(row['joiningDate']), width: 118),
          _IconCell(
            icon: endLabel == 'Open' ? Icons.all_inclusive : Icons.event_busy_outlined,
            text: endLabel,
            width: 118,
            highlight: endLabel == 'Open',
            iconColor: endLabel == 'Open' ? const Color(0xFF0E6B56) : null,
          ),
          SizedBox(width: 124, child: _ContractChip(permanent: contract == 'PERMANENT')),
          SizedBox(width: 108, child: _StatusChip(active: active)),
          if (admin)
            SizedBox(
              width: 72,
              child: Center(
                child: _TeacherActionsMenu(
                  hasLogin: row['userId'] != null && row['userId'].toString().isNotEmpty,
                  loginEmail: row['loginEmail']?.toString(),
                  onEdit: onEdit,
                  onChat: onChat,
                  onSetLogin: onSetLogin,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ContractChip extends StatelessWidget {
  const _ContractChip({required this.permanent});

  final bool permanent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: permanent ? const Color(0xFFE7F3EE) : const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: permanent ? const Color(0xFFBBF7D0) : const Color(0xFFBFDBFE)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(permanent ? Icons.verified_outlined : Icons.work_outline, size: 15, color: permanent ? const Color(0xFF0E6B56) : const Color(0xFF1D4ED8)),
          const SizedBox(width: 5),
          Text(
            permanent ? 'Permanent' : 'Contract',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: permanent ? const Color(0xFF0E6B56) : const Color(0xFF1D4ED8),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: active ? const Color(0xFFE7F3EE) : Colors.grey.shade200,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: active ? const Color(0xFFBBF7D0) : Colors.grey.shade300),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(active ? Icons.check_circle_rounded : Icons.pause_circle_outline, size: 16, color: active ? const Color(0xFF16A34A) : Colors.grey.shade600),
          const SizedBox(width: 5),
          Text(
            active ? 'Working' : 'Ended',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: active ? const Color(0xFF0E6B56) : Colors.grey.shade700,
            ),
          ),
        ],
      ),
    );
  }
}

class _OnboardTeacherDialog extends ConsumerStatefulWidget {
  const _OnboardTeacherDialog({this.existing});

  final Map<String, dynamic>? existing;

  @override
  ConsumerState<_OnboardTeacherDialog> createState() => _OnboardTeacherDialogState();
}

class _OnboardTeacherDialogState extends ConsumerState<_OnboardTeacherDialog> {
  final _formKey = GlobalKey<FormState>();
  final name = TextEditingController();
  final phone = TextEditingController();
  final qualification = TextEditingController();
  final highest = TextEditingController();
  final joining = TextEditingController();
  final ending = TextEditingController();
  String contract = 'CONTRACT';
  bool saving = false;

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final row = widget.existing;
    if (row != null) {
      name.text = row['fullName']?.toString() ?? '';
      phone.text = row['phone']?.toString() ?? '';
      qualification.text = row['qualification']?.toString() ?? '';
      highest.text = row['highestQualification']?.toString() ?? '';
      joining.text = _dateField(row['joiningDate']);
      ending.text = _dateField(row['endDate']);
      contract = row['contractType']?.toString() ?? 'CONTRACT';
    } else {
      final now = DateTime.now();
      joining.text = '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    }
  }

  String _dateField(dynamic value) {
    if (value == null || value.toString().isEmpty) return '';
    final parsed = DateTime.tryParse(value.toString());
    if (parsed == null) return value.toString();
    return '${parsed.year.toString().padLeft(4, '0')}-${parsed.month.toString().padLeft(2, '0')}-${parsed.day.toString().padLeft(2, '0')}';
  }

  Map<String, dynamic> _payload() => {
        'fullName': name.text.trim(),
        'phone': phone.text.trim(),
        'qualification': qualification.text.trim(),
        'highestQualification': highest.text.trim(),
        'joiningDate': joining.text.trim(),
        'endDate': ending.text.trim().isEmpty ? null : ending.text.trim(),
        'contractType': contract,
      };

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    qualification.dispose();
    highest.dispose();
    joining.dispose();
    ending.dispose();
    super.dispose();
  }

  Future<void> pickDate(TextEditingController field) async {
    final initial = DateTime.tryParse(field.text.trim()) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      useRootNavigator: true,
      initialDate: initial,
      firstDate: DateTime(2015),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    field.text = '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
  }

  Future<void> submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => saving = true);
    try {
      final api = ref.read(apiProvider);
      Map<String, dynamic> saved;
      if (_editing) {
        saved = await api.updateTeacherOnboarding(widget.existing!['id'].toString(), _payload());
      } else {
        saved = await api.addTeacherOnboarding(_payload());
      }
      if (mounted) {
        final code = saved['teacherCode']?.toString();
        final suffix = code != null && code.isNotEmpty ? ' · ID $code' : '';
        showMessage(context, _editing ? 'Teacher updated$suffix' : 'Teacher onboarded$suffix');
        Navigator.pop(context, true);
      }
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final contentWidth = width > 560 ? 480.0 : (width - 48).clamp(280.0, 480.0);
    return AlertDialog(
      title: Text(_editing ? 'Edit teacher' : 'Onboard teacher'),
      content: SizedBox(
        width: contentWidth,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_editing && widget.existing?['teacherCode'] != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      'Teacher ID: ${widget.existing!['teacherCode']}',
                      style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF0E6B56)),
                    ),
                  ),
                Text(
                  'Fill in teacher details. End date can stay empty for an open contract.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey.shade700),
                ),
                const SizedBox(height: 16),
                AppTextField(
                  label: 'Full name',
                  hintText: 'Enter teacher name',
                  controller: name,
                  isRequired: true,
                  textInputAction: TextInputAction.next,
                  prefixIconData: Icons.person_outline,
                  validator: (value) => value == null || value.trim().isEmpty ? 'Enter the teacher name' : null,
                ),
                const AppFormFieldGap(),
                AppTextField(
                  label: 'Phone number',
                  hintText: 'Enter mobile number',
                  controller: phone,
                  isRequired: true,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  prefixIconData: Icons.phone_outlined,
                  validator: (value) {
                    final cleaned = value?.trim() ?? '';
                    if (cleaned.length < 8) return 'Enter a valid phone number';
                    return null;
                  },
                ),
                const AppFormFieldGap(),
                AppTextField(
                  label: 'Qualification',
                  hintText: 'e.g. B.Ed, M.Sc',
                  controller: qualification,
                  isRequired: true,
                  textInputAction: TextInputAction.next,
                  prefixIconData: Icons.menu_book_outlined,
                  validator: (value) => value == null || value.trim().isEmpty ? 'Enter the qualification' : null,
                ),
                const AppFormFieldGap(),
                AppTextField(
                  label: 'Highest qualification',
                  hintText: 'e.g. Ph.D, M.Ed',
                  controller: highest,
                  isRequired: true,
                  textInputAction: TextInputAction.next,
                  prefixIconData: Icons.school_outlined,
                  validator: (value) => value == null || value.trim().isEmpty ? 'Enter the highest qualification' : null,
                ),
                const AppFormFieldGap(),
                AppTextField(
                  label: 'Joining date',
                  hintText: 'Tap to pick date',
                  controller: joining,
                  readOnly: true,
                  enabled: !saving,
                  onTap: saving ? null : () => pickDate(joining),
                  prefixIconData: Icons.calendar_today_outlined,
                  suffixIcon: Icon(Icons.date_range_outlined, color: Colors.grey.shade600),
                ),
                const AppFormFieldGap(),
                AppTextField(
                  label: 'End date',
                  hintText: 'Optional — tap to pick',
                  controller: ending,
                  readOnly: true,
                  enabled: !saving,
                  onTap: saving ? null : () => pickDate(ending),
                  prefixIconData: Icons.event_busy_outlined,
                  suffixIcon: Icon(Icons.date_range_outlined, color: Colors.grey.shade600),
                ),
                const AppFormFieldGap(),
                InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Contract type',
                    border: OutlineInputBorder(),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      value: contract,
                      items: const [
                        DropdownMenuItem(value: 'CONTRACT', child: Text('Contract')),
                        DropdownMenuItem(value: 'PERMANENT', child: Text('Permanent')),
                      ],
                      onChanged: saving ? null : (value) => setState(() => contract = value ?? contract),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: saving ? null : submit,
          child: Text(saving ? 'Saving…' : (_editing ? 'Save changes' : 'Save teacher')),
        ),
      ],
    );
  }
}

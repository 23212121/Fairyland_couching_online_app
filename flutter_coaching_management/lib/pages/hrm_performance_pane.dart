import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart';
import '../format.dart';
import '../widgets.dart';

const _objectiveTypes = ['Individual', 'Business', 'Department'];
const _statuses = ['Not started', 'On track', 'At risk', 'Closed', 'Needs attention'];
const _visibility = ['Individual', 'Team'];

int _asInt(dynamic value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.round();
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

class HrmPerformancePane extends ConsumerStatefulWidget {
  const HrmPerformancePane({
    super.key,
    required this.board,
    required this.reviews,
    required this.onRefresh,
    required this.onDate,
  });

  final Map<String, dynamic> board;
  final List<Map<String, dynamic>> reviews;
  final Future<void> Function() onRefresh;
  final Future<String?> Function(String current) onDate;

  @override
  ConsumerState<HrmPerformancePane> createState() => _HrmPerformancePaneState();
}

class _HrmPerformancePaneState extends ConsumerState<HrmPerformancePane> {
  int section = 0;
  final sections = const ['Objectives', '1:1 Meetings', 'Feedback', 'PIP', 'Reviews', 'Competencies & Core values'];

  String timeframe = 'All';
  String statusFilter = 'All';
  final typeFilters = <String>{..._objectiveTypes};
  String search = '';
  final searchCtrl = TextEditingController();

  @override
  void dispose() {
    searchCtrl.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> get objectives {
    return (widget.board['objectives'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  List<String> get timeframes {
    final fromApi = (widget.board['timeframes'] as List? ?? []).map((e) => e.toString()).toList();
    return ['All', ...fromApi];
  }

  List<Map<String, dynamic>> filteredObjectives() {
    final q = search.trim().toLowerCase();
    return objectives.where((row) {
      if (timeframe != 'All' && row['timeframe']?.toString() != timeframe) return false;
      if (statusFilter != 'All' && row['status']?.toString() != statusFilter) return false;
      if (!typeFilters.contains(row['objectiveType']?.toString())) return false;
      if (q.isNotEmpty) {
        final hay = '${row['title']} ${row['tags'] ?? ''}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  Future<void> openObjectiveForm() async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _ObjectiveFormDialog(
        defaultTimeframe: timeframe == 'All' ? DateTime.now().year.toString() : timeframe,
        onDate: widget.onDate,
      ),
    );
    if (saved == true) await widget.onRefresh();
  }

  Future<void> updateProgress(Map<String, dynamic> row, int value) async {
    try {
      await ref.read(apiProvider).updateHrmObjectiveProgress(row['id'].toString(), value);
      await widget.onRefresh();
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              for (var i = 0; i < sections.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(sections[i]),
                    selected: section == i,
                    onSelected: (_) => setState(() => section = i),
                    selectedColor: const Color(0xFFE7F3EE),
                    labelStyle: TextStyle(
                      color: section == i ? const Color(0xFF0E6B56) : const Color(0xFF5C6670),
                      fontWeight: section == i ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: switch (section) {
            0 => _objectivesBody(),
            4 => _ReviewsSection(reviews: widget.reviews, onRefresh: widget.onRefresh, onDate: widget.onDate),
            _ => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('${sections[section]} will be available in a later update.', textAlign: TextAlign.center),
                ),
              ),
          },
        ),
      ],
    );
  }

  Widget _objectivesBody() {
    final filtered = filteredObjectives();
    final avg = _asInt(widget.board['averageProgress']);
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final row in filtered) {
      final key = row['timeframe']?.toString() ?? '—';
      grouped.putIfAbsent(key, () => []).add(row);
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('My Objectives', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            DropdownButton<String>(
              value: timeframes.contains(timeframe) ? timeframe : 'All',
              isDense: true,
              items: [for (final t in timeframes) DropdownMenuItem(value: t, child: Text(t == 'All' ? 'Active timeframes' : t))],
              onChanged: (value) => setState(() => timeframe = value ?? 'All'),
            ),
            FilledButton.icon(
              onPressed: openObjectiveForm,
              icon: const Icon(Icons.add),
              label: const Text('Objective'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _FilterChipMenu(
              label: 'Objective Type',
              caption: typeFilters.length == _objectiveTypes.length ? 'All' : '${typeFilters.length} selected',
              options: _objectiveTypes,
              selected: typeFilters,
              onChanged: (next) => setState(() {
                typeFilters
                  ..clear()
                  ..addAll(next);
              }),
            ),
            _FilterDropdown(
              label: 'Status',
              value: statusFilter,
              options: const ['All', ..._statuses],
              onChanged: (v) => setState(() => statusFilter = v),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 220, minWidth: 160),
              child: SizedBox(
                width: 220,
                child: AppTextField(
                  label: 'Search',
                  controller: searchCtrl,
                  prefixIconData: Icons.search,
                  onChanged: (v) => setState(() => search = v),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Clear filters',
              onPressed: () => setState(() {
                searchCtrl.clear();
                search = '';
                statusFilter = 'All';
                timeframe = 'All';
                typeFilters
                  ..clear()
                  ..addAll(_objectiveTypes);
              }),
              icon: const Icon(Icons.filter_alt_off_outlined),
            ),
          ],
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth > 720;
            final cards = [
              _SummaryCard(
                title: 'Average Progress',
                child: Row(
                  children: [
                    Text('$avg %', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: Color(0xFF0E6B56))),
                    const SizedBox(width: 16),
                    Expanded(child: _MiniSparkline(value: avg / 100)),
                  ],
                ),
              ),
              _SummaryCard(
                title: 'Objective by Status',
                child: Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    _StatusLegend(label: 'Not started', count: _asInt(widget.board['notStarted']), color: const Color(0xFF9AA3AD)),
                    _StatusLegend(label: 'On track', count: _asInt(widget.board['onTrack']), color: const Color(0xFF22A06B)),
                    _StatusLegend(label: 'At risk', count: _asInt(widget.board['atRisk']), color: const Color(0xFFE34935)),
                    _StatusLegend(label: 'Closed', count: _asInt(widget.board['closed']), color: const Color(0xFF1D7AFC)),
                    _StatusLegend(label: 'Needs attention', count: _asInt(widget.board['needsAttention']), color: const Color(0xFFE2B203)),
                  ],
                ),
              ),
            ];
            if (wide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: cards[0]),
                  const SizedBox(width: 12),
                  Expanded(child: cards[1]),
                ],
              );
            }
            return Column(children: [cards[0], const SizedBox(height: 12), cards[1]]);
          },
        ),
        const SizedBox(height: 20),
        if (filtered.isEmpty)
          const EmptyView(title: 'No objectives yet', detail: 'Create an objective to track key results, initiatives, and progress.')
        else
          for (final entry in grouped.entries) ...[
            _YearHeader(
              year: entry.key,
              progress: _yearProgress(entry.value),
            ),
            for (final row in entry.value) _ObjectiveRow(row: row, onProgress: (v) => updateProgress(row, v)),
          ],
      ],
    );
  }

  int _yearProgress(List<Map<String, dynamic>> rows) {
    if (rows.isEmpty) return 0;
    final sum = rows.fold<int>(0, (a, r) => a + _asInt(r['progressPercent']));
    return (sum / rows.length).round();
  }
}

class _ObjectiveFormDialog extends ConsumerStatefulWidget {
  const _ObjectiveFormDialog({required this.defaultTimeframe, required this.onDate});

  final String defaultTimeframe;
  final Future<String?> Function(String current) onDate;

  @override
  ConsumerState<_ObjectiveFormDialog> createState() => _ObjectiveFormDialogState();
}

class _ObjectiveFormDialogState extends ConsumerState<_ObjectiveFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final title = TextEditingController();
  final tags = TextEditingController();
  final keyResults = TextEditingController();
  final initiatives = TextEditingController();
  String objectiveType = 'Individual';
  String timeframe = '';
  String status = 'Not started';
  String visibility = 'Individual';
  String dueDate = '';
  int weight = 20;
  int progress = 0;
  int target = 100;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    timeframe = widget.defaultTimeframe;
  }

  @override
  void dispose() {
    title.dispose();
    tags.dispose();
    keyResults.dispose();
    initiatives.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (!_formKey.currentState!.validate()) return;
    if (dueDate.isEmpty) {
      showMessage(context, 'Due date is required');
      return;
    }
    setState(() => saving = true);
    try {
      await ref.read(apiProvider).addHrmObjective({
        'title': title.text.trim(),
        'objectiveType': objectiveType,
        'timeframe': timeframe,
        'status': status,
        'weightPercent': weight,
        'visibility': visibility,
        'dueDate': dueDate,
        'progressPercent': progress,
        'targetPercent': target,
        'tags': tags.text.trim(),
        'keyResults': keyResults.text.trim(),
        'initiatives': initiatives.text.trim(),
      });
      if (mounted) Navigator.pop(context, true);
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 640, maxHeight: height * 0.9),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(child: Text('New objective', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700))),
                  IconButton(onPressed: saving ? null : () => Navigator.pop(context), icon: const Icon(Icons.close)),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Form(
                  key: _formKey,
                  child: ListView(
                    children: [
                      AppTextField(
                        label: 'Objective title',
                        controller: title,
                        prefixIconData: Icons.flag_outlined,
                        validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                      ),
                      const AppFormFieldGap(),
                      AppDropdownField<String>(
                        label: 'Objective type',
                        value: objectiveType,
                        prefixIconData: Icons.category_outlined,
                        items: [for (final t in _objectiveTypes) DropdownMenuItem(value: t, child: Text(t))],
                        onChanged: (v) => setState(() => objectiveType = v ?? objectiveType),
                      ),
                      const AppFormFieldGap(),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Timeframe'),
                        subtitle: Text(timeframe),
                        trailing: const Icon(Icons.calendar_today_outlined),
                        onTap: () async {
                          final year = await showDialog<int>(
                            context: context,
                            builder: (ctx) => SimpleDialog(
                              title: const Text('Timeframe'),
                              children: [
                                for (final y in [DateTime.now().year - 1, DateTime.now().year, DateTime.now().year + 1])
                                  SimpleDialogOption(onPressed: () => Navigator.pop(ctx, y), child: Text('$y')),
                              ],
                            ),
                          );
                          if (year != null) setState(() => timeframe = '$year');
                        },
                      ),
                      const AppFormFieldGap(),
                      AppDropdownField<String>(
                        label: 'Status',
                        value: status,
                        prefixIconData: Icons.insights_outlined,
                        items: [for (final s in _statuses) DropdownMenuItem(value: s, child: Text(s))],
                        onChanged: (v) => setState(() => status = v ?? status),
                      ),
                      const AppFormFieldGap(),
                      AppDropdownField<String>(
                        label: 'Visibility',
                        value: visibility,
                        prefixIconData: Icons.visibility_outlined,
                        items: [for (final v in _visibility) DropdownMenuItem(value: v, child: Text(v))],
                        onChanged: (v) => setState(() => visibility = v ?? visibility),
                      ),
                      const AppFormFieldGap(),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Due date'),
                        subtitle: Text(dueDate.isEmpty ? 'Required' : dueDate),
                        trailing: const Icon(Icons.event_outlined),
                        onTap: () async {
                          final picked = await widget.onDate(dueDate);
                          if (picked != null) setState(() => dueDate = picked);
                        },
                      ),
                      Text('Weightage: $weight%', style: Theme.of(context).textTheme.bodyMedium),
                      Slider(value: weight.toDouble(), min: 0, max: 100, divisions: 20, label: '$weight%', onChanged: (v) => setState(() => weight = v.round())),
                      Text('Initial progress: $progress%', style: Theme.of(context).textTheme.bodyMedium),
                      Slider(value: progress.toDouble(), min: 0, max: 100, divisions: 20, label: '$progress%', onChanged: (v) => setState(() => progress = v.round())),
                      Text('Target: $target%', style: Theme.of(context).textTheme.bodyMedium),
                      Slider(value: target.toDouble(), min: 1, max: 100, divisions: 99, label: '$target%', onChanged: (v) => setState(() => target = v.round())),
                      const AppFormFieldGap(),
                      AppTextField(label: 'Tags (comma separated)', controller: tags, prefixIconData: Icons.label_outline),
                      const AppFormFieldGap(),
                      AppTextField(
                        label: 'Key results (one per line)',
                        controller: keyResults,
                        maxLines: 4,
                        prefixIconData: Icons.checklist_outlined,
                      ),
                      const AppFormFieldGap(),
                      AppTextField(
                        label: 'Initiatives (one per line)',
                        controller: initiatives,
                        maxLines: 4,
                        prefixIconData: Icons.lightbulb_outline,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(onPressed: saving ? null : save, child: Text(saving ? 'Saving…' : 'Save objective')),
            ],
          ),
        ),
      ),
    );
  }
}

class _ObjectiveRow extends StatelessWidget {
  const _ObjectiveRow({required this.row, required this.onProgress});

  final Map<String, dynamic> row;
  final ValueChanged<int> onProgress;

  Color _statusColor(String status) {
    return switch (status) {
      'On track' => const Color(0xFF22A06B),
      'At risk' => const Color(0xFFE34935),
      'Closed' => const Color(0xFF1D7AFC),
      'Not started' => const Color(0xFF9AA3AD),
      _ => const Color(0xFFE2B203),
    };
  }

  @override
  Widget build(BuildContext context) {
    final progress = _asInt(row['progressPercent']);
    final target = _asInt(row['targetPercent'], 100);
    final due = row['dueDate']?.toString() ?? '';
    final status = row['status']?.toString() ?? '';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.adjust, color: _statusColor(status), size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(row['title']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF1D7AFC))),
                      const SizedBox(height: 4),
                      Text(
                        '${row['keyResultCount'] ?? 0} Key-results · ${row['initiativeCount'] ?? 0} Initiatives · ${row['weightPercent'] ?? 0}%',
                        style: const TextStyle(color: Color(0xFF5C6670), fontSize: 13),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.person_outline, size: 16, color: Colors.grey.shade600),
                        const SizedBox(width: 4),
                        Text(row['visibility']?.toString() ?? 'Individual', style: const TextStyle(fontSize: 12)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: const Color(0xFF0E6B56),
                      child: Text(row['ownerInitials']?.toString() ?? '?', style: const TextStyle(color: Colors.white, fontSize: 11)),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.event_outlined, size: 16, color: Colors.grey.shade600),
                const SizedBox(width: 4),
                Text(due.isEmpty ? 'No due date' : 'Due ${formatWhen(due)}', style: const TextStyle(fontSize: 13)),
                const Spacer(),
                Text('$progress% ($target%)', style: const TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
            Slider(
              value: progress.clamp(0, 100).toDouble(),
              min: 0,
              max: 100,
              activeColor: _statusColor(status),
              onChanged: (v) => onProgress(v.round()),
            ),
          ],
        ),
      ),
    );
  }
}

class _YearHeader extends StatelessWidget {
  const _YearHeader({required this.year, required this.progress});

  final String year;
  final int progress;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 8),
      child: Row(
        children: [
          Text(year, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(width: 12),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: progress / 100, minHeight: 6, backgroundColor: const Color(0xFFE8ECF0), color: const Color(0xFF22A06B)),
            ),
          ),
          const SizedBox(width: 8),
          Text('$progress%', style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF5C6670))),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _StatusLegend extends StatelessWidget {
  const _StatusLegend({required this.label, required this.count, required this.color});

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text('$label · $count', style: const TextStyle(fontSize: 13)),
      ],
    );
  }
}

class _MiniSparkline extends StatelessWidget {
  const _MiniSparkline({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: CustomPaint(
        painter: _SparkPainter(value),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.end);

  final double end;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF22A06B)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final path = Path();
    final points = [0.15, 0.35, 0.28, 0.55, 0.5, end.clamp(0.0, 1.0)];
    for (var i = 0; i < points.length; i++) {
      final x = size.width * (i / (points.length - 1));
      final y = size.height * (1 - points[i]);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SparkPainter oldDelegate) => oldDelegate.end != end;
}

class _FilterDropdown extends StatelessWidget {
  const _FilterDropdown({required this.label, required this.value, required this.options, required this.onChanged});

  final String label;
  final String value;
  final List<String> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: options.contains(value) ? value : options.first,
          items: [for (final o in options) DropdownMenuItem(value: o, child: Text(o))],
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }
}

class _FilterChipMenu extends StatelessWidget {
  const _FilterChipMenu({
    required this.label,
    required this.caption,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final String label;
  final String caption;
  final List<String> options;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<void>(
      tooltip: label,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(caption),
            const Icon(Icons.arrow_drop_down),
          ],
        ),
      ),
      itemBuilder: (context) => [
        for (final option in options)
          CheckedPopupMenuItem(
            value: null,
            checked: selected.contains(option),
            child: Text(option),
            onTap: () {
              final next = Set<String>.from(selected);
              if (next.contains(option)) {
                if (next.length > 1) next.remove(option);
              } else {
                next.add(option);
              }
              onChanged(next);
            },
          ),
      ],
    );
  }
}

class _ReviewsSection extends ConsumerStatefulWidget {
  const _ReviewsSection({required this.reviews, required this.onRefresh, required this.onDate});

  final List<Map<String, dynamic>> reviews;
  final Future<void> Function() onRefresh;
  final Future<String?> Function(String current) onDate;

  @override
  ConsumerState<_ReviewsSection> createState() => _ReviewsSectionState();
}

class _ReviewsSectionState extends ConsumerState<_ReviewsSection> {
  String reviewDate = '';
  int rating = 3;
  final strengths = TextEditingController();
  final improvements = TextEditingController();
  final remarks = TextEditingController();

  @override
  void dispose() {
    strengths.dispose();
    improvements.dispose();
    remarks.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const SectionLabel('Performance review'),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Review date'),
          subtitle: Text(reviewDate.isEmpty ? 'Required' : reviewDate),
          onTap: () async {
            final value = await widget.onDate(reviewDate);
            if (value != null) setState(() => reviewDate = value);
          },
        ),
        AppDropdownField<int>(
          label: 'Rating',
          value: rating,
          prefixIconData: Icons.star_outline,
          items: [for (var value = 1; value <= 5; value++) DropdownMenuItem(value: value, child: Text('$value'))],
          onChanged: (value) => setState(() => rating = value ?? rating),
        ),
        AppTextField(label: 'Strengths', controller: strengths, prefixIconData: Icons.thumb_up_outlined),
        const AppFormFieldGap(height: 12),
        AppTextField(label: 'Improvements', controller: improvements, prefixIconData: Icons.trending_up_outlined),
        const AppFormFieldGap(height: 12),
        AppTextField(label: 'Manager remarks', controller: remarks, maxLines: 2, prefixIconData: Icons.rate_review_outlined),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () async {
            if (reviewDate.isEmpty) {
              showMessage(context, 'Review date is required');
              return;
            }
            try {
              await ref.read(apiProvider).addHrmReview(reviewDate, rating, strengths.text.trim(), improvements.text.trim(), remarks.text.trim());
              await widget.onRefresh();
            } catch (err) {
              if (context.mounted) showMessage(context, errorText(err));
            }
          },
          child: const Text('Save review'),
        ),
        const SectionLabel('Past reviews'),
        for (final row in widget.reviews)
          ListTile(
            title: Text('${row['reviewDate']} · ${row['rating']}'),
            subtitle: Text('Strengths: ${row['strengths'] ?? ''}\nImprovements: ${row['improvements'] ?? ''}\n${row['managerRemarks'] ?? ''}'),
          ),
      ],
    );
  }
}

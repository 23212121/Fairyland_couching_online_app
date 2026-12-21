import 'package:flutter/material.dart';

import '../widgets.dart';

/// Add chapter names with + while creating or editing a subject.
class ChapterListEditor extends StatefulWidget {
  const ChapterListEditor({
    super.key,
    required this.chapters,
    required this.onChanged,
    this.enabled = true,
  });

  final List<String> chapters;
  final ValueChanged<List<String>> onChanged;
  final bool enabled;

  @override
  State<ChapterListEditor> createState() => _ChapterListEditorState();
}

class _ChapterListEditorState extends State<ChapterListEditor> {
  final _draft = TextEditingController();

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  void _add() {
    final name = _draft.text.trim();
    if (name.isEmpty) return;
    final next = [...widget.chapters, name];
    widget.onChanged(next);
    _draft.clear();
    setState(() {});
  }

  void _removeAt(int index) {
    final next = [...widget.chapters]..removeAt(index);
    widget.onChanged(next);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'Chapters',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Each subject can have multiple chapters (e.g. War, Rajasthan forts, Environment). These appear on Upload video.',
          style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppTextField(
                label: 'Chapter name',
                controller: _draft,
                enabled: widget.enabled,
                hintText: 'e.g. Medieval Rajasthan',
                onSubmitted: widget.enabled ? (_) => _add() : null,
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 22),
              child: IconButton.filled(
                onPressed: widget.enabled ? _add : null,
                tooltip: 'Add chapter',
                icon: const Icon(Icons.add),
              ),
            ),
          ],
        ),
        if (widget.chapters.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < widget.chapters.length; i++)
                InputChip(
                  label: Text(widget.chapters[i]),
                  onDeleted: widget.enabled ? () => _removeAt(i) : null,
                ),
            ],
          ),
        ],
      ],
    );
  }
}
import 'package:flutter/material.dart';

import '../../widgets.dart';
import 'question_draft.dart';

/// Inline question composer for the Test Builder page (single scrollable flow).
class InlineQuestionBuilder extends StatefulWidget {
  const InlineQuestionBuilder({
    super.key,
    required this.draft,
    required this.onAdd,
    required this.disabled,
    required this.difficulty,
    required this.onDifficultyChanged,
    this.addedCount = 0,
  });

  final QuestionDraft draft;
  final VoidCallback onAdd;
  final bool disabled;
  final String difficulty;
  final ValueChanged<String> onDifficultyChanged;
  final int addedCount;

  @override
  State<InlineQuestionBuilder> createState() => _InlineQuestionBuilderState();
}

class _InlineQuestionBuilderState extends State<InlineQuestionBuilder> {
  static const _border = Color(0xFFE2E8F0);
  static const _navy = Color(0xFF1A2B48);

  QuestionDraft get draft => widget.draft;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text('Question Builder', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: _navy)),
            ),
            Text('${widget.addedCount} added', style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
          ],
        ),
        const SizedBox(height: 14),
        const Text('Question type', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _typeChip('MCQ', QuestionUiType.mcq),
            _typeChip('Multiple Select', QuestionUiType.checkbox),
            _typeChip('True / False', QuestionUiType.trueFalse),
            _typeChip('Short Answer', QuestionUiType.shortAnswer),
            _typeChip('Long Answer', QuestionUiType.descriptive),
          ],
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Question text',
          controller: draft.text,
          isRequired: true,
          maxLines: 5,
          minLines: 3,
          hintText: 'Enter the question students will see…',
          prefixIconData: Icons.help_outline,
          onChanged: (_) => setState(() {}),
        ),
        if (draft.usesOptionsList) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              const Text('Answer options', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              const Text(' *', style: TextStyle(color: Color(0xFFB42318), fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < draft.optionFields.length; i++) _optionRow(i),
          const SizedBox(height: 8),
          if (draft.uiType != QuestionUiType.trueFalse)
            OutlinedButton.icon(
              onPressed: widget.disabled ? null : () => setState(() => draft.addOption()),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add option'),
            ),
        ],
        if (draft.usesTextAnswer) ...[
          const SizedBox(height: 16),
          AppTextField(
            label: draft.uiType == QuestionUiType.shortAnswer ? 'Expected answer' : 'Model answer (optional)',
            controller: draft.model,
            isRequired: draft.uiType == QuestionUiType.shortAnswer,
            maxLines: draft.uiType == QuestionUiType.shortAnswer ? 2 : 4,
            minLines: 2,
            onChanged: (_) => setState(() {}),
          ),
        ],
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, c) {
            final stack = c.maxWidth < 520;
            final marks = SizedBox(
              width: stack ? double.infinity : 160,
              child: AppTextField(
                label: 'Question marks',
                controller: draft.marks,
                isRequired: true,
                keyboardType: TextInputType.number,
                prefixIconData: Icons.star_outline,
                onChanged: (_) => setState(() {}),
              ),
            );
            final diff = SizedBox(
              width: stack ? double.infinity : 200,
              child: AppDropdownField<String>(
                label: 'Difficulty level',
                value: widget.difficulty,
                isRequired: true,
                items: const [
                  DropdownMenuItem(value: 'Easy', child: Text('Easy')),
                  DropdownMenuItem(value: 'Medium', child: Text('Medium')),
                  DropdownMenuItem(value: 'Hard', child: Text('Hard')),
                ],
                onChanged: widget.disabled ? null : (v) => widget.onDifficultyChanged(v ?? 'Medium'),
              ),
            );
            if (stack) {
              return Column(children: [marks, const SizedBox(height: 12), diff]);
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [marks, const SizedBox(width: 12), diff],
            );
          },
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: widget.disabled ? null : () => widget.onAdd(),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF111827),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          icon: const Icon(Icons.add),
          label: const Text('Add question'),
        ),
      ],
    );
  }

  Widget _typeChip(String label, QuestionUiType type) {
    final selected = draft.uiType == type;
    return FilterChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: const Color(0xFF111827),
      labelStyle: TextStyle(
        color: selected ? Colors.white : _navy,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        fontSize: 13,
      ),
      side: BorderSide(color: selected ? const Color(0xFF111827) : _border),
      onSelected: widget.disabled
          ? null
          : (_) {
              setState(() {
                draft.onUiTypeChanged(type);
              });
            },
    );
  }

  Widget _optionRow(int index) {
    final multi = draft.uiType == QuestionUiType.checkbox;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (multi)
            Checkbox(
              value: draft.correctOptionIndices.contains(index),
              onChanged: widget.disabled
                  ? null
                  : (v) {
                      setState(() {
                        if (v == true) {
                          draft.correctOptionIndices.add(index);
                        } else {
                          draft.correctOptionIndices.remove(index);
                        }
                      });
                    },
            )
          else
            Radio<int>(
              value: index,
              groupValue: draft.correctOptionIndex,
              onChanged: widget.disabled ? null : (v) => setState(() => draft.correctOptionIndex = v),
            ),
          Expanded(
            child: AppTextField(
              label: '',
              controller: draft.optionFields[index],
              hintText: 'Option ${String.fromCharCode(65 + index)}',
              onChanged: (_) => setState(() {}),
            ),
          ),
          if (draft.uiType != QuestionUiType.trueFalse && draft.optionFields.length > 2)
            IconButton(
              tooltip: 'Remove option',
              onPressed: widget.disabled
                  ? null
                  : () => setState(() {
                        draft.removeOption(index);
                      }),
              icon: const Icon(Icons.delete_outline, color: Color(0xFFB42318)),
            ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import 'question_draft.dart';

abstract final class _QaTheme {
  static const navy = Color(0xFF1A2B48);
  static const navyLight = Color(0xFF243656);
  static const pageBg = Colors.white;
  static const accentStart = Color(0xFF6366F1);
  static const accentEnd = Color(0xFF3B82F6);
  static const border = Color(0xFFE2E8F0);
  static const focusBorder = Color(0xFF6366F1);
  static const muted = Color(0xFF64748B);
}

class CreateQuestionAnswerPage extends StatefulWidget {
  const CreateQuestionAnswerPage({super.key, this.initial});

  final QuestionDraft? initial;

  @override
  State<CreateQuestionAnswerPage> createState() => _CreateQuestionAnswerPageState();
}

class _CreateQuestionAnswerPageState extends State<CreateQuestionAnswerPage> {
  late QuestionDraft draft;
  bool saving = false;
  bool _handedOff = false;
  List<String> validationErrors = [];
  final _questionFocus = FocusNode();
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    draft = widget.initial ?? QuestionDraft();
    draft.text.addListener(_onChanged);
    draft.explanation.addListener(_onChanged);
    draft.model.addListener(_onChanged);
    for (final c in draft.optionFields) {
      c.addListener(_onChanged);
    }
    _questionFocus.addListener(_onChanged);
  }

  @override
  void dispose() {
    draft.text.removeListener(_onChanged);
    draft.explanation.removeListener(_onChanged);
    draft.model.removeListener(_onChanged);
    for (final c in draft.optionFields) {
      c.removeListener(_onChanged);
    }
    if (widget.initial == null && !_handedOff) draft.dispose();
    _questionFocus.removeListener(_onChanged);
    _questionFocus.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onChanged() => setState(() {});

  Future<void> _submit(QuestionSaveAction action, {bool forPublish = true}) async {
    if (saving) return;
    final errors = draft.validate(forPublish: action != QuestionSaveAction.saveDraft && forPublish);
    setState(() => validationErrors = errors);
    if (errors.isNotEmpty) {
      _scrollCtrl.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      return;
    }
    setState(() => saving = true);
    await Future<void>.delayed(Duration.zero);
    if (!mounted) return;
    setState(() => saving = false);
    _handedOff = true;
    context.pop(QuestionEditorResult(draft: draft, action: action));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _QaTheme.pageBg,
      body: SafeArea(
        child: Column(
          children: [
            _header(context),
            if (validationErrors.isNotEmpty) _errorBanner(),
            Expanded(
              child: LayoutBuilder(
                builder: (context, c) {
                  final wide = c.maxWidth >= 960;
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _typeSidebar(),
                      Expanded(
                        flex: wide ? 5 : 1,
                        child: Scrollbar(
                          controller: _scrollCtrl,
                          child: ListView(
                            controller: _scrollCtrl,
                            padding: const EdgeInsets.fromLTRB(24, 20, 24, 120),
                            children: [
                              _formCard(),
                            ],
                          ),
                        ),
                      ),
                      if (wide)
                        Expanded(
                          flex: 4,
                          child: Container(
                            color: const Color(0xFFF8FAFC),
                            child: _previewPanel(),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
            _stickyFooter(),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: _QaTheme.border)),
      ),
      child: Row(
        children: [
          IconButton(onPressed: saving ? null : () => context.pop(), icon: const Icon(Icons.arrow_back)),
          const SizedBox(width: 8),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Create Question & Answer', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: _QaTheme.navy)),
                Text('Design questions with a live student preview', style: TextStyle(color: _QaTheme.muted, fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorBanner() {
    return Material(
      color: const Color(0xFFFEF2F2),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Fix the following before saving:', style: TextStyle(fontWeight: FontWeight.w600, color: Color(0xFFB42318))),
            for (final e in validationErrors) Text('• $e', style: const TextStyle(color: Color(0xFFB42318))),
          ],
        ),
      ),
    );
  }

  Widget _typeSidebar() {
    return Container(
      width: 220,
      color: _QaTheme.navy,
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text('Question type', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
          ),
          for (final type in QuestionUiType.values) _typeTile(type),
        ],
      ),
    );
  }

  Widget _typeTile(QuestionUiType type) {
    final selected = draft.uiType == type;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        color: selected ? _QaTheme.navyLight : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: saving
              ? null
              : () {
                  setState(() => draft.onUiTypeChanged(type));
                  for (final c in draft.optionFields) {
                    c.removeListener(_onChanged);
                    c.addListener(_onChanged);
                  }
                },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(_iconForType(type), size: 18, color: selected ? Colors.white : Colors.white60),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    QuestionDraft.typeLabel(type),
                    style: TextStyle(color: selected ? Colors.white : Colors.white70, fontSize: 13, fontWeight: selected ? FontWeight.w600 : FontWeight.normal),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  IconData _iconForType(QuestionUiType type) {
    switch (type) {
      case QuestionUiType.mcq:
        return Icons.radio_button_checked_outlined;
      case QuestionUiType.trueFalse:
        return Icons.toggle_on_outlined;
      case QuestionUiType.shortAnswer:
        return Icons.short_text;
      case QuestionUiType.descriptive:
        return Icons.notes_outlined;
      case QuestionUiType.checkbox:
        return Icons.check_box_outlined;
      case QuestionUiType.dropdown:
        return Icons.arrow_drop_down_circle_outlined;
    }
  }

  Widget _formCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _QaTheme.border),
        boxShadow: const [BoxShadow(color: Color(0x0A1A2B48), blurRadius: 16, offset: Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _labeledEditor(
            label: 'Question',
            required: true,
            controller: draft.text,
            focusNode: _questionFocus,
            minHeight: 140,
            maxLength: QuestionDraft.questionMaxLength,
            hint: 'Enter the full question. Use the toolbar for emphasis, formulas, or media markers.',
            toolbar: true,
          ),
          const SizedBox(height: 20),
          _labeledEditor(
            label: 'Explanation (optional)',
            controller: draft.explanation,
            minHeight: 80,
            maxLength: QuestionDraft.explanationMaxLength,
            hint: 'Shown to teachers or in answer keys after submission.',
          ),
          const SizedBox(height: 20),
          _marksField(),
          const SizedBox(height: 24),
          Text('Answer setup', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: _QaTheme.navy.withValues(alpha: 0.9))),
          const SizedBox(height: 4),
          Text(_answerSetupHint(), style: const TextStyle(color: _QaTheme.muted, fontSize: 13)),
          const SizedBox(height: 16),
          _dynamicAnswerEditor(),
          if (MediaQuery.sizeOf(context).width < 960) ...[
            const SizedBox(height: 24),
            Text('Live preview', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: _QaTheme.navy.withValues(alpha: 0.9))),
            const SizedBox(height: 12),
            _previewCard(),
          ],
        ],
      ),
    );
  }

  String _answerSetupHint() {
    switch (draft.uiType) {
      case QuestionUiType.mcq:
        return 'Add options and mark one correct answer.';
      case QuestionUiType.trueFalse:
        return 'Select whether True or False is correct.';
      case QuestionUiType.shortAnswer:
        return 'Provide the expected short text answer.';
      case QuestionUiType.descriptive:
        return 'Optional model answer for reference; long responses are typed by students.';
      case QuestionUiType.checkbox:
        return 'Add options and mark all correct choices.';
      case QuestionUiType.dropdown:
        return 'Add dropdown choices and mark the correct one.';
    }
  }

  Widget _marksField() {
    return SizedBox(
      width: 160,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Marks', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: _QaTheme.navy)),
          const SizedBox(height: 8),
          TextField(
            controller: draft.marks,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
            decoration: InputDecoration(
              hintText: '1',
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: _QaTheme.border)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: _QaTheme.border)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: _QaTheme.focusBorder, width: 2)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _labeledEditor({
    required String label,
    required TextEditingController controller,
    bool required = false,
    FocusNode? focusNode,
    double minHeight = 120,
    int? maxLength,
    String? hint,
    bool toolbar = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: _QaTheme.navy)),
            if (required) const Text(' *', style: TextStyle(color: Color(0xFFB42318), fontWeight: FontWeight.w600)),
          ],
        ),
        if (toolbar) ...[const SizedBox(height: 8), _richToolbar(controller)],
        const SizedBox(height: 8),
        AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: (focusNode?.hasFocus ?? false) ? _QaTheme.focusBorder : _QaTheme.border,
                width: (focusNode?.hasFocus ?? false) ? 2 : 1,
              ),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: minHeight),
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                maxLines: null,
                maxLength: maxLength,
                buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                decoration: InputDecoration(
                  hintText: hint,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.all(16),
                ),
              ),
            ),
          ),
        if (maxLength != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('${controller.text.length} / $maxLength characters', style: const TextStyle(fontSize: 12, color: _QaTheme.muted)),
          ),
      ],
    );
  }

  Widget _richToolbar(TextEditingController controller) {
    void insert(String snippet) {
      final sel = controller.selection;
      final text = controller.text;
      final start = sel.start >= 0 ? sel.start : text.length;
      final end = sel.end >= 0 ? sel.end : text.length;
      final next = text.replaceRange(start, end, snippet);
      controller.text = next;
      controller.selection = TextSelection.collapsed(offset: start + snippet.length);
    }

    Widget btn(IconData icon, String tip, String snippet) {
      return IconButton(
        visualDensity: VisualDensity.compact,
        tooltip: tip,
        onPressed: saving ? null : () => insert(snippet),
        icon: Icon(icon, size: 20, color: _QaTheme.navy),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(10)),
      child: Wrap(
        children: [
          btn(Icons.format_bold, 'Bold (Markdown)', '**text**'),
          btn(Icons.format_italic, 'Italic', '_text_'),
          btn(Icons.functions, 'Formula (LaTeX)', r' \( \frac{a}{b} \) '),
          btn(Icons.image_outlined, 'Image marker', '\n![diagram](url)\n'),
        ],
      ),
    );
  }

  Widget _dynamicAnswerEditor() {
    if (draft.usesTextAnswer) {
      final short = draft.uiType == QuestionUiType.shortAnswer;
      return _labeledEditor(
        label: short ? 'Expected answer' : 'Model answer (optional)',
        controller: draft.model,
        minHeight: short ? 48 : 100,
        hint: short ? 'Exact or keyword answer' : 'Reference answer for evaluators',
        required: short,
      );
    }
    if (draft.uiType == QuestionUiType.trueFalse) {
      return Column(
        children: [
          for (var i = 0; i < draft.optionFields.length; i++)
            RadioListTile<int>(
              value: i,
              groupValue: draft.correctOptionIndex,
              onChanged: saving ? null : (v) => setState(() => draft.correctOptionIndex = v),
              title: Text(draft.optionFields[i].text),
            ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < draft.optionFields.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (draft.uiType == QuestionUiType.checkbox)
                  Checkbox(
                    value: draft.correctOptionIndices.contains(i),
                    onChanged: saving
                        ? null
                        : (v) {
                            setState(() {
                              if (v == true) {
                                draft.correctOptionIndices.add(i);
                              } else {
                                draft.correctOptionIndices.remove(i);
                              }
                            });
                          },
                  )
                else
                  Radio<int>(
                    value: i,
                    groupValue: draft.correctOptionIndex,
                    onChanged: saving ? null : (v) => setState(() => draft.correctOptionIndex = v),
                  ),
                Expanded(
                  child: TextField(
                    controller: draft.optionFields[i],
                    decoration: InputDecoration(
                      labelText: 'Option ${i + 1}',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                if (draft.uiType != QuestionUiType.trueFalse)
                  IconButton(
                    onPressed: saving || draft.optionFields.length <= 2 ? null : () => setState(() => draft.removeOption(i)),
                    icon: const Icon(Icons.remove_circle_outline, color: Color(0xFFB42318)),
                  ),
              ],
            ),
          ),
        if (draft.uiType != QuestionUiType.trueFalse)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(onPressed: saving ? null : () => setState(() => draft.addOption()), icon: const Icon(Icons.add), label: const Text('Add option')),
          ),
      ],
    );
  }

  Widget _previewPanel() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text('Live preview', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: _QaTheme.navy)),
        const SizedBox(height: 4),
        const Text('How students will see this question', style: TextStyle(color: _QaTheme.muted, fontSize: 13)),
        const SizedBox(height: 16),
        _previewCard(),
      ],
    );
  }

  Widget _previewCard() {
    final q = draft.text.text.trim().isEmpty ? 'Your question will appear here…' : draft.text.text.trim();
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _QaTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: _QaTheme.accentStart.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
            child: Text(QuestionDraft.typeLabel(draft.uiType), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _QaTheme.accentStart)),
          ),
          const SizedBox(height: 12),
          Text(q, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.4)),
          const SizedBox(height: 8),
          Text('${draft.marks.text.trim().isEmpty ? '1' : draft.marks.text.trim()} marks', style: const TextStyle(color: _QaTheme.muted, fontSize: 12)),
          const Divider(height: 28),
          ..._previewAnswers(),
        ],
      ),
    );
  }

  List<Widget> _previewAnswers() {
    if (draft.usesTextAnswer) {
      final lines = draft.uiType == QuestionUiType.descriptive ? 4 : 1;
      return [
        TextField(
          enabled: false,
          maxLines: lines,
          decoration: InputDecoration(
            hintText: draft.uiType == QuestionUiType.descriptive ? 'Student writes a long answer…' : 'Student types answer…',
            filled: true,
            fillColor: const Color(0xFFF8FAFC),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ];
    }
    if (draft.uiType == QuestionUiType.dropdown) {
      return [
        InputDecorator(
          decoration: InputDecoration(
            labelText: 'Select answer',
            filled: true,
            fillColor: const Color(0xFFF8FAFC),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: Text(draft.optionFields.isNotEmpty ? draft.optionFields.first.text : '—', style: const TextStyle(color: _QaTheme.muted)),
        ),
      ];
    }
    return [
      for (var i = 0; i < draft.optionFields.length; i++)
        if (draft.optionFields[i].text.trim().isNotEmpty)
          draft.uiType == QuestionUiType.checkbox
              ? CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: false,
                  onChanged: null,
                  title: Text(draft.optionFields[i].text),
                )
              : RadioListTile<int>(
                  value: i,
                  groupValue: null,
                  onChanged: null,
                  title: Text(draft.optionFields[i].text),
                ),
    ];
  }

  Widget _stickyFooter() {
    return Material(
      elevation: 8,
      color: Colors.white,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + MediaQuery.paddingOf(context).bottom),
        child: Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.end,
          children: [
            TextButton(onPressed: saving ? null : () => context.pop(), child: const Text('Cancel')),
            OutlinedButton(onPressed: saving ? null : () => _submit(QuestionSaveAction.saveDraft, forPublish: false), child: const Text('Save as Draft')),
            _gradientButton(
              label: saving ? 'Saving…' : 'Save Question',
              onPressed: saving ? null : () => _submit(QuestionSaveAction.save),
            ),
            _gradientButton(
              label: 'Save & Add Another',
              onPressed: saving ? null : () => _submit(QuestionSaveAction.saveAndAnother),
            ),
          ],
        ),
      ),
    );
  }

  Widget _gradientButton({required String label, VoidCallback? onPressed}) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: onPressed == null
            ? null
            : const LinearGradient(colors: [_QaTheme.accentStart, _QaTheme.accentEnd]),
        color: onPressed == null ? Colors.grey.shade300 : null,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Text(label, style: TextStyle(color: onPressed == null ? Colors.grey.shade600 : Colors.white, fontWeight: FontWeight.w600)),
          ),
        ),
      ),
    );
  }
}

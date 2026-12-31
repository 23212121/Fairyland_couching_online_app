import 'package:flutter/material.dart';

/// UI question kinds mapped to backend [answerType]: RADIO, CHECKBOX, TEXTAREA, DROPDOWN.
enum QuestionUiType {
  mcq,
  trueFalse,
  shortAnswer,
  descriptive,
  checkbox,
  dropdown,
}

class QuestionEditorResult {
  const QuestionEditorResult({required this.draft, required this.action});

  final QuestionDraft draft;
  final QuestionSaveAction action;
}

enum QuestionSaveAction { save, saveDraft, saveAndAnother, cancel }

class QuestionDraft {
  QuestionDraft({QuestionUiType type = QuestionUiType.mcq}) : uiType = type {
    if (type == QuestionUiType.trueFalse) {
      _ensureTrueFalseOptions();
    } else if (optionFields.isEmpty) {
      optionFields.addAll([TextEditingController(text: 'Option A'), TextEditingController(text: 'Option B')]);
    }
  }

  final text = TextEditingController();
  final explanation = TextEditingController();
  final marks = TextEditingController(text: '1');
  final model = TextEditingController();
  QuestionUiType uiType;
  final List<TextEditingController> optionFields = [];
  /// For MCQ / dropdown / true-false: index of correct option. For checkbox: indices in [correctOptionIndices].
  int? correctOptionIndex;
  final Set<int> correctOptionIndices = {};

  static const int questionMaxLength = 4000;
  static const int explanationMaxLength = 2000;

  String get apiAnswerType {
    switch (uiType) {
      case QuestionUiType.mcq:
      case QuestionUiType.trueFalse:
        return 'RADIO';
      case QuestionUiType.checkbox:
        return 'CHECKBOX';
      case QuestionUiType.dropdown:
        return 'DROPDOWN';
      case QuestionUiType.shortAnswer:
      case QuestionUiType.descriptive:
        return 'TEXTAREA';
    }
  }

  static String typeLabel(QuestionUiType type) {
    switch (type) {
      case QuestionUiType.mcq:
        return 'Multiple choice (MCQ)';
      case QuestionUiType.trueFalse:
        return 'True / False';
      case QuestionUiType.shortAnswer:
        return 'Short answer';
      case QuestionUiType.descriptive:
        return 'Descriptive';
      case QuestionUiType.checkbox:
        return 'Checkbox (multi-select)';
      case QuestionUiType.dropdown:
        return 'Dropdown';
    }
  }

  static QuestionUiType uiTypeFromApi(String? answerType, List<Map<String, dynamic>> options) {
    switch (answerType) {
      case 'CHECKBOX':
        return QuestionUiType.checkbox;
      case 'DROPDOWN':
        return QuestionUiType.dropdown;
      case 'TEXTAREA':
        return QuestionUiType.descriptive;
      case 'RADIO':
      default:
        if (options.length == 2) {
          final v = options.map((o) => o['value']?.toString().toLowerCase()).toList();
          if (v.contains('true') && v.contains('false')) return QuestionUiType.trueFalse;
        }
        return QuestionUiType.mcq;
    }
  }

  factory QuestionDraft.fromApiMap(Map<String, dynamic> item) {
    final options = (item['options'] as List? ?? []).map((o) => Map<String, dynamic>.from(o as Map)).toList();
    final draft = QuestionDraft(type: uiTypeFromApi(item['answerType']?.toString(), options));
    draft.text.text = item['text']?.toString() ?? '';
    draft.marks.text = item['marks']?.toString() ?? '1';
    final correct = options.where((o) => o['correct'] == true).map((o) => o['value']?.toString() ?? '').toList();
    draft.model.text = item['modelAnswer']?.toString().isNotEmpty == true ? item['modelAnswer'].toString() : correct.join(', ');
    if (draft.usesOptionsList) {
      for (final c in draft.optionFields) {
        c.dispose();
      }
      draft.optionFields.clear();
      for (final o in options) {
        draft.optionFields.add(TextEditingController(text: o['value']?.toString() ?? ''));
      }
      if (draft.optionFields.isEmpty) {
        draft.optionFields.addAll([TextEditingController(text: 'Option A'), TextEditingController(text: 'Option B')]);
      }
      for (var i = 0; i < options.length; i++) {
        if (options[i]['correct'] == true) {
          draft.correctOptionIndex = i;
          draft.correctOptionIndices.add(i);
        }
      }
      if (draft.correctOptionIndex == null && draft.correctOptionIndices.isEmpty) {
        final expected = draft.model.text
            .split(RegExp(r'[,\n]'))
            .map((part) => part.trim().toLowerCase())
            .where((part) => part.isNotEmpty)
            .toSet();
        for (var i = 0; i < draft.optionFields.length; i++) {
          if (expected.contains(draft.optionFields[i].text.trim().toLowerCase())) {
            draft.correctOptionIndex ??= i;
            draft.correctOptionIndices.add(i);
          }
        }
      }
      if (draft.uiType == QuestionUiType.trueFalse) draft._ensureTrueFalseOptions();
    }
    return draft;
  }

  bool get usesOptionsList =>
      uiType == QuestionUiType.mcq || uiType == QuestionUiType.trueFalse || uiType == QuestionUiType.checkbox || uiType == QuestionUiType.dropdown;

  bool get usesTextAnswer => uiType == QuestionUiType.shortAnswer || uiType == QuestionUiType.descriptive;

  void onUiTypeChanged(QuestionUiType next) {
    uiType = next;
    if (next == QuestionUiType.trueFalse) {
      _ensureTrueFalseOptions();
      correctOptionIndices.clear();
      correctOptionIndex = 0;
      model.text = 'True';
    } else if (usesOptionsList && optionFields.isEmpty) {
      optionFields.addAll([TextEditingController(text: 'Option A'), TextEditingController(text: 'Option B')]);
    }
  }

  void _ensureTrueFalseOptions() {
    for (final c in optionFields) {
      c.dispose();
    }
    optionFields.clear();
    optionFields.add(TextEditingController(text: 'True'));
    optionFields.add(TextEditingController(text: 'False'));
  }

  List<String> optionValues() {
    final values = <String>[];
    for (final c in optionFields) {
      final value = c.text.trim();
      if (value.isEmpty) continue;
      values.add(value);
    }
    return values;
  }

  bool _optionIsCorrect(int index) {
    if (uiType == QuestionUiType.checkbox) return correctOptionIndices.contains(index);
    return correctOptionIndex == index;
  }

  String resolvedModelAnswer() {
    if (usesTextAnswer) return model.text.trim();
    if (uiType == QuestionUiType.checkbox) {
      final parts = <String>[];
      for (var i = 0; i < optionFields.length; i++) {
        if (correctOptionIndices.contains(i)) parts.add(optionFields[i].text.trim());
      }
      if (parts.isNotEmpty) return parts.join(', ');
      return model.text.trim();
    }
    if (correctOptionIndex != null && correctOptionIndex! >= 0 && correctOptionIndex! < optionFields.length) {
      return optionFields[correctOptionIndex!].text.trim();
    }
    return model.text.trim();
  }

  Map<String, dynamic> toQuestionPayload() {
    final type = apiAnswerType;
    return {
      'text': _withExplanation(text.text.trim()),
      'answerType': type,
      'marks': num.parse(marks.text.trim()),
      'evaluationMode': 'AUTO',
      if (resolvedModelAnswer().isNotEmpty) 'modelAnswer': resolvedModelAnswer(),
      'options': [
        if (type != 'TEXTAREA')
          for (var i = 0; i < optionFields.length; i++)
            if (optionFields[i].text.trim().isNotEmpty)
              {
                'value': optionFields[i].text.trim(),
                'correct': _optionIsCorrect(i),
              },
      ],
    };
  }

  String _withExplanation(String questionText) {
    final exp = explanation.text.trim();
    if (exp.isEmpty) return questionText;
    return '$questionText\n\n---\nExplanation: $exp';
  }

  List<String> validate({required bool forPublish}) {
    final errors = <String>[];
    if (text.text.trim().isEmpty) errors.add('Question text is required.');
    if (text.text.trim().length > questionMaxLength) errors.add('Question exceeds $questionMaxLength characters.');
    if (explanation.text.trim().length > explanationMaxLength) errors.add('Explanation exceeds $explanationMaxLength characters.');
    final marksNum = num.tryParse(marks.text.trim());
    if (marksNum == null || marksNum <= 0) errors.add('Marks must be greater than zero.');
    if (usesOptionsList) {
      try {
        final opts = optionValues();
        if (opts.length < 2) errors.add('Add at least two answer options.');
        if (forPublish) {
          final right = resolvedModelAnswer();
          if (right.isEmpty) errors.add('Select or enter the correct answer.');
        }
      } on StateError catch (e) {
        errors.add(e.message.toString());
      }
    } else if (forPublish && uiType == QuestionUiType.shortAnswer && model.text.trim().isEmpty) {
      errors.add('Enter the expected short answer.');
    }
    return errors;
  }

  void dispose() {
    text.dispose();
    explanation.dispose();
    marks.dispose();
    model.dispose();
    for (final c in optionFields) {
      c.dispose();
    }
  }

  void addOption() {
    optionFields.add(TextEditingController(text: 'Option ${String.fromCharCode(65 + optionFields.length)}'));
  }

  void removeOption(int index) {
    if (optionFields.length <= 2 || uiType == QuestionUiType.trueFalse) return;
    optionFields.removeAt(index).dispose();
    correctOptionIndices.remove(index);
    if (correctOptionIndex == index) correctOptionIndex = null;
  }
}

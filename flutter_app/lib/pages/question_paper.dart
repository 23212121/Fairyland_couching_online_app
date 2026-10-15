import 'package:flutter/material.dart';

class QuestionPaper extends StatelessWidget {
  const QuestionPaper({super.key, required this.questions, this.showCorrect = false});

  final List<Map<String, dynamic>> questions;
  final bool showCorrect;

  @override
  Widget build(BuildContext context) {
    final ordered = [...questions]..sort((a, b) => ((a['order'] as num?) ?? 0).compareTo((b['order'] as num?) ?? 0));
    if (ordered.isEmpty) return const Text('No questions in this test yet.');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var index = 0; index < ordered.length; index++) ...[
          Text('${index + 1}. ${ordered[index]['text'] ?? ''}', style: Theme.of(context).textTheme.titleMedium),
          Text(_typeLabel(ordered[index]['answerType']?.toString()), style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 4),
          _options(ordered[index]),
          const SizedBox(height: 16),
        ],
      ],
    );
  }

  String _typeLabel(String? type) {
    switch (type) {
      case 'CHECKBOX':
        return 'Checkbox';
      case 'DROPDOWN':
        return 'Dropdown';
      case 'TEXTAREA':
        return 'Written answer';
      default:
        return 'Radio button';
    }
  }

  Widget _options(Map<String, dynamic> question) {
    final options = (question['options'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final type = question['answerType']?.toString();
    if (type == 'TEXTAREA') {
      final model = question['modelAnswer']?.toString() ?? '';
      return InputDecorator(
        decoration: const InputDecoration(labelText: 'Answer'),
        child: Text(showCorrect && model.isNotEmpty ? model : 'Written answer'),
      );
    }
    if (type == 'DROPDOWN') {
      final correct = options.where((option) => option['correct'] == true);
      final selected = showCorrect && correct.isNotEmpty ? correct.first['id'].toString() : null;
      return IgnorePointer(
        child: DropdownButtonFormField<String>(
          key: ValueKey('${question['id']}-$selected'),
          isExpanded: true,
          initialValue: options.any((option) => option['id'].toString() == selected) ? selected : null,
          decoration: const InputDecoration(labelText: 'Options'),
          items: [
            for (final option in options) DropdownMenuItem(value: option['id'].toString(), child: Text(option['value']?.toString() ?? '')),
          ],
          onChanged: (_) {},
        ),
      );
    }
    if (type == 'CHECKBOX') {
      return IgnorePointer(
        child: Column(
          children: [
            for (final option in options)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: showCorrect && option['correct'] == true,
                title: Text(option['value']?.toString() ?? ''),
                onChanged: (_) {},
              ),
          ],
        ),
      );
    }
    final correct = options.where((option) => option['correct'] == true);
    final selected = showCorrect && correct.isNotEmpty ? correct.first['id'].toString() : '';
    return IgnorePointer(
      child: RadioGroup<String>(
        groupValue: selected,
        onChanged: (_) {},
        child: Column(
          children: [
            for (final option in options)
              RadioListTile<String>(
                contentPadding: EdgeInsets.zero,
                value: option['id'].toString(),
                title: Text(option['value']?.toString() ?? ''),
              ),
          ],
        ),
      ),
    );
  }
}

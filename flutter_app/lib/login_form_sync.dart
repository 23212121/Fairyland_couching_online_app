import 'package:flutter/material.dart';

import 'widgets/web_text_sync.dart';

/// Web semantics inputs can desync from [TextEditingController] — merge before sign-in.
Future<void> dismissLoginKeyboard() async {
  FocusManager.instance.primaryFocus?.unfocus();
  await Future<void>.delayed(const Duration(milliseconds: 80));
}

String readLoginField(TextEditingController controller, String label, {bool required = true}) {
  final direct = controller.text;
  if (direct.isNotEmpty) return direct;
  final dom = WebTextSync.valueFor(label: label, isRequired: required);
  if (dom != null && dom.isNotEmpty) {
    controller.value = TextEditingValue(
      text: dom,
      selection: TextSelection.collapsed(offset: dom.length),
    );
    return dom;
  }
  return direct;
}
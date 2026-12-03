import 'dart:async';
import 'dart:html' as html;

/// Flutter web types into FLT-SEMANTICS overlay inputs that can desync from
/// [TextEditingController]. This copies overlay values by accessible name.
class WebTextSync {
  String? _label;
  String? _hint;
  bool _required = false;
  Timer? _poll;
  void Function(String value)? _onValue;
  String? _last;

  void attach(void Function(String value) onValue, {String? label, String? hint, bool isRequired = false}) {
    detach();
    _onValue = onValue;
    _label = label;
    _hint = hint;
    _required = isRequired;
    _emit();
    _poll = Timer.periodic(const Duration(milliseconds: 100), (_) => _emit());
  }

  void detach() {
    _emit();
    _poll?.cancel();
    _poll = null;
    _onValue = null;
    _label = null;
    _hint = null;
    _last = null;
  }

  static String? valueFor({String? label, String? hint, bool isRequired = false}) {
    final names = <String>{
      if (label != null && label.trim().isNotEmpty) label.trim(),
      if (label != null && isRequired) '${label.trim()} *',
      if (hint != null && hint.trim().isNotEmpty) hint.trim(),
    };
    if (names.isEmpty) {
      final el = html.document.activeElement;
      if (el is html.InputElement) return el.value;
      if (el is html.TextAreaElement) return el.value;
      return null;
    }
    for (final el in html.document.querySelectorAll('input, textarea')) {
      final aria = (el.getAttribute('aria-label') ?? '').trim();
      if (!names.contains(aria)) continue;
      if (el is html.InputElement) return el.value;
      if (el is html.TextAreaElement) return el.value;
    }
    return null;
  }

  void _emit() {
    final value = valueFor(label: _label, hint: _hint, isRequired: _required);
    if (value == null || value == _last) return;
    _last = value;
    _onValue?.call(value);
  }
}

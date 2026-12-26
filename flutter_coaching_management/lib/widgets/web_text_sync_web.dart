import 'dart:async';
import 'dart:html' as html;

/// Flutter web types into FLT-SEMANTICS overlay inputs that can desync from
/// [TextEditingController]. This copies overlay values by accessible name.
class WebTextSync {
  String? _label;
  String? _hint;
  bool _required = false;
  String? _seed;
  bool _focused = false;
  Timer? _poll;
  void Function(String value)? _onValue;
  String? _last;

  void attach(
    void Function(String value) onValue, {
    String? label,
    String? hint,
    bool isRequired = false,
    String? seed,
    bool focused = false,
  }) {
    _onValue = onValue;
    _label = label;
    _hint = hint;
    _required = isRequired;
    _seed = seed;
    _focused = focused;
    _poll ??= Timer.periodic(const Duration(milliseconds: 100), (_) => _emit());
    _seedOverlay();
    _emit();
  }

  void detach() {
    _poll?.cancel();
    _poll = null;
    _onValue = null;
    _label = null;
    _hint = null;
    _seed = null;
    _focused = false;
    _last = null;
  }

  static String? valueFor({String? label, String? hint, bool isRequired = false}) {
    for (final el in _namedInputs(label: label, hint: hint, isRequired: isRequired)) {
      if (el is html.InputElement) return el.value;
      if (el is html.TextAreaElement) return el.value;
    }
    if (label == null && hint == null) {
      final el = html.document.activeElement;
      if (el is html.InputElement) return el.value;
      if (el is html.TextAreaElement) return el.value;
    }
    return null;
  }

  static Iterable<html.Element> _namedInputs({String? label, String? hint, bool isRequired = false}) {
    final names = <String>{
      if (label != null && label.trim().isNotEmpty) label.trim(),
      if (label != null && isRequired) '${label.trim()} *',
      if (hint != null && hint.trim().isNotEmpty) hint.trim(),
    };
    if (names.isEmpty) return const [];
    return html.document.querySelectorAll('input, textarea').where((el) {
      final aria = (el.getAttribute('aria-label') ?? '').trim();
      return names.contains(aria);
    });
  }

  void _seedOverlay() {
    final seed = _seed;
    if (seed == null || seed.isEmpty) return;
    for (final el in _namedInputs(label: _label, hint: _hint, isRequired: _required)) {
      if (el is html.InputElement && (el.value == null || el.value!.isEmpty)) {
        el.value = seed;
      } else if (el is html.TextAreaElement && (el.value == null || el.value!.isEmpty)) {
        el.value = seed;
      }
    }
  }

  void _emit() {
    if (!_focused) _seedOverlay();
    final value = valueFor(label: _label, hint: _hint, isRequired: _required);
    if (value == null || value == _last) return;
    if (value.isEmpty && !_focused) {
      _seedOverlay();
      return;
    }
    _last = value;
    _onValue?.call(value);
  }
}

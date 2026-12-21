/// No-op on non-web platforms.
class WebTextSync {
  void attach(
    void Function(String value) onValue, {
    String? label,
    String? hint,
    bool isRequired = false,
    String? seed,
    bool focused = false,
  }) {}

  void detach() {}

  static String? valueFor({String? label, String? hint, bool isRequired = false}) => null;
}

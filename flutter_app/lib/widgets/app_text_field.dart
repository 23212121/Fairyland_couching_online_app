import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// Vertical spacing between stacked form fields.
class AppFormFieldGap extends StatelessWidget {
  const AppFormFieldGap({super.key, this.height = AppFieldMetrics.gap});

  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(height: height);
}

/// Premium coaching-app text field — theme-driven, reusable across forms.
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    this.label,
    this.hintText,
    this.controller,
    this.validator,
    this.keyboardType,
    this.prefixIcon,
    this.prefixIconData,
    this.suffixIcon,
    this.obscureText = false,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.isRequired = false,
    this.enabled = true,
    this.readOnly = false,
    this.onChanged,
    this.onSubmitted,
    this.onTap,
    this.textInputAction,
    this.helperText,
    this.focusNode,
    this.autofillHints,
    this.inputFormatters,
    this.textCapitalization = TextCapitalization.none,
    this.compact = false,
    this.fillColor,
    this.showPasswordToggle = true,
    this.chatStyle = false,
  });

  final String? label;
  final String? hintText;
  final TextEditingController? controller;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final Widget? prefixIcon;
  final IconData? prefixIconData;
  final Widget? suffixIcon;
  final bool obscureText;
  final int maxLines;
  final int? minLines;
  final int? maxLength;
  final bool isRequired;
  final bool enabled;
  final bool readOnly;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onTap;
  final TextInputAction? textInputAction;
  final String? helperText;
  final FocusNode? focusNode;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final TextCapitalization textCapitalization;
  final bool compact;
  final Color? fillColor;
  final bool showPasswordToggle;
  final bool chatStyle;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  late FocusNode _focusNode;
  bool _ownsFocus = false;
  bool _obscured = true;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _obscured = widget.obscureText;
    if (widget.focusNode != null) {
      _focusNode = widget.focusNode!;
    } else {
      _focusNode = FocusNode();
      _ownsFocus = true;
    }
    _focusNode.addListener(_onFocus);
  }

  @override
  void didUpdateWidget(covariant AppTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.obscureText != oldWidget.obscureText) {
      _obscured = widget.obscureText;
    }
  }

  void _onFocus() {
    if (_focused != _focusNode.hasFocus) {
      setState(() => _focused = _focusNode.hasFocus);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocus);
    if (_ownsFocus) _focusNode.dispose();
    super.dispose();
  }

  Widget? _buildPrefix() {
    if (widget.prefixIcon != null) return widget.prefixIcon;
    if (widget.prefixIconData != null) {
      return Icon(widget.prefixIconData, size: 22);
    }
    return null;
  }

  Widget? _buildSuffix() {
    if (widget.suffixIcon != null) return widget.suffixIcon;
    if (widget.obscureText && widget.showPasswordToggle && widget.enabled) {
      return IconButton(
        tooltip: _obscured ? 'Show password' : 'Hide password',
        onPressed: () => setState(() => _obscured = !_obscured),
        icon: Icon(_obscured ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 22),
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    var decoration = appInputDecoration(
      label: widget.label,
      hintText: widget.hintText,
      helperText: widget.helperText,
      prefixIcon: _buildPrefix(),
      suffixIcon: _buildSuffix(),
      isRequired: widget.isRequired,
      enabled: widget.enabled,
      compact: widget.compact,
      fillColor: widget.fillColor,
    ).applyDefaults(theme.inputDecorationTheme);

    if (widget.chatStyle) {
      const r = 24.0;
      OutlineInputBorder pill(Color color, [double w = 1]) => OutlineInputBorder(
            borderRadius: BorderRadius.circular(r),
            borderSide: BorderSide(color: color, width: w),
          );
      decoration = decoration.copyWith(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        border: pill(Colors.transparent),
        enabledBorder: pill(Colors.transparent),
        focusedBorder: pill(AppColors.primary, 1.2),
        errorBorder: pill(AppColors.error),
        focusedErrorBorder: pill(AppColors.error, 1.2),
      );
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppFieldMetrics.radius + 1),
        boxShadow: _focused && widget.enabled
            ? [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.14),
                  blurRadius: AppFieldMetrics.focusShadowBlur,
                  offset: const Offset(0, 2),
                ),
              ]
            : const [],
      ),
      child: TextFormField(
        controller: widget.controller,
        validator: widget.validator,
        focusNode: _focusNode,
        keyboardType: widget.keyboardType,
        textInputAction: widget.textInputAction,
        obscureText: widget.obscureText && _obscured,
        maxLines: widget.obscureText ? 1 : widget.maxLines,
        minLines: widget.minLines,
        maxLength: widget.maxLength,
        enabled: widget.enabled,
        readOnly: widget.readOnly,
        onChanged: widget.onChanged,
        onFieldSubmitted: widget.onSubmitted,
        onTap: widget.onTap,
        autofillHints: widget.autofillHints,
        inputFormatters: widget.inputFormatters,
        textCapitalization: widget.textCapitalization,
        style: theme.textTheme.bodyLarge?.copyWith(
          color: widget.enabled ? AppColors.ink : AppColors.helper,
          fontWeight: FontWeight.w500,
        ),
        decoration: decoration,
      ),
    );
  }
}

/// Dropdown with the same visual language as [AppTextField].
class AppDropdownField<T> extends StatefulWidget {
  const AppDropdownField({
    super.key,
    required this.items,
    this.label,
    this.value,
    this.onChanged,
    this.helperText,
    this.isRequired = false,
    this.enabled = true,
    this.prefixIconData,
    this.hint,
    this.isExpanded = true,
    this.selectedItemBuilder,
    this.compact = false,
  });

  final List<DropdownMenuItem<T>> items;
  final String? label;
  final T? value;
  final ValueChanged<T?>? onChanged;
  final String? helperText;
  final bool isRequired;
  final bool enabled;
  final IconData? prefixIconData;
  final Widget? hint;
  final bool isExpanded;
  final DropdownButtonBuilder? selectedItemBuilder;
  final bool compact;

  @override
  State<AppDropdownField<T>> createState() => _AppDropdownFieldState<T>();
}

class _AppDropdownFieldState<T> extends State<AppDropdownField<T>> {
  Object? _syncKey;

  @override
  void didUpdateWidget(AppDropdownField<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _maybeSyncRequiredSelection();
  }

  @override
  void initState() {
    super.initState();
    _maybeSyncRequiredSelection();
  }

  void _maybeSyncRequiredSelection() {
    if (!widget.isRequired || widget.onChanged == null || widget.items.isEmpty) return;
    final key = Object.hashAll([widget.items.length, widget.items.first.value, widget.value]);
    if (_syncKey == key) return;
    _syncKey = key;
    final current = widget.value;
    final valid = current != null && widget.items.any((item) => item.value == current);
    if (valid) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onChanged!(widget.items.first.value);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final decoration = appInputDecoration(
      label: widget.label,
      helperText: widget.helperText,
      prefixIcon: widget.prefixIconData == null ? null : Icon(widget.prefixIconData, size: 22),
      isRequired: widget.isRequired,
      enabled: widget.enabled,
      compact: widget.compact,
    ).applyDefaults(theme.inputDecorationTheme);

    if (widget.items.isEmpty) {
      return InputDecorator(
        decoration: decoration,
        child: Text(
          widget.value?.toString() ?? '—',
          style: theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor),
        ),
      );
    }

    T? selected = widget.value;
    final valueInList = selected != null && widget.items.any((item) => item.value == selected);
    if (widget.isRequired) {
      if (!valueInList) selected = widget.items.first.value;
    } else if (!valueInList) {
      selected = null;
    }

    // Use DropdownButton (not FormField) so parent [value] stays in sync on web without null assert failures.
    return InputDecorator(
      decoration: decoration,
      isEmpty: selected == null,
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          isExpanded: widget.isExpanded,
          value: selected,
          hint: widget.hint ?? Text(widget.label ?? 'Select', style: theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor)),
          items: widget.items,
          selectedItemBuilder: widget.selectedItemBuilder,
          onChanged: widget.enabled ? widget.onChanged : null,
        ),
      ),
    );
  }
}

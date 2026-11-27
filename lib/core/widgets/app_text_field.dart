import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../utils/auto_direction.dart';

/// Text field used everywhere:
/// - its direction follows what is typed (Arabic → RTL, Latin → LTR) unless [forceLtr] (phones, emails, usernames);
/// - it owns its FocusNode when none is given (switching the UI language never kills typing);
/// - required/optional is shown in the label.
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.helper,
    this.required = false,
    this.requiredMark,
    this.optionalMark,
    this.validator,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
    this.onChanged,
    this.forceLtr = false,
    this.obscureText = false,
    this.suffix,
    this.prefixIcon,
    this.maxLines = 1,
    this.maxLength,
    this.inputFormatters,
    this.autofillHints,
    this.focusNode,
    this.enabled = true,
    this.autofocus = false,
    this.errorText,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? helper;
  final bool required;
  final String? requiredMark;
  final String? optionalMark;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final bool forceLtr;
  final bool obscureText;
  final Widget? suffix;
  final IconData? prefixIcon;
  final int maxLines;
  final int? maxLength;
  final List<TextInputFormatter>? inputFormatters;
  final Iterable<String>? autofillHints;
  final FocusNode? focusNode;
  final bool enabled;
  final bool autofocus;
  final String? errorText;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  FocusNode? _own;
  TextDirection? _dir;

  FocusNode get _focus => widget.focusNode ?? (_own ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _dir = directionOf(widget.controller.text);
    widget.controller.addListener(_onText);
  }

  @override
  void didUpdateWidget(covariant AppTextField old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_onText);
      widget.controller.addListener(_onText);
    }
  }

  void _onText() {
    final d = directionOf(widget.controller.text);
    if (d != _dir && mounted) setState(() => _dir = d);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onText);
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mark = widget.required ? widget.requiredMark : widget.optionalMark;
    final dir = widget.forceLtr ? TextDirection.ltr : _dir;
    return TextFormField(
      controller: widget.controller,
      focusNode: _focus,
      enabled: widget.enabled,
      autofocus: widget.autofocus,
      obscureText: widget.obscureText,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      onFieldSubmitted: widget.onSubmitted,
      onChanged: widget.onChanged,
      textDirection: dir,
      maxLines: widget.obscureText ? 1 : widget.maxLines,
      maxLength: widget.maxLength,
      inputFormatters: widget.inputFormatters,
      autofillHints: widget.autofillHints,
      validator: widget.validator,
      decoration: InputDecoration(
        labelText: mark == null ? widget.label : '${widget.label} ($mark)',
        hintText: widget.hint,
        hintTextDirection: dir,
        helperText: widget.helper,
        helperMaxLines: 3,
        errorText: widget.errorText,
        errorMaxLines: 3,
        prefixIcon: widget.prefixIcon == null ? null : Icon(widget.prefixIcon),
        suffixIcon: widget.suffix,
      ),
    );
  }
}

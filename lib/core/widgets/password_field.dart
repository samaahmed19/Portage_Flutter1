import 'package:flutter/material.dart';

import 'app_text_field.dart';
import 'password_mascot.dart';

/// Password field with show/hide, watched by the team's bear ([PasswordMascot]):
/// eyes open when not typing, paws over the eyes while a hidden password is typed, one eye peeking
/// when the password is shown. Inside a [PasswordMascotScope] the scope's single bear reacts;
/// otherwise the field draws its own bear next to it.
/// The field owns its FocusNode, so changing language or rebuilding never drops what is being typed.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    this.validator,
    this.onSubmitted,
    this.textInputAction,
    this.autofillHints,
    this.showMascot = true,
    this.showLabel = 'Show',
    this.hideLabel = 'Hide',
  });

  final TextEditingController controller;
  final String label;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;

  /// false = no bear at all (e.g. a secondary field in a dialog that already has one).
  final bool showMascot;
  final String showLabel;
  final String hideLabel;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  final _focus = FocusNode();
  bool _obscure = true;

  /// Show / hide, then keep (or put) the cursor in the field so the bear follows at once:
  /// hidden + typing = paws over the eyes, shown + typing = one eye peeking.
  void _toggle() {
    setState(() => _obscure = !_obscure);
    if (!_focus.hasFocus) _focus.requestFocus();
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final field = AppTextField(
      controller: widget.controller,
      label: widget.label,
      focusNode: _focus,
      obscureText: _obscure,
      forceLtr: true,
      validator: widget.validator,
      onSubmitted: widget.onSubmitted,
      textInputAction: widget.textInputAction,
      autofillHints: widget.autofillHints,
      prefixIcon: Icons.lock_outline,
      // ExcludeFocus: clicking the eye must not take the focus away from the field (it used to: the keyboard
      // closed on phones, the cursor vanished on web, and the bear saw "not typing" instead of peeking).
      suffix: ExcludeFocus(
        child: IconButton(
          tooltip: _obscure ? widget.showLabel : widget.hideLabel,
          icon: Icon(_obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined),
          onPressed: _toggle,
        ),
      ),
    );
    if (!widget.showMascot) return field;
    final inScope = PasswordMascotScope.maybeOf(context) != null;
    // As in CS Gawda's AppPasswordField: the bear listens to the field's own FocusNode (no extra Focus wrapper).
    return PasswordMascotField(obscure: _obscure, focusNode: _focus, size: inScope ? 76 : 64, child: field);
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_text_field.dart';

/// Password field with show/hide and the bear that covers its eyes (peeks with one eye when shown).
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
  final bool showMascot;
  final String showLabel;
  final String hideLabel;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  final _focus = FocusNode();
  bool _obscure = true;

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
      suffix: IconButton(
        tooltip: _obscure ? widget.showLabel : widget.hideLabel,
        icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
        onPressed: () => setState(() => _obscure = !_obscure),
      ),
    );
    if (!widget.showMascot) return field;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: field),
        const SizedBox(width: 8),
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: PasswordMascot(covering: _obscure, size: 52),
        ),
      ],
    );
  }
}

/// A small bear drawn in code (no image files). Paws cover the eyes while the password is hidden.
class PasswordMascot extends StatelessWidget {
  const PasswordMascot({super.key, required this.covering, this.size = 56});

  final bool covering;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: covering ? 1 : 0, end: covering ? 1 : 0),
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        builder: (_, t, __) => CustomPaint(
          size: Size.square(size),
          painter: _BearPainter(t, fur: const Color(0xFFB98B5E), muzzle: const Color(0xFFF1DFC8), ink: scheme.onSurface),
        ),
      ),
    );
  }
}

class _BearPainter extends CustomPainter {
  _BearPainter(this.t, {required this.fur, required this.muzzle, required this.ink});

  /// 0 = paws down (peeking), 1 = paws over both eyes.
  final double t;
  final Color fur;
  final Color muzzle;
  final Color ink;

  @override
  void paint(Canvas canvas, Size s) {
    canvas.clipRect(Offset.zero & s);
    final w = s.width;
    final furP = Paint()..color = fur;
    final darkP = Paint()..color = Color.lerp(fur, Colors.black, 0.25)!;
    final inkP = Paint()..color = ink;
    // ears, head, muzzle
    canvas.drawCircle(Offset(w * .22, w * .24), w * .13, furP);
    canvas.drawCircle(Offset(w * .78, w * .24), w * .13, furP);
    canvas.drawCircle(Offset(w * .5, w * .55), w * .38, furP);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * .5, w * .68), width: w * .34, height: w * .24), Paint()..color = muzzle);
    canvas.drawCircle(Offset(w * .5, w * .63), w * .045, inkP);
    // eyes (the left one peeks when t < 1)
    canvas.drawCircle(Offset(w * .36, w * .48), w * .04, inkP);
    canvas.drawCircle(Offset(w * .64, w * .48), w * .04, inkP);
    // paws: the right paw always rises with t, the left paw lags a little (one-eye peek)
    final rightY = _lerp(w * 1.0, w * .48, t);
    final leftY = _lerp(w * 1.0, w * .48, math.max(0, t - .15) / .85);
    canvas.drawCircle(Offset(w * .64, rightY), w * .14, darkP);
    canvas.drawCircle(Offset(w * .36, leftY), w * .14, darkP);
  }

  double _lerp(double a, double b, double t) => a + (b - a) * t.clamp(0, 1);

  @override
  bool shouldRepaint(covariant _BearPainter old) => old.t != t || old.ink != ink;
}

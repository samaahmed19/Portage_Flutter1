import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Ported unchanged from CS Gawda (branch update-2026-11-21, lib/core/widgets/password_mascot.dart). Portage adds only
/// [PasswordMascotScope.showMascot] and [PasswordMascotScope.mascot] (the sign-in page places its bear beside the form).
///
/// A little bear that covers its eyes while a password is being typed (and hidden), and peeks through
/// its paws when the password is shown -- the same idea as the password screen in popular messengers,
/// drawn from scratch here (no copied artwork).
///
/// Usage:
///  * wrap any password [TextField]/[TextFormField] in [PasswordMascotField] (it adds the bear above it);
///  * to share ONE bear between several fields (login form, change-password dialog) wrap them all in a
///    [PasswordMascotScope] -- fields inside it report to it instead of drawing their own bear.

/// Tracks which password fields are focused and whether their text is hidden.
class PasswordMascotController extends ChangeNotifier {
  final Map<Object, ({bool focused, bool obscure})> _s = {};

  void report(Object key, {required bool focused, required bool obscure}) {
    final old = _s[key];
    if (old != null && old.focused == focused && old.obscure == obscure) return;
    _s[key] = (focused: focused, obscure: obscure);
    notifyListeners();
  }

  void remove(Object key) {
    if (_s.remove(key) != null) notifyListeners();
  }

  /// A hidden password is being typed: cover the eyes.
  bool get cover => _s.values.any((e) => e.focused && e.obscure);

  /// A visible password is being typed: peek.
  bool get peek => !cover && _s.values.any((e) => e.focused && !e.obscure);
}

class _ScopeInherited extends InheritedWidget {
  final PasswordMascotController controller;
  const _ScopeInherited({required this.controller, required super.child});

  @override
  bool updateShouldNotify(_ScopeInherited old) => controller != old.controller;
}

/// Draws one bear above [child] and lets every [PasswordMascotField] inside report to it.
class PasswordMascotScope extends StatefulWidget {
  final Widget child;
  final double size;

  /// Portage: false = the scope draws no bear itself; put [PasswordMascotScope.mascot] anywhere inside.
  final bool showMascot;
  const PasswordMascotScope({super.key, required this.child, this.size = 84, this.showMascot = true});

  static PasswordMascotController? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_ScopeInherited>()?.controller;

  /// Portage: the scope's bear, placed wherever this widget is (inside the scope).
  static Widget mascot({double size = 84}) => Builder(builder: (context) {
        final c = maybeOf(context);
        if (c == null) return PasswordMascot(cover: false, size: size);
        return ListenableBuilder(listenable: c, builder: (_, __) => PasswordMascot(cover: c.cover, peek: c.peek, size: size));
      });

  @override
  State<PasswordMascotScope> createState() => _PasswordMascotScopeState();
}

class _PasswordMascotScopeState extends State<PasswordMascotScope> {
  final _c = PasswordMascotController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _ScopeInherited(
        controller: _c,
        child: !widget.showMascot
            ? widget.child
            : Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: ListenableBuilder(
                listenable: _c,
                builder: (_, __) => PasswordMascot(cover: _c.cover, peek: _c.peek, size: widget.size),
              ),
            ),
            const SizedBox(height: 8),
            widget.child,
          ],
        ),
      );
}

/// Drop-in wrapper for a password field. [obscure] must match the field's `obscureText`.
class PasswordMascotField extends StatefulWidget {
  final Widget child;
  final bool obscure;
  final double size;
  /// When the field's own [FocusNode] is passed (AppPasswordField does), the bear listens to it directly and NO
  /// extra Focus widget is put around the text field -- that wrapper was one more node the focus tree had to
  /// re-attach whenever the language / text direction changed.
  final FocusNode? focusNode;
  const PasswordMascotField({super.key, required this.child, this.obscure = true, this.size = 72, this.focusNode});

  @override
  State<PasswordMascotField> createState() => _PasswordMascotFieldState();
}

class _PasswordMascotFieldState extends State<PasswordMascotField> {
  final Object _key = Object();
  PasswordMascotController? _ctrl;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    widget.focusNode?.addListener(_onNode);
  }

  void _onNode() {
    final f = widget.focusNode?.hasFocus ?? false;
    if (f == _focused) return;
    _focused = f;
    _reportLater();
  }

  @override
  void didUpdateWidget(PasswordMascotField old) {
    super.didUpdateWidget(old);
    if (old.focusNode != widget.focusNode) {
      old.focusNode?.removeListener(_onNode);
      widget.focusNode?.addListener(_onNode);
    }
    // Portage fix: this runs during build, and reporting rebuilds the bear (an ancestor) -- not allowed mid-build,
    // so the bear missed show/hide. Report after the frame, like the focus changes.
    if (old.obscure != widget.obscure) _reportLater();
  }

  void _reportLater() => WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _report(); });

  void _report() {
    // Read the focus straight from the node too: a missed listener call can no longer leave the bear stale.
    if (widget.focusNode != null) _focused = widget.focusNode!.hasFocus;
    _ctrl?.report(_key, focused: _focused, obscure: widget.obscure);
  }

  @override
  void dispose() {
    widget.focusNode?.removeListener(_onNode);
    _ctrl?.remove(_key);
    super.dispose();
  }

  Widget _focusWrap(BuildContext context) {
    _ctrl = PasswordMascotScope.maybeOf(context);
    if (widget.focusNode != null) return widget.child;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (f) {
        _focused = f;
        // Reporting notifies listeners; do it after this frame's build/layout.
        WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _report(); });
      },
      child: widget.child,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (PasswordMascotScope.maybeOf(context) != null) return _focusWrap(context);
    // No shared bear above: draw one right here.
    return PasswordMascotScope(
      size: widget.size,
      child: Builder(builder: _focusWrap),
    );
  }
}

/// The bear itself. [cover] 1 = paws over the eyes; [peek] = the right paw lifts to show one eye.
class PasswordMascot extends StatelessWidget {
  final bool cover;
  final bool peek;
  final double size;
  const PasswordMascot({super.key, required this.cover, this.peek = false, this.size = 84});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: cover || peek ? 1 : 0),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutBack,
      builder: (_, paws, __) => TweenAnimationBuilder<double>(
        tween: Tween(end: peek ? 1 : 0),
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        builder: (_, peekV, __) => SizedBox(
          width: size,
          height: size,
          child: CustomPaint(painter: _BearPainter(paws: paws, peek: peekV)),
        ),
      ),
    );
  }
}

class _BearPainter extends CustomPainter {
  final double paws; // 0 hidden below, 1 over the eyes
  final double peek; // 0 both eyes covered, 1 right eye visible
  _BearPainter({required this.paws, required this.peek});

  static const _fur = Color(0xFFB9855A);
  static const _furDark = Color(0xFF9C6A43);
  static const _inner = Color(0xFFE6BE95);
  static const _muzzle = Color(0xFFF2D6B5);
  static const _ink = Color(0xFF2E2019);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    Offset p(double x, double y) => Offset(x * s, y * s);
    canvas.clipRect(Offset.zero & size);
    final fill = Paint()..isAntiAlias = true;

    // ears
    for (final sx in [-1.0, 1.0]) {
      canvas.drawCircle(p(0.5 + sx * 0.26, 0.28), 0.115 * s, fill..color = _fur);
      canvas.drawCircle(p(0.5 + sx * 0.26, 0.28), 0.06 * s, fill..color = _inner);
    }
    // head
    canvas.drawCircle(p(0.5, 0.56), 0.35 * s, fill..color = _fur);
    // muzzle, nose, mouth
    canvas.drawOval(Rect.fromCenter(center: p(0.5, 0.69), width: 0.28 * s, height: 0.2 * s), fill..color = _muzzle);
    canvas.drawOval(Rect.fromCenter(center: p(0.5, 0.63), width: 0.09 * s, height: 0.06 * s), fill..color = _ink);
    // big happy open smile (D shape) with a tongue, plus a short line from the nose
    final stroke = Paint()..style = PaintingStyle.stroke..strokeWidth = 0.016 * s..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round..color = _ink;
    canvas.drawLine(p(0.5, 0.655), p(0.5, 0.69), stroke);
    final smile = Path()
      ..moveTo(0.38 * s, 0.695 * s)
      ..quadraticBezierTo(0.5 * s, 0.70 * s, 0.62 * s, 0.695 * s)
      ..quadraticBezierTo(0.60 * s, 0.82 * s, 0.5 * s, 0.82 * s)
      ..quadraticBezierTo(0.40 * s, 0.82 * s, 0.38 * s, 0.695 * s)
      ..close();
    canvas.drawPath(smile, fill..color = const Color(0xFF7A2E2E));
    canvas.save();
    canvas.clipPath(smile);
    canvas.drawOval(Rect.fromCenter(center: p(0.5, 0.82), width: 0.14 * s, height: 0.10 * s), fill..color = const Color(0xFFE8737F));
    canvas.restore();
    canvas.drawPath(smile, stroke);
    // cheeks
    for (final sx in [-1.0, 1.0]) {
      canvas.drawCircle(p(0.5 + sx * 0.25, 0.65), 0.05 * s, fill..color = const Color(0x55F0606E));
    }
    // eyes (bigger, shiny) and raised cheerful eyebrows
    final brow = Paint()..style = PaintingStyle.stroke..strokeWidth = 0.016 * s..strokeCap = StrokeCap.round..color = _ink;
    for (final sx in [-1.0, 1.0]) {
      final c = p(0.5 + sx * 0.13, 0.5);
      canvas.drawCircle(c, 0.048 * s, fill..color = _ink);
      canvas.drawCircle(c.translate(-0.014 * s, -0.016 * s), 0.016 * s, fill..color = Colors.white);
      canvas.drawCircle(c.translate(0.012 * s, 0.014 * s), 0.008 * s, fill..color = Colors.white);
      final b = Path()
        ..moveTo((0.5 + sx * 0.13 - 0.06) * s, 0.415 * s)
        ..quadraticBezierTo((0.5 + sx * 0.13) * s, 0.385 * s, (0.5 + sx * 0.13 + 0.06) * s, 0.415 * s);
      canvas.drawPath(b, brow);
    }
    // paws: rise from below the chin to cover the eyes; the right one slides aside when peeking
    for (final sx in [-1.0, 1.0]) {
      final start = p(0.5 + sx * 0.4, 1.12);
      var end = p(0.5 + sx * 0.13, 0.5);
      if (sx > 0) end = Offset.lerp(end, p(0.5 + 0.27, 0.6), peek)!;
      final c = Offset.lerp(start, end, paws.clamp(0.0, 1.1))!;
      final r = 0.1 * s;
      canvas.drawCircle(c, r, fill..color = _fur);
      canvas.drawCircle(c, r, Paint()..style = PaintingStyle.stroke..strokeWidth = 0.012 * s..color = _furDark);
      // pad and toes
      canvas.drawCircle(c.translate(0, 0.02 * s), 0.04 * s, fill..color = _inner);
      for (var i = -1; i <= 1; i++) {
        canvas.drawCircle(c.translate(i * 0.04 * s, -0.04 * s - (i == 0 ? 0 : -0.006 * s)), 0.017 * s, fill..color = _inner);
      }
    }
    // keep math import used for potential tuning
    assert(math.pi > 0);
  }

  @override
  bool shouldRepaint(_BearPainter o) => o.paws != paws || o.peek != peek;
}

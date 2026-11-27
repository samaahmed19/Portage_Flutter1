import 'package:flutter/material.dart';

/// The team's password bear (ported unchanged from SalesERP phase 23/25, same as CS Gawda) -- it watches the sign-in form:
///  * no password field focused  -> eyes open;
///  * a hidden password is typed -> both paws rise from below and cover the eyes;
///  * the password is shown      -> one paw slides aside and the bear peeks with one eye.
/// Drawn from scratch with [CustomPaint] (no images, no packages).
///
/// How to use it:
///  * wrap any password [TextField] / [TextFormField] in [PasswordMascotField]
///    (pass `obscure:` the same value as the field's `obscureText`);
///  * to let ONE bear serve several fields (login, change password with three fields), wrap them in a
///    [PasswordMascotScope]: the fields inside report to it instead of drawing their own bear.

const _anim = Duration(milliseconds: 250);

/// Which password fields are focused and whether their text is hidden.
class PasswordMascotController extends ChangeNotifier {
  final Map<Object, ({bool focused, bool obscure})> _fields = {};

  void report(Object key, {required bool focused, required bool obscure}) {
    final old = _fields[key];
    if (old != null && old.focused == focused && old.obscure == obscure) return;
    _fields[key] = (focused: focused, obscure: obscure);
    notifyListeners();
  }

  void remove(Object key) {
    if (_fields.remove(key) != null) notifyListeners();
  }

  /// A hidden password is being typed.
  bool get cover => _fields.values.any((e) => e.focused && e.obscure);

  /// A visible password is being typed.
  bool get peek => !cover && _fields.values.any((e) => e.focused && !e.obscure);
}

class _ScopeData extends InheritedWidget {
  final PasswordMascotController controller;
  const _ScopeData({required this.controller, required super.child});

  @override
  bool updateShouldNotify(_ScopeData old) => controller != old.controller;
}

/// One bear above [child]; every [PasswordMascotField] inside reports to it.
/// With [showMascot] false the bear is not drawn here: put a [PasswordMascotScope.mascot] anywhere inside.
class PasswordMascotScope extends StatefulWidget {
  final Widget child;
  final double size;
  final bool showMascot;
  const PasswordMascotScope({super.key, required this.child, this.size = 96, this.showMascot = true});

  static PasswordMascotController? maybeOf(BuildContext context) => context.getInheritedWidgetOfExactType<_ScopeData>()?.controller;

  /// The scope's bear, placed wherever this widget is (it must be inside the scope).
  static Widget mascot({double size = 96}) => Builder(builder: (context) {
        final c = maybeOf(context);
        if (c == null) return PasswordMascot(cover: false, size: size);
        return ListenableBuilder(listenable: c, builder: (_, __) => PasswordMascot(cover: c.cover, peek: c.peek, size: size));
      });

  @override
  State<PasswordMascotScope> createState() => _PasswordMascotScopeState();
}

class _PasswordMascotScopeState extends State<PasswordMascotScope> {
  final _controller = PasswordMascotController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _ScopeData(
        controller: _controller,
        child: !widget.showMascot
            ? widget.child
            : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Center(
                  child: ListenableBuilder(
                    listenable: _controller,
                    builder: (_, __) => PasswordMascot(cover: _controller.cover, peek: _controller.peek, size: widget.size),
                  ),
                ),
                const SizedBox(height: 8),
                widget.child,
              ]),
      );
}

/// Wrapper for a password field: watches its focus (it never takes focus itself, so validators,
/// controllers, autofill and decoration stay exactly as they were). [obscure] = the field's `obscureText`.
class PasswordMascotField extends StatefulWidget {
  final Widget child;
  final bool obscure;
  final double size;

  /// false = not a secret field: [child] is returned untouched (handy inside a loop of fields).
  final bool active;
  const PasswordMascotField({super.key, required this.child, this.obscure = true, this.size = 76, this.active = true});

  @override
  State<PasswordMascotField> createState() => _PasswordMascotFieldState();
}

class _PasswordMascotFieldState extends State<PasswordMascotField> {
  final Object _key = Object();
  PasswordMascotController? _controller;
  bool _focused = false;

  void _report() => _controller?.report(_key, focused: _focused, obscure: widget.obscure);

  void _reportLater() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _report();
      });

  @override
  void didUpdateWidget(PasswordMascotField old) {
    super.didUpdateWidget(old);
    if (old.obscure != widget.obscure) _reportLater();
  }

  @override
  void dispose() {
    final c = _controller;
    // The scope may be disposed in the same frame; removing is a no-op then.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        c?.remove(_key);
      } catch (_) {}
    });
    super.dispose();
  }

  Widget _watch(BuildContext context) {
    final c = PasswordMascotScope.maybeOf(context);
    if (c != _controller) {
      _controller = c;
      _reportLater();
    }
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onFocusChange: (f) {
        _focused = f;
        _reportLater(); // notifying during a focus change may land inside build: wait for the frame
      },
      child: widget.child,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return widget.child;
    if (PasswordMascotScope.maybeOf(context) != null) return _watch(context);
    // No shared bear above this field: draw one right here.
    return PasswordMascotScope(size: widget.size, child: Builder(builder: _watch));
  }
}

/// The bear. [cover] = both paws over the eyes; [peek] = one paw lifted, one eye showing.
class PasswordMascot extends StatelessWidget {
  final bool cover;
  final bool peek;
  final double size;
  const PasswordMascot({super.key, required this.cover, this.peek = false, this.size = 96});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: cover || peek ? 1 : 0),
        duration: _anim,
        curve: Curves.easeOutBack,
        builder: (_, paws, __) => TweenAnimationBuilder<double>(
          tween: Tween(end: peek ? 1 : 0),
          duration: _anim,
          curve: Curves.easeInOut,
          builder: (_, peekV, __) => DecoratedBox(
            // A soft light disc behind the (brown) bear on a dark screen.
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFFF3E6D8).withValues(alpha: .16) : Colors.transparent,
            ),
            child: SizedBox.square(
              dimension: size,
              child: CustomPaint(painter: _BearPainter(paws: paws, peek: peekV)),
            ),
          ),
        ),
      ),
    );
  }
}

class _BearPainter extends CustomPainter {
  final double paws; // 0 = below the chin (out of sight), 1 = over the eyes
  final double peek; // 0 = both eyes covered, 1 = one paw moved aside
  _BearPainter({required this.paws, required this.peek});

  static const _fur = Color(0xFFA8714A);
  static const _furLight = Color(0xFFBD8660);
  static const _furDark = Color(0xFF7E5234);
  static const _ear = Color(0xFFE7B892);
  static const _muzzle = Color(0xFFF3DCC2);
  static const _ink = Color(0xFF2B1D15);
  static const _blush = Color(0x55F07C86);
  static const _pad = Color(0xFFE9B994);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    Offset p(double x, double y) => Offset(x * s, y * s);
    final fill = Paint()..isAntiAlias = true;
    final line = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.save();
    canvas.clipRect(Offset.zero & size);

    // ears
    for (final sx in [-1.0, 1.0]) {
      final c = p(0.5 + sx * 0.27, 0.23);
      canvas.drawCircle(c, 0.125 * s, fill..color = _fur);
      canvas.drawCircle(c, 0.125 * s, line..color = _furDark..strokeWidth = 0.012 * s);
      canvas.drawCircle(c.translate(sx * 0.005 * s, 0.01 * s), 0.07 * s, fill..color = _ear);
    }

    // head (soft highlight on top)
    final head = Rect.fromCenter(center: p(0.5, 0.55), width: 0.78 * s, height: 0.72 * s);
    canvas.drawOval(head, fill..color = _fur);
    canvas.drawOval(
      Rect.fromCenter(center: p(0.5, 0.42), width: 0.5 * s, height: 0.28 * s),
      fill..color = _furLight.withValues(alpha: 0.55),
    );
    canvas.drawOval(head, line..color = _furDark..strokeWidth = 0.014 * s);

    // cheeks
    for (final sx in [-1.0, 1.0]) {
      canvas.drawOval(Rect.fromCenter(center: p(0.5 + sx * 0.25, 0.65), width: 0.12 * s, height: 0.07 * s), fill..color = _blush);
    }

    // muzzle, nose, mouth
    canvas.drawOval(Rect.fromCenter(center: p(0.5, 0.69), width: 0.34 * s, height: 0.24 * s), fill..color = _muzzle);
    final nose = Path()
      ..moveTo(0.445 * s, 0.615 * s)
      ..quadraticBezierTo(0.5 * s, 0.595 * s, 0.555 * s, 0.615 * s)
      ..quadraticBezierTo(0.555 * s, 0.655 * s, 0.5 * s, 0.67 * s)
      ..quadraticBezierTo(0.445 * s, 0.655 * s, 0.445 * s, 0.615 * s)
      ..close();
    canvas.drawPath(nose, fill..color = _ink);
    canvas.drawOval(Rect.fromCenter(center: p(0.485, 0.618), width: 0.03 * s, height: 0.014 * s), fill..color = Colors.white70);
    final mouth = Path()
      ..moveTo(0.5 * s, 0.67 * s)
      ..lineTo(0.5 * s, 0.71 * s)
      ..moveTo(0.5 * s, 0.71 * s)
      ..quadraticBezierTo(0.47 * s, 0.75 * s, 0.435 * s, 0.725 * s)
      ..moveTo(0.5 * s, 0.71 * s)
      ..quadraticBezierTo(0.53 * s, 0.75 * s, 0.565 * s, 0.725 * s);
    canvas.drawPath(mouth, line..color = _ink..strokeWidth = 0.016 * s);

    // eyes (the uncovered one opens a bit wider while peeking)
    for (final sx in [-1.0, 1.0]) {
      final c = p(0.5 + sx * 0.135, 0.5);
      final r = 0.045 * s * (sx > 0 ? 1 + 0.18 * peek : 1);
      canvas.drawCircle(c, r, fill..color = _ink);
      canvas.drawCircle(c.translate(-0.013 * s, -0.014 * s), r * 0.32, fill..color = Colors.white);
    }
    // brows
    for (final sx in [-1.0, 1.0]) {
      final b = Path()
        ..moveTo((0.5 + sx * 0.09) * s, 0.42 * s)
        ..quadraticBezierTo((0.5 + sx * 0.135) * s, 0.4 * s, (0.5 + sx * 0.18) * s, 0.425 * s);
      canvas.drawPath(b, line..color = _furDark..strokeWidth = 0.012 * s);
    }

    // arms + paws: rise from below the chin; the right paw slides down-out when peeking
    final t = paws.clamp(-0.1, 1.12);
    for (final sx in [-1.0, 1.0]) {
      final from = p(0.5 + sx * 0.36, 1.25);
      var to = p(0.5 + sx * 0.135, 0.49);
      if (sx > 0) to = Offset.lerp(to, p(0.5 + 0.3, 0.74), peek)!;
      final c = Offset.lerp(from, to, t)!;
      final base = Offset(c.dx + sx * 0.26 * s, s * 1.25); // arms come in from the sides, the mouth stays visible
      // arm
      canvas.drawLine(base, c.translate(0, 0.05 * s), line..color = _fur..strokeWidth = 0.15 * s);
      // paw
      final paw = Rect.fromCenter(center: c, width: 0.22 * s, height: 0.19 * s);
      canvas.drawOval(paw, fill..color = _fur);
      canvas.drawOval(paw, line..color = _furDark..strokeWidth = 0.012 * s);
      canvas.drawOval(Rect.fromCenter(center: c.translate(0, 0.025 * s), width: 0.09 * s, height: 0.07 * s), fill..color = _pad);
      for (var i = -1; i <= 1; i++) {
        canvas.drawCircle(c.translate(i * 0.045 * s, -0.04 * s + (i == 0 ? -0.008 : 0) * s), 0.019 * s, fill..color = _pad);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BearPainter o) => o.paws != paws || o.peek != peek;
}

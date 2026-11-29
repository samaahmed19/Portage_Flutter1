import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get_storage/get_storage.dart';

import '../di/locator.dart';
import '../sound/sound_fx.dart';
import '../theme/app_colors.dart';

/// How big the moment is.
enum JoyKind {
  /// A plan activity marked done at home, a session done: the bear claps, a few stars, a short sound.
  small,

  /// A skill mastered, the whole week's plan done, a cycle finished: full confetti with balloons and hearts.
  big,

  /// "Not done" / "not yet": no confetti, the bear waves and encourages.
  encourage,
}

/// Cheerful moments for the children's progress (the parents and specialists see them): a drawn bear that
/// reacts (claps, cheers, waves), falling stars / hearts / balloons / a few emoji, and a sound ([SoundFx]).
/// Pure Flutter, no package. Ignores touches except a tap on the bubble (closes it), closes itself, skipped
/// (sound and bubble only) when the device asks for reduced motion, and can be turned off from the profile.
class Joy {
  Joy._();

  static const _kOn = 'joy_on';
  static final on = ValueNotifier<bool>(_read());
  static OverlayEntry? _entry;
  static final _recent = <String, DateTime>{};

  static bool _read() {
    try {
      return sl<GetStorage>().read<bool>(_kOn) ?? true;
    } catch (_) {
      return true;
    }
  }

  static void setOn(bool v) {
    on.value = v;
    try {
      sl<GetStorage>().write(_kOn, v);
    } catch (_) {}
  }

  /// Shows the moment. [key] stops the same event from firing twice within 20 seconds (rebuilds, double taps).
  static void show(BuildContext context, JoyKind kind, {required String message, String? key}) {
    if (key != null) {
      final last = _recent[key];
      if (last != null && DateTime.now().difference(last) < const Duration(seconds: 20)) return;
      _recent[key] = DateTime.now();
    }
    SoundFx.play(switch (kind) { JoyKind.small => Fx.success, JoyKind.big => Fx.celebrate, JoyKind.encourage => Fx.encourage });
    if (!on.value) return;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _entry?.remove();
    late OverlayEntry entry;
    void close() {
      if (entry.mounted) entry.remove();
      if (_entry == entry) _entry = null;
    }

    entry = OverlayEntry(builder: (_) => _JoyLayer(kind: kind, message: message, still: still, onDone: close));
    _entry = entry;
    overlay.insert(entry);
  }

  /// Preview for the profile's "Try" button.
  static void preview(BuildContext context, String message) => show(context, JoyKind.big, message: message);
}

class _JoyLayer extends StatefulWidget {
  const _JoyLayer({required this.kind, required this.message, required this.still, required this.onDone});

  final JoyKind kind;
  final String message;
  final bool still;
  final VoidCallback onDone;

  @override
  State<_JoyLayer> createState() => _JoyLayerState();
}

class _JoyLayerState extends State<_JoyLayer> with SingleTickerProviderStateMixin {
  late final Duration _len = switch (widget.kind) {
    JoyKind.big => const Duration(milliseconds: 3600),
    JoyKind.small => const Duration(milliseconds: 2200),
    JoyKind.encourage => const Duration(milliseconds: 2400),
  };
  late final AnimationController _c = AnimationController(vsync: this, duration: _len)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onDone();
    })
    ..forward();
  late final List<_Bit> _bits = switch (widget.kind) {
    JoyKind.big => List.generate(90, (i) => _Bit(math.Random(i * 7919 + 13), big: true)),
    JoyKind.small => List.generate(26, (i) => _Bit(math.Random(i * 104729 + 7), big: false)),
    JoyKind.encourage => const <_Bit>[],
  };

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final mood = switch (widget.kind) { JoyKind.big => BearMood.cheer, JoyKind.small => BearMood.clap, JoyKind.encourage => BearMood.wave };
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final v = _c.value;
        // bubble: pops in (0-12%), stays, fades out (last 15%)
        final inV = Curves.elasticOut.transform((v / 0.22).clamp(0.0, 1.0));
        final outV = v > 0.85 ? 1 - (v - 0.85) / 0.15 : 1.0;
        return Stack(children: [
          if (!widget.still && _bits.isNotEmpty)
            Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _BitsPainter(_bits, v)))),
          Positioned.fill(
            child: SafeArea(
                child: Align(
                  alignment: widget.kind == JoyKind.big ? Alignment.center : const Alignment(0, 0.78),
                  child: Opacity(
                    opacity: outV.clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: widget.still ? 1 : 0.4 + 0.6 * inV,
                      child: GestureDetector(
                        onTap: widget.onDone,
                        child: Material(
                          color: t.colorScheme.surfaceContainerHigh,
                          elevation: 6,
                          borderRadius: BorderRadius.circular(24),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 20, 12),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              HappyBear(mood: mood, t: widget.still ? 0.5 : v, size: widget.kind == JoyKind.big ? 96 : 64),
                              const SizedBox(width: 12),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 260),
                                child: Text(
                                  widget.message,
                                  style: (widget.kind == JoyKind.big ? t.textTheme.titleLarge : t.textTheme.titleMedium)
                                      ?.copyWith(fontWeight: FontWeight.w700, color: t.colorScheme.onSurface),
                                ),
                              ),
                            ]),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ),
        ]);
      },
    );
  }
}

enum _Shape { star, heart, balloon, ribbon, emoji }

class _Bit {
  _Bit(math.Random r, {required bool big})
      : x = r.nextDouble(),
        speed = 0.55 + r.nextDouble() * 0.7,
        phase = r.nextDouble() * math.pi * 2,
        size = (big ? 9 : 7) + r.nextDouble() * (big ? 10 : 6),
        color = AppColors.confetti[r.nextInt(AppColors.confetti.length)],
        shape = big ? _Shape.values[r.nextInt(_Shape.values.length)] : (r.nextBool() ? _Shape.star : _Shape.heart),
        glyph = const ['🎉', '⭐', '🎈', '💛', '👏', '🌟'][r.nextInt(6)],
        rising = big && r.nextInt(4) == 0;

  final double x, speed, phase, size;
  final Color color;
  final _Shape shape;
  final String glyph;

  /// Balloons float up instead of falling.
  final bool rising;
}

class _BitsPainter extends CustomPainter {
  _BitsPainter(this.bits, this.t);

  final List<_Bit> bits;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final fade = (t > 0.78 ? (1 - t) / 0.22 : 1.0).clamp(0.0, 1.0);
    for (final b in bits) {
      final prog = t * b.speed * 1.45 - 0.12;
      final up = b.rising || b.shape == _Shape.balloon;
      final y = up ? (1.1 - prog) * size.height : prog * size.height;
      final x = b.x * size.width + math.sin(t * 7 + b.phase) * 20;
      final paint = Paint()..color = b.color.withValues(alpha: fade);
      canvas.save();
      canvas.translate(x, y);
      switch (b.shape) {
        case _Shape.star:
          canvas.rotate(t * 4 + b.phase);
          canvas.drawPath(_star(b.size), paint);
        case _Shape.heart:
          canvas.rotate(math.sin(t * 5 + b.phase) * 0.4);
          canvas.drawPath(_heart(b.size), paint);
        case _Shape.balloon:
          canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: b.size * 1.5, height: b.size * 1.9), paint);
          canvas.drawLine(Offset(0, b.size * 0.95), Offset(math.sin(t * 9 + b.phase) * 4, b.size * 2.6),
              Paint()..color = b.color.withValues(alpha: fade * 0.7)..strokeWidth = 1.2);
          canvas.drawCircle(Offset(-b.size * 0.3, -b.size * 0.4), b.size * 0.18, Paint()..color = Colors.white.withValues(alpha: 0.5 * fade));
        case _Shape.ribbon:
          canvas.rotate(t * 6 + b.phase);
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: b.size, height: b.size * 0.5), const Radius.circular(2)), paint);
        case _Shape.emoji:
          final tp = TextPainter(text: TextSpan(text: b.glyph, style: TextStyle(fontSize: b.size * 1.6)), textDirection: TextDirection.ltr)..layout();
          canvas.saveLayer(null, Paint()..color = Colors.white.withValues(alpha: fade));
          tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
          canvas.restore();
      }
      canvas.restore();
    }
  }

  static Path _star(double r) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final rr = i.isEven ? r : r * 0.45;
      final o = Offset(math.cos(a) * rr, math.sin(a) * rr);
      i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
    }
    return p..close();
  }

  static Path _heart(double s) => Path()
    ..moveTo(0, s * 0.35)
    ..cubicTo(-s * 1.1, -s * 0.35, -s * 0.45, -s * 0.95, 0, -s * 0.35)
    ..cubicTo(s * 0.45, -s * 0.95, s * 1.1, -s * 0.35, 0, s * 0.35)
    ..close();

  @override
  bool shouldRepaint(covariant _BitsPainter old) => old.t != t;
}

/// How the bear reacts.
enum BearMood {
  /// Both paws up, happy closed eyes, big smile, bouncing.
  cheer,

  /// Paws clapping in front, happy eyes.
  clap,

  /// Open eyes, soft smile, one paw waving: "you'll get it next time".
  wave,
}

/// The team's bear (same drawing as the password bear) with feelings. [t] (0..1) drives the movement.
class HappyBear extends StatelessWidget {
  const HappyBear({super.key, required this.mood, required this.t, this.size = 80});

  final BearMood mood;
  final double t;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(dimension: size, child: CustomPaint(painter: _HappyBearPainter(mood, t)));
}

class _HappyBearPainter extends CustomPainter {
  _HappyBearPainter(this.mood, this.t);

  final BearMood mood;
  final double t;

  static const _fur = Color(0xFFB9855A);
  static const _furDark = Color(0xFF9C6A43);
  static const _inner = Color(0xFFE6BE95);
  static const _muzzle = Color(0xFFF2D6B5);
  static const _ink = Color(0xFF2E2019);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    Offset p(double x, double y) => Offset(x * s, y * s);
    final fill = Paint()..isAntiAlias = true;
    final wobble = math.sin(t * math.pi * 10);
    // bounce (cheer), tiny tilt (wave)
    final dy = mood == BearMood.cheer ? -(wobble.abs()) * 0.05 * s : 0.0;
    canvas.save();
    canvas.translate(0, dy);
    if (mood == BearMood.wave) {
      canvas.translate(s / 2, s / 2);
      canvas.rotate(wobble * 0.05);
      canvas.translate(-s / 2, -s / 2);
    }
    for (final sx in [-1.0, 1.0]) {
      canvas.drawCircle(p(0.5 + sx * 0.26, 0.28), 0.115 * s, fill..color = _fur);
      canvas.drawCircle(p(0.5 + sx * 0.26, 0.28), 0.06 * s, fill..color = _inner);
    }
    canvas.drawCircle(p(0.5, 0.56), 0.35 * s, fill..color = _fur);
    canvas.drawOval(Rect.fromCenter(center: p(0.5, 0.69), width: 0.28 * s, height: 0.2 * s), fill..color = _muzzle);
    canvas.drawOval(Rect.fromCenter(center: p(0.5, 0.63), width: 0.09 * s, height: 0.06 * s), fill..color = _ink);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.018 * s
      ..strokeCap = StrokeCap.round
      ..color = _ink;
    // mouth
    if (mood == BearMood.wave) {
      canvas.drawArc(Rect.fromCenter(center: p(0.5, 0.69), width: 0.16 * s, height: 0.1 * s), 0.2, math.pi - 0.4, false, stroke);
    } else {
      final smile = Path()
        ..moveTo(0.38 * s, 0.695 * s)
        ..quadraticBezierTo(0.5 * s, 0.70 * s, 0.62 * s, 0.695 * s)
        ..quadraticBezierTo(0.60 * s, 0.84 * s, 0.5 * s, 0.84 * s)
        ..quadraticBezierTo(0.40 * s, 0.84 * s, 0.38 * s, 0.695 * s)
        ..close();
      canvas.drawPath(smile, fill..color = const Color(0xFF7A2E2E));
      canvas.save();
      canvas.clipPath(smile);
      canvas.drawOval(Rect.fromCenter(center: p(0.5, 0.84), width: 0.14 * s, height: 0.10 * s), fill..color = const Color(0xFFE8737F));
      canvas.restore();
      canvas.drawPath(smile, stroke);
    }
    for (final sx in [-1.0, 1.0]) {
      canvas.drawCircle(p(0.5 + sx * 0.25, 0.65), 0.055 * s, fill..color = const Color(0x66F0606E));
    }
    // eyes: happy arcs (cheer, clap) or open shiny eyes (wave)
    for (final sx in [-1.0, 1.0]) {
      final c = p(0.5 + sx * 0.13, 0.5);
      if (mood == BearMood.wave) {
        canvas.drawCircle(c, 0.046 * s, fill..color = _ink);
        canvas.drawCircle(c.translate(-0.014 * s, -0.016 * s), 0.016 * s, fill..color = Colors.white);
      } else {
        canvas.drawArc(Rect.fromCenter(center: c.translate(0, 0.02 * s), width: 0.11 * s, height: 0.09 * s), math.pi + 0.25, math.pi - 0.5, false, stroke);
      }
    }
    // paws
    void paw(Offset c) {
      final r = 0.1 * s;
      canvas.drawCircle(c, r, fill..color = _fur);
      canvas.drawCircle(c, r, Paint()..style = PaintingStyle.stroke..strokeWidth = 0.012 * s..color = _furDark);
      canvas.drawCircle(c.translate(0, 0.02 * s), 0.04 * s, fill..color = _inner);
    }

    switch (mood) {
      case BearMood.cheer:
        final lift = wobble * 0.04;
        paw(p(0.1, 0.24 + lift));
        paw(p(0.9, 0.24 - lift));
      case BearMood.clap:
        final gap = 0.02 + wobble.abs() * 0.1;
        paw(p(0.5 - gap - 0.06, 0.9));
        paw(p(0.5 + gap + 0.06, 0.9));
      case BearMood.wave:
        paw(p(0.22, 0.92));
        paw(p(0.9 + wobble * 0.03, 0.3));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _HappyBearPainter old) => old.t != t || old.mood != mood;
}

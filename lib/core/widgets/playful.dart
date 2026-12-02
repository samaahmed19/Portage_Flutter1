import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'joy.dart';

/// Phase 8 "playful" layer: drifting neon bubbles, a neon glow frame, and the portal characters
/// (owl for the owner, bunny for specialists and admins, the bear for children). Everything is drawn in code
/// (no images, no packages) and stands still when the device asks for reduced motion.

bool reduceMotion(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// A looping 0..1 clock for a child widget; frozen at [still] under reduced motion.
class Loop extends StatefulWidget {
  const Loop({super.key, required this.period, required this.builder, this.still = 0.25});

  final Duration period;
  final double still;
  final Widget Function(BuildContext context, double t) builder;

  @override
  State<Loop> createState() => _LoopState();
}

class _LoopState extends State<Loop> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.period);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      _c.stop();
      _c.value = widget.still;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: _c, builder: (context, _) => widget.builder(context, _c.value));
}

// ---------------------------------------------------------------------------------------------------------
// Neon bubbles background

/// Soft glowing bubbles and sparkles drifting upwards behind [child]. [density] = bubbles per 100k px².
class NeonBubbles extends StatelessWidget {
  const NeonBubbles({super.key, this.child, this.density = 1.2, this.seed = 7, this.opacity = 1});

  final Widget? child;
  final double density;
  final int seed;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Stack(fit: StackFit.passthrough, children: [
      Positioned.fill(
        child: IgnorePointer(
          child: RepaintBoundary(
            child: Loop(
              period: const Duration(seconds: 18),
              builder: (context, t) => CustomPaint(painter: _BubblesPainter(t, density, seed, dark, opacity)),
            ),
          ),
        ),
      ),
      if (child != null) child!,
    ]);
  }
}

class _BubblesPainter extends CustomPainter {
  _BubblesPainter(this.t, this.density, this.seed, this.dark, this.opacity);

  final double t;
  final double density;
  final int seed;
  final bool dark;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rnd = math.Random(seed);
    final colors = AppColors.neon;
    final n = (size.width * size.height / 100000 * density).clamp(6, 40).round();
    for (var i = 0; i < n; i++) {
      final x0 = rnd.nextDouble();
      final phase = rnd.nextDouble();
      final speed = 0.6 + rnd.nextDouble() * 0.8;
      final r = 6 + rnd.nextDouble() * 22;
      final c = colors[i % colors.length];
      final y = 1.1 - ((t * speed + phase) % 1.0) * 1.25; // rises from below the bottom to above the top
      final x = x0 + math.sin((t * 2 * math.pi * speed) + phase * 6) * 0.03;
      final o = Offset(x * size.width, y * size.height);
      final a = (dark ? 0.55 : 0.35) * opacity;
      if (i % 5 == 0) {
        _sparkle(canvas, o, r * 0.7, c.withValues(alpha: a + 0.2), t * 2 * math.pi * speed + phase);
      } else {
        canvas.drawCircle(o, r * 1.6, Paint()
          ..color = c.withValues(alpha: a * 0.45)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r));
        canvas.drawCircle(o, r, Paint()
          ..color = c.withValues(alpha: a * 0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
      }
    }
  }

  void _sparkle(Canvas canvas, Offset o, double r, Color c, double spin) {
    final k = 0.6 + 0.4 * math.sin(spin * 2).abs();
    final path = Path();
    for (var i = 0; i < 8; i++) {
      final ang = spin * 0.3 + i * math.pi / 4;
      final rr = i.isEven ? r * k : r * 0.28;
      final p = o + Offset(math.cos(ang) * rr, math.sin(ang) * rr);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()
      ..color = c
      ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 3));
  }

  @override
  bool shouldRepaint(covariant _BubblesPainter old) => old.t != t || old.dark != dark;
}

// ---------------------------------------------------------------------------------------------------------
// Neon frame

/// A rounded panel with a slowly pulsing neon glow in [color].
class NeonFrame extends StatelessWidget {
  const NeonFrame({super.key, required this.child, required this.color, this.radius = 24, this.padding = const EdgeInsets.all(16), this.fill});

  final Widget child;
  final Color color;
  final double radius;
  final EdgeInsetsGeometry padding;
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Loop(
      period: const Duration(milliseconds: 2600),
      still: 0.5,
      builder: (context, t) {
        final pulse = 0.5 + 0.5 * math.sin(t * 2 * math.pi);
        return Container(
          padding: padding,
          decoration: BoxDecoration(
            color: fill ?? Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: color.withValues(alpha: 0.85), width: 2),
            boxShadow: [
              BoxShadow(color: color.withValues(alpha: (dark ? 0.55 : 0.30) + 0.15 * pulse), blurRadius: 18 + 10 * pulse, spreadRadius: 1),
              BoxShadow(color: color.withValues(alpha: dark ? 0.25 : 0.12), blurRadius: 40, spreadRadius: 4),
            ],
          ),
          child: child,
        );
      },
    );
  }
}

/// Text with a soft neon glow (titles only).
class NeonText extends StatelessWidget {
  const NeonText(this.text, {super.key, required this.color, this.style, this.textAlign});

  final String text;
  final Color color;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final base = (style ?? Theme.of(context).textTheme.headlineSmall)!;
    return Text(
      text,
      textAlign: textAlign,
      style: base.copyWith(shadows: [
        Shadow(color: color.withValues(alpha: 0.7), blurRadius: 12),
        Shadow(color: color.withValues(alpha: 0.4), blurRadius: 24),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------
// Characters

enum Critter { owl, bunny, bear }

/// An animated character: bobbing, blinking, waving. [size] is the square it is drawn in.
class CritterView extends StatelessWidget {
  const CritterView({super.key, required this.kind, this.size = 96});

  final Critter kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Loop(
        period: Duration(milliseconds: kind == Critter.bear ? 2400 : 3200),
        builder: (context, t) => switch (kind) {
          Critter.bear => HappyBear(mood: BearMood.wave, t: t, size: size),
          Critter.owl => SizedBox.square(dimension: size, child: CustomPaint(painter: _OwlPainter(t))),
          Critter.bunny => SizedBox.square(dimension: size, child: CustomPaint(painter: _BunnyPainter(t))),
        },
      ),
    );
  }
}

/// Eyes closed for a short moment once per loop.
bool _blinking(double t) => t > 0.46 && t < 0.52;

class _OwlPainter extends CustomPainter {
  _OwlPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    Offset p(double x, double y) => Offset(x * s, y * s);
    final bob = math.sin(t * 2 * math.pi) * 0.025 * s;
    canvas.save();
    canvas.translate(0, bob);
    final body = Paint()..color = AppColors.owlBody;
    // ear tufts
    for (final sx in [-1.0, 1.0]) {
      final tuft = Path()
        ..moveTo(p(0.5 + sx * 0.18, 0.26).dx, p(0.5 + sx * 0.18, 0.26).dy)
        ..lineTo(p(0.5 + sx * 0.30, 0.10).dx, p(0.5 + sx * 0.30, 0.10).dy)
        ..lineTo(p(0.5 + sx * 0.32, 0.30).dx, p(0.5 + sx * 0.32, 0.30).dy)
        ..close();
      canvas.drawPath(tuft, body);
    }
    canvas.drawOval(Rect.fromCenter(center: p(0.5, 0.56), width: 0.68 * s, height: 0.76 * s), body);
    canvas.drawOval(Rect.fromCenter(center: p(0.5, 0.68), width: 0.40 * s, height: 0.42 * s), Paint()..color = AppColors.owlBelly);
    // wings: one flaps
    final flap = math.sin(t * 4 * math.pi) * 0.25;
    for (final sx in [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(p(0.5 + sx * 0.32, 0.52).dx, p(0.5 + sx * 0.32, 0.52).dy);
      canvas.rotate(sx * (0.25 + (sx > 0 ? flap : 0)));
      canvas.drawOval(Rect.fromCenter(center: Offset(0, 0.10 * s), width: 0.14 * s, height: 0.30 * s), Paint()..color = AppColors.owlBody.withValues(alpha: 0.85));
      canvas.restore();
    }
    // eyes
    for (final sx in [-1.0, 1.0]) {
      final c = p(0.5 + sx * 0.14, 0.42);
      canvas.drawCircle(c, 0.12 * s, Paint()..color = AppColors.bunnyFur);
      if (_blinking(t)) {
        canvas.drawLine(c - Offset(0.07 * s, 0), c + Offset(0.07 * s, 0), Paint()
          ..color = AppColors.ink
          ..strokeWidth = 0.025 * s
          ..strokeCap = StrokeCap.round);
      } else {
        canvas.drawCircle(c + Offset(0.01 * s, 0.01 * s), 0.06 * s, Paint()..color = AppColors.ink);
        canvas.drawCircle(c + Offset(0.03 * s, -0.02 * s), 0.018 * s, Paint()..color = AppColors.bunnyFur);
      }
    }
    // beak
    final beak = Path()
      ..moveTo(p(0.46, 0.50).dx, p(0.46, 0.50).dy)
      ..lineTo(p(0.54, 0.50).dx, p(0.54, 0.50).dy)
      ..lineTo(p(0.5, 0.58).dx, p(0.5, 0.58).dy)
      ..close();
    canvas.drawPath(beak, Paint()..color = AppColors.accent);
    // little glasses bridge: the "manager" owl
    canvas.drawLine(p(0.43, 0.40), p(0.57, 0.40), Paint()
      ..color = AppColors.ink
      ..strokeWidth = 0.015 * s);
    // feet
    for (final sx in [-1.0, 1.0]) {
      canvas.drawOval(Rect.fromCenter(center: p(0.5 + sx * 0.1, 0.94), width: 0.12 * s, height: 0.05 * s), Paint()..color = AppColors.accent);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _OwlPainter old) => old.t != t;
}

class _BunnyPainter extends CustomPainter {
  _BunnyPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    Offset p(double x, double y) => Offset(x * s, y * s);
    final hop = (math.sin(t * 2 * math.pi)).abs() * 0.04 * s;
    canvas.save();
    canvas.translate(0, -hop);
    final fur = Paint()..color = AppColors.bunnyFur;
    final shade = Paint()..color = AppColors.bunnyShade;
    final inner = Paint()..color = AppColors.blush;
    final outline = Paint()
      ..color = AppColors.bunnyShade
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.012 * s;
    // ears: the right one wiggles
    final wiggle = math.sin(t * 6 * math.pi) * 0.12;
    for (final sx in [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(p(0.5 + sx * 0.11, 0.30).dx, p(0.5 + sx * 0.11, 0.30).dy);
      canvas.rotate(sx * 0.12 + (sx > 0 ? wiggle : 0));
      final ear = Rect.fromCenter(center: Offset(0, -0.15 * s), width: 0.14 * s, height: 0.34 * s);
      canvas.drawOval(ear, fur);
      canvas.drawOval(ear, outline);
      canvas.drawOval(Rect.fromCenter(center: Offset(0, -0.14 * s), width: 0.06 * s, height: 0.24 * s), inner);
      canvas.restore();
    }
    // body + head
    canvas.drawOval(Rect.fromCenter(center: p(0.5, 0.78), width: 0.50 * s, height: 0.36 * s), shade);
    final head = Rect.fromCenter(center: p(0.5, 0.48), width: 0.52 * s, height: 0.44 * s);
    canvas.drawOval(head, fur);
    canvas.drawOval(head, outline);
    // eyes
    for (final sx in [-1.0, 1.0]) {
      final c = p(0.5 + sx * 0.10, 0.46);
      if (_blinking(t)) {
        canvas.drawArc(Rect.fromCenter(center: c, width: 0.07 * s, height: 0.05 * s), 0, math.pi, false, Paint()
          ..color = AppColors.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.018 * s
          ..strokeCap = StrokeCap.round);
      } else {
        canvas.drawCircle(c, 0.035 * s, Paint()..color = AppColors.ink);
        canvas.drawCircle(c + Offset(0.01 * s, -0.012 * s), 0.011 * s, fur);
      }
      canvas.drawCircle(p(0.5 + sx * 0.17, 0.53), 0.035 * s, Paint()..color = AppColors.blush.withValues(alpha: 0.7));
    }
    // nose + smile
    canvas.drawCircle(p(0.5, 0.52), 0.018 * s, inner);
    final smile = Path()
      ..moveTo(p(0.46, 0.56).dx, p(0.46, 0.56).dy)
      ..quadraticBezierTo(p(0.5, 0.60).dx, p(0.5, 0.60).dy, p(0.54, 0.56).dx, p(0.54, 0.56).dy);
    canvas.drawPath(smile, Paint()
      ..color = AppColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.014 * s
      ..strokeCap = StrokeCap.round);
    // clipboard: the specialist's notes
    canvas.save();
    canvas.translate(p(0.68, 0.76).dx, p(0.68, 0.76).dy);
    canvas.rotate(0.15 + math.sin(t * 2 * math.pi) * 0.05);
    final board = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 0.18 * s, height: 0.22 * s), Radius.circular(0.02 * s));
    canvas.drawRRect(board, Paint()..color = AppColors.sage);
    for (var i = 0; i < 3; i++) {
      final y = -0.05 * s + i * 0.045 * s;
      canvas.drawLine(Offset(-0.05 * s, y), Offset(0.05 * s, y), Paint()
        ..color = AppColors.bunnyFur
        ..strokeWidth = 0.012 * s);
    }
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BunnyPainter old) => old.t != t;
}

// ---------------------------------------------------------------------------------------------------------
// Portal hero

/// The top banner of each portal: a neon frame with drifting bubbles, the portal's character and a greeting.
class PortalHero extends StatelessWidget {
  const PortalHero({super.key, required this.critter, required this.title, this.subtitle, required this.color, this.trailing});

  final Critter critter;
  final String title;
  final String? subtitle;
  final Color color;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final narrow = MediaQuery.sizeOf(context).width < 420;
    return Entrance(
      child: NeonFrame(
        color: color,
        padding: EdgeInsets.zero,
        fill: Color.alphaBlend(color.withValues(alpha: 0.10), t.colorScheme.surface),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: NeonBubbles(
            density: 2.4,
            seed: critter.index + 3,
            opacity: 0.8,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(children: [
                CritterView(kind: critter, size: narrow ? 72 : 96),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    NeonText(title, color: color, style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: t.colorScheme.onSurface)),
                    if (subtitle != null) ...[
                      const SizedBox(height: 4),
                      Text(subtitle!, style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                    ],
                  ]),
                ),
                if (trailing != null) trailing!,
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------
// Entrances and presses

/// Fades and slides [child] up once, after [delay] (staggered lists).
class Entrance extends StatelessWidget {
  const Entrance({super.key, required this.child, this.delay = Duration.zero, this.offset = 24});

  final Widget child;
  final Duration delay;
  final double offset;

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return child;
    final total = const Duration(milliseconds: 520) + delay;
    final start = delay.inMilliseconds / total.inMilliseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      curve: Interval(start, 1, curve: Curves.easeOutBack),
      builder: (context, v, child) => Opacity(
        opacity: v.clamp(0, 1).toDouble(),
        child: Transform.translate(offset: Offset(0, (1 - v) * offset), child: child),
      ),
      child: child,
    );
  }
}

/// Shrinks a little while pressed and springs back (buttons and cards).
class Squish extends StatefulWidget {
  const Squish({super.key, required this.child});

  final Widget child;

  @override
  State<Squish> createState() => _SquishState();
}

class _SquishState extends State<Squish> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => setState(() => _down = true),
      onPointerUp: (_) => setState(() => _down = false),
      onPointerCancel: (_) => setState(() => _down = false),
      child: AnimatedScale(
        scale: _down && !reduceMotion(context) ? 0.96 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

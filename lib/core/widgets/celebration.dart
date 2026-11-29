import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../sound/sound_fx.dart';
import '../theme/app_colors.dart';
import 'joy.dart';

final _recent = <String, DateTime>{};

/// A short burst of brand-coloured confetti over the app. Pure Flutter (no package), ignores touches,
/// never repeats the same [key] within 30 seconds, and is skipped when the device asks for reduced motion.
/// Phase 7: plays the celebration sound too, and draws nothing when celebrations are off in the profile.
void celebrate(BuildContext context, {String key = 'default'}) {
  final last = _recent[key];
  if (last != null && DateTime.now().difference(last) < const Duration(seconds: 30)) return;
  _recent[key] = DateTime.now();
  SoundFx.play(Fx.celebrate);
  if (!Joy.on.value) return;
  if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late OverlayEntry entry;
  entry = OverlayEntry(builder: (_) => _Confetti(onDone: () => entry.remove()));
  overlay.insert(entry);
}

class _Confetti extends StatefulWidget {
  const _Confetti({required this.onDone});

  final VoidCallback onDone;

  @override
  State<_Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<_Confetti> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onDone();
    })
    ..forward();
  final _pieces = List.generate(70, (i) => _Piece(math.Random(i * 7919)));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => CustomPaint(size: Size.infinite, painter: _ConfettiPainter(_pieces, _c.value)),
        ),
      );
}

class _Piece {
  _Piece(math.Random r)
      : x = r.nextDouble(),
        speed = 0.6 + r.nextDouble() * 0.8,
        phase = r.nextDouble() * math.pi * 2,
        size = 5 + r.nextDouble() * 6,
        color = AppColors.confetti[r.nextInt(AppColors.confetti.length)];

  final double x;
  final double speed;
  final double phase;
  final double size;
  final Color color;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.pieces, this.t);

  final List<_Piece> pieces;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final fade = t > 0.75 ? (1 - t) / 0.25 : 1.0;
    for (final p in pieces) {
      final y = (t * p.speed * 1.4 - 0.15) * size.height;
      final x = p.x * size.width + math.sin(t * 8 + p.phase) * 18;
      final paint = Paint()..color = p.color.withValues(alpha: fade.clamp(0, 1));
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(t * 6 + p.phase);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.6), const Radius.circular(1.5)), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => old.t != t;
}

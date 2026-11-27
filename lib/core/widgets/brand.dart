import 'package:flutter/material.dart';

import '../utils/l10n_ext.dart';

/// The Smart Portage mark: drawn in code (no image files), two figures holding hands inside a soft circle.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: CustomPaint(size: Size.square(size), painter: _MarkPainter(scheme.primary, scheme.secondary, scheme.primaryContainer)),
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.primary, this.accent, this.bg);

  final Color primary;
  final Color accent;
  final Color bg;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    canvas.drawCircle(Offset(w / 2, w / 2), w / 2, Paint()..color = bg);
    final big = Paint()..color = primary;
    final small = Paint()..color = accent;
    // adult
    canvas.drawCircle(Offset(w * .38, w * .32), w * .09, big);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * .29, w * .44, w * .18, w * .32), Radius.circular(w * .08)), big);
    // child
    canvas.drawCircle(Offset(w * .64, w * .46), w * .07, small);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * .57, w * .55, w * .14, w * .21), Radius.circular(w * .06)), small);
    // joined hands
    final arm = Paint()
      ..color = primary
      ..strokeWidth = w * .035
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w * .46, w * .55), Offset(w * .58, w * .6), arm);
  }

  @override
  bool shouldRepaint(covariant _MarkPainter old) => old.primary != primary || old.accent != accent;
}

class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Column(children: [
      const BrandMark(size: 84),
      const SizedBox(height: 12),
      Text(context.l.appName, style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      Text(context.l.appTagline, textAlign: TextAlign.center, style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
    ]);
  }
}

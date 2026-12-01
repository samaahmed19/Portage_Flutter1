import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../utils/l10n_ext.dart';

/// The Trisomy mark, drawn in code (no image files) like the app icon: a smiling sun-yellow circle resting on
/// coral and mint circles (the child, the family and the specialist), inside a soft primary circle.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(child: CustomPaint(size: Size.square(size), painter: _MarkPainter(Theme.of(context).colorScheme.primary)));
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.bg);

  final Color bg;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    canvas.drawCircle(Offset(w / 2, w / 2), w / 2, Paint()..color = bg);
    final r = w * .17;
    canvas.drawCircle(Offset(w * .37, w * .6), r, Paint()..color = AppColors.coral);
    canvas.drawCircle(Offset(w * .63, w * .6), r, Paint()..color = AppColors.sage);
    canvas.drawCircle(Offset(w * .5, w * .38), r, Paint()..color = AppColors.accent);
    final ink = Paint()..color = AppColors.ink;
    canvas.drawCircle(Offset(w * .45, w * .36), w * .022, ink);
    canvas.drawCircle(Offset(w * .55, w * .36), w * .022, ink);
    final smile = Path()
      ..moveTo(w * .44, w * .42)
      ..quadraticBezierTo(w * .5, w * .47, w * .56, w * .42);
    canvas.drawPath(
        smile,
        Paint()
          ..color = AppColors.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * .02
          ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(covariant _MarkPainter old) => old.bg != bg;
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

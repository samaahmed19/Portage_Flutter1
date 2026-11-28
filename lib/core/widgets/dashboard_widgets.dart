import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Dashboard building blocks, the same pattern as the team's ERP reports: a strip of KPI tiles, then cards laid
/// out in a responsive grid (1 column on phones, 2 on tablets, 3 on wide screens). Colours come from the theme.

/// Lays [children] out in equal columns that fit the width; [minWidth] is the narrowest a card may get.
class CardGrid extends StatelessWidget {
  const CardGrid({super.key, required this.children, this.minWidth = 320, this.maxColumns = 3, this.gap = 12});

  final List<Widget> children;
  final double minWidth;
  final int maxColumns;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final cols = math.max(1, math.min(maxColumns, ((c.maxWidth + gap) / (minWidth + gap)).floor()));
      final w = (c.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(spacing: gap, runSpacing: gap, children: [for (final x in children) SizedBox(width: w, child: x)]);
    });
  }
}

/// One number with its label (and an optional line under it). Tappable when [onTap] is set.
class KpiTile extends StatelessWidget {
  const KpiTile({super.key, required this.icon, required this.label, required this.value, this.sub, this.tone, this.onTap});

  final IconData icon;
  final String label;
  final String value;
  final String? sub;

  /// Accent of the number: null = primary; use a ColorScheme colour (error, tertiary, ...).
  final Color? tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final color = tone ?? t.colorScheme.primary;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 96),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                  child: Icon(icon, size: 18, color: color),
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(label, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant), maxLines: 2)),
              ]),
              const SizedBox(height: 8),
              Text(value, style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, color: color)),
              if (sub != null) Text(sub!, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A strip of KPI tiles: 2 per row on phones, up to 6 on wide screens.
class KpiStrip extends StatelessWidget {
  const KpiStrip({super.key, required this.tiles});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      const gap = 10.0;
      final cols = c.maxWidth >= 1100 ? 6 : (c.maxWidth >= 760 ? 4 : (c.maxWidth >= 520 ? 3 : 2));
      final w = (c.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(spacing: gap, runSpacing: gap, children: [for (final x in tiles) SizedBox(width: w, child: x)]);
    });
  }
}

/// A titled card for the dashboard grid, with an optional action in the header.
class DashCard extends StatelessWidget {
  const DashCard({super.key, required this.title, required this.icon, required this.child, this.action, this.count});

  final String title;
  final IconData icon;
  final Widget child;
  final Widget? action;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(icon, size: 20, color: t.colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
            if (count != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: t.colorScheme.secondaryContainer, borderRadius: BorderRadius.circular(12)),
                child: Text('$count', style: t.textTheme.labelMedium?.copyWith(color: t.colorScheme.onSecondaryContainer)),
              ),
            if (action != null) action!,
          ]),
          const SizedBox(height: 8),
          child,
        ]),
      ),
    );
  }
}

/// Grouped bars per period (e.g. sessions done / missed per week), with a small legend.
class TrendBars extends StatelessWidget {
  const TrendBars({super.key, required this.labels, required this.series, this.height = 170});

  final List<String> labels;

  /// (name, colour, one value per label)
  final List<(String, Color, List<int>)> series;
  final double height;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final max = series.expand((s) => s.$3).fold<int>(0, math.max);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 14, children: [
        for (final s in series)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: s.$2, borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 6),
            Text('${s.$1} (${s.$3.fold<int>(0, (a, b) => a + b)})', style: t.textTheme.bodySmall),
          ]),
      ]),
      const SizedBox(height: 8),
      SizedBox(
        height: height,
        child: Semantics(
          label: [for (final s in series) '${s.$1}: ${s.$3.join(', ')}'].join('. '),
          child: CustomPaint(painter: _BarsPainter(series.map((s) => (s.$2, s.$3)).toList(), max, t.colorScheme.outlineVariant), size: Size.infinite),
        ),
      ),
      const SizedBox(height: 4),
      Row(children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(child: Text(labels[i], textAlign: TextAlign.center, style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant))),
      ]),
    ]);
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.series, this.max, this.grid);

  final List<(Color, List<int>)> series;
  final int max;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = size.height * i / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    if (series.isEmpty || max == 0) return;
    final n = series.first.$2.length;
    if (n == 0) return;
    final slot = size.width / n;
    final barW = math.min(18.0, slot * 0.7 / series.length);
    for (var i = 0; i < n; i++) {
      final groupW = barW * series.length;
      var x = slot * i + (slot - groupW) / 2;
      for (final s in series) {
        final v = i < s.$2.length ? s.$2[i] : 0;
        final h = size.height * v / max;
        final r = RRect.fromRectAndCorners(Rect.fromLTWH(x, size.height - h, barW - 2, h), topLeft: const Radius.circular(4), topRight: const Radius.circular(4));
        canvas.drawRRect(r, Paint()..color = s.$1);
        x += barW;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BarsPainter old) => old.series != series || old.max != max || old.grid != grid;
}

/// Horizontal bars of shares (0..1), e.g. how much of each domain the children can do.
class ShareBars extends StatelessWidget {
  const ShareBars({super.key, required this.items});

  /// (label, share 0..1, text on the end)
  final List<(String, double, String)> items;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final x in items)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(x.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.textTheme.bodyMedium)),
              Text(x.$3, style: t.textTheme.bodySmall),
            ]),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: x.$2.clamp(0, 1).toDouble(), minHeight: 8, backgroundColor: t.colorScheme.primary.withValues(alpha: 0.12)),
            ),
          ]),
        ),
    ]);
  }
}

import 'package:flutter/material.dart';

import '../../../core/utils/l10n_ext.dart';
import '../data/guides_repository.dart';

/// Phase 9b: one activity's "how to practise" guide, as the family and the reviewer read it.
class GuideView extends StatelessWidget {
  const GuideView({super.key, required this.guide, this.dense = false});

  final GuideContent guide;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final s = t.colorScheme;
    Widget block(IconData icon, String title, Widget child, {Color? tone}) => Padding(
          padding: EdgeInsets.only(bottom: dense ? 8 : 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 20, color: tone ?? s.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: t.textTheme.labelLarge?.copyWith(color: tone ?? s.primary, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                child,
              ]),
            ),
          ]),
        );
    Text para(String v) => Text(v, style: t.textTheme.bodyMedium);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      block(Icons.flag_outlined, l.guideGoal, para(guide.goal)),
      if (guide.materials.isNotEmpty) block(Icons.inventory_2_outlined, l.guideMaterials, para(guide.materials.join(l.listSeparator))),
      block(
        Icons.format_list_numbered,
        l.guideSteps,
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < guide.steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                CircleAvatar(radius: 11, backgroundColor: s.primaryContainer, child: Text('${i + 1}', style: t.textTheme.labelSmall?.copyWith(color: s.onPrimaryContainer))),
                const SizedBox(width: 8),
                Expanded(child: para(guide.steps[i])),
              ]),
            ),
        ]),
      ),
      block(Icons.south_outlined, l.guideEasier, para(guide.easier), tone: s.tertiary),
      block(Icons.north_outlined, l.guideHarder, para(guide.harder), tone: s.tertiary),
      block(Icons.emoji_events_outlined, l.guideSuccess, para(guide.successSign), tone: s.secondary),
      block(Icons.health_and_safety_outlined, l.guideSafety, para(guide.safety), tone: s.error),
    ]);
  }
}

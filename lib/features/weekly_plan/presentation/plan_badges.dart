import 'package:flutter/material.dart';

import '../../../core/utils/l10n_ext.dart';

/// A small status pill (icon + text) in theme colours, readable in light and dark mode.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.icon, required this.label, required this.background, required this.foreground});

  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: foreground),
        const SizedBox(width: 4),
        Flexible(child: Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: foreground))),
      ]),
    );
  }
}

/// Feature 4: an activity the child failed in the assessment and the specialist later confirmed as mastered.
class MasteredBadge extends StatelessWidget {
  const MasteredBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return StatusPill(icon: Icons.verified_outlined, label: context.l.masteredLabel, background: s.primaryContainer, foreground: s.onPrimaryContainer);
  }
}

/// Feature 4: the guardian's mark for the week ('done', 'not_done' or not marked yet).
class HomeStatusBadge extends StatelessWidget {
  const HomeStatusBadge({super.key, required this.status});

  final String? status;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final s = Theme.of(context).colorScheme;
    return switch (status) {
      'done' => StatusPill(icon: Icons.check, label: l.homeDoneLabel, background: s.secondaryContainer, foreground: s.onSecondaryContainer),
      'not_done' => StatusPill(icon: Icons.close, label: l.homeNotDoneLabel, background: s.errorContainer, foreground: s.onErrorContainer),
      _ => StatusPill(icon: Icons.schedule, label: l.homeOpenLabel, background: s.surfaceContainerHighest, foreground: s.onSurfaceVariant),
    };
  }
}

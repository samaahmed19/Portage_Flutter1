import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/session/session_cubit.dart';
import '../../core/widgets/section_hint.dart';
import '../../core/utils/l10n_ext.dart';
import '../../core/widgets/info_rows.dart';
import '../../core/widgets/joy.dart';
import '../../core/widgets/states.dart';
import '../cycles/presentation/child_cycle_card.dart';
import '../weekly_plan/presentation/weekly_plan_page.dart';

/// The guardian's home on the child account. Phase 8: a bright welcome, then this week's home plan right at
/// the top (a new plan replaces the old one as the active plan), and the follow-up details (specialist,
/// center, sessions and attendance) at the bottom.
class ChildHomePage extends StatelessWidget {
  const ChildHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final me = context.select((SessionCubit c) => c.state.me);
    if (me == null) return const LoadingView();
    final t = Theme.of(context);
    final s = t.colorScheme;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              decoration: BoxDecoration(color: s.primaryContainer, borderRadius: BorderRadius.circular(24)),
              child: Row(children: [
                const HappyBear(mood: BearMood.wave, t: 0.5, size: 72),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(l.welcomeChild(me.displayName),
                        style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: s.onPrimaryContainer)),
                    const SizedBox(height: 4),
                    Text(l.childHomeCheer, style: t.textTheme.bodyMedium?.copyWith(color: s.onPrimaryContainer)),
                  ]),
                ),
              ]),
            ),
            const SectionHint(section: 'home', padding: EdgeInsets.only(top: 8)),
            const SizedBox(height: 12),
            if (me.usesDefaultPassword) ...[ExplainNote(text: l.defaultPasswordWarning, icon: Icons.warning_amber_outlined), const SizedBox(height: 12)],
            if (!me.profileComplete) ...[ExplainNote(text: l.completeProfileHint, icon: Icons.assignment_ind_outlined), const SizedBox(height: 12)],
            Row(children: [
              Icon(Icons.star_rounded, color: s.tertiary),
              const SizedBox(width: 6),
              Text(l.thisWeekAtHome, style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            ]),
            const SizedBox(height: 8),
            WeeklyPlansCard(childId: me.id, guardianView: true),
            const SizedBox(height: 20),
            Text(l.childFollowUp, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: s.onSurfaceVariant)),
            const SizedBox(height: 8),
            SectionCard(title: l.followedBy, icon: Icons.medical_services_outlined, children: [
              InfoRow(label: l.specialist, value: me.specialistName ?? ''),
              InfoRow(label: l.center, value: me.centerName ?? ''),
            ]),
            const SizedBox(height: 12),
            ChildCycleCard(childId: me.id, guardianView: true),
          ]),
        ),
      ),
    ]);
  }
}

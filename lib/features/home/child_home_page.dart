import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/session/session_cubit.dart';
import '../../core/widgets/section_hint.dart';
import '../../core/utils/l10n_ext.dart';
import '../../core/widgets/info_rows.dart';
import '../../core/widgets/states.dart';
import '../cycles/presentation/child_cycle_card.dart';
import '../weekly_plan/presentation/weekly_plan_page.dart';

/// The guardian's home on the child account: welcome, who follows the child, profile reminders, and this
/// week's home plan (the activities the specialist chose from the errors report).
class ChildHomePage extends StatelessWidget {
  const ChildHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final me = context.select((SessionCubit c) => c.state.me);
    if (me == null) return const LoadingView();
    final t = Theme.of(context);
    return ListView(padding: const EdgeInsets.all(16), children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(l.welcomeChild(me.displayName), style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SectionHint(section: 'home', padding: EdgeInsets.only(top: 8)),
            const SizedBox(height: 12),
            if (me.usesDefaultPassword) ...[ExplainNote(text: l.defaultPasswordWarning, icon: Icons.warning_amber_outlined), const SizedBox(height: 12)],
            if (!me.profileComplete) ...[ExplainNote(text: l.completeProfileHint, icon: Icons.assignment_ind_outlined), const SizedBox(height: 12)],
            SectionCard(title: l.followedBy, icon: Icons.medical_services_outlined, children: [
              InfoRow(label: l.specialist, value: me.specialistName ?? ''),
              InfoRow(label: l.center, value: me.centerName ?? ''),
            ]),
            const SizedBox(height: 12),
            ChildCycleCard(childId: me.id, guardianView: true),
            const SizedBox(height: 12),
            Text(l.thisWeekAtHome, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            WeeklyPlansCard(childId: me.id, guardianView: true),
          ]),
        ),
      ),
    ]);
  }
}

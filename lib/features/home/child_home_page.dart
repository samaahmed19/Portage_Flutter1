import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/session/session_cubit.dart';
import '../../core/utils/l10n_ext.dart';
import '../../core/widgets/info_rows.dart';
import '../../core/widgets/states.dart';

/// The guardian's home on the child account. Home activities (sent by the specialist) arrive with
/// the next features; for now it welcomes, shows who follows the child, and asks to complete the profile.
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
            const SizedBox(height: 12),
            if (me.usesDefaultPassword) ...[ExplainNote(text: l.defaultPasswordWarning, icon: Icons.warning_amber_outlined), const SizedBox(height: 12)],
            if (!me.profileComplete) ...[ExplainNote(text: l.completeProfileHint, icon: Icons.assignment_ind_outlined), const SizedBox(height: 12)],
            SectionCard(title: l.followedBy, icon: Icons.medical_services_outlined, children: [
              InfoRow(label: l.specialist, value: me.specialistName ?? ''),
              InfoRow(label: l.center, value: me.centerName ?? ''),
            ]),
            const SizedBox(height: 12),
            Card(child: EmptyView(icon: Icons.extension_outlined, title: l.activitiesComingTitle, message: l.activitiesComingBody)),
          ]),
        ),
      ),
    ]);
  }
}

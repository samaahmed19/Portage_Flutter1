import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/di/locator.dart';
import '../../core/session/session_cubit.dart';
import '../../core/state/load_cubit.dart';
import '../../core/utils/l10n_ext.dart';
import '../../core/widgets/states.dart';
import '../../l10n/app_localizations.dart';
import 'data/dev_team_repository.dart';
import 'presentation/dev_flip_card.dart';
import 'presentation/dev_team_admin_page.dart';

/// The people behind Smart Portage, as flip cards (CS Gawda's developers page). Loaded from the server
/// (public), editable by the platform owner from "Manage team".
class DevTeamPage extends StatefulWidget {
  const DevTeamPage({super.key});

  @override
  State<DevTeamPage> createState() => _DevTeamPageState();
}

class _DevTeamPageState extends State<DevTeamPage> {
  late final LoadCubit<List<DevMember>> _cubit = LoadCubit(() => sl<DevTeamRepository>().load());

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _manage(List<DevMember> members) async {
    final saved = await Navigator.of(context).push<List<DevMember>>(MaterialPageRoute(builder: (_) => DevTeamAdminPage(members: members)));
    if (saved != null) {
      _cubit.set(saved);
    } else {
      _cubit.reload(quiet: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final me = context.select((SessionCubit c) => c.state.me);
    final owner = (me?.isPlatform ?? false) && me!.canEdit;
    return BlocBuilder<LoadCubit<List<DevMember>>, LoadState<List<DevMember>>>(
      bloc: _cubit,
      builder: (context, state) => Scaffold(
        appBar: AppBar(title: Text(l.devTeam), actions: [
          if (owner && state is Loaded<List<DevMember>>)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: TextButton.icon(onPressed: () => _manage(state.data), icon: const Icon(Icons.manage_accounts_outlined), label: Text(l.manageTeam)),
            ),
        ]),
        body: switch (state) {
          Loading() => const LoadingView(),
          LoadFailed(:final failure) => ErrorView(failure: failure, onRetry: _cubit.reload),
          Loaded(data: final members) => RefreshIndicator(
              onRefresh: () => _cubit.reload(quiet: true),
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 32), children: [
                Text(l.appName, textAlign: TextAlign.center, style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, color: t.colorScheme.primary)),
                const SizedBox(height: 4),
                Text(l.devTeamIntro, textAlign: TextAlign.center, style: t.textTheme.bodyMedium),
                const SizedBox(height: 4),
                Text(l.flipHint, textAlign: TextAlign.center, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 20),
                if (members.isEmpty)
                  EmptyView(
                    icon: Icons.groups_2_outlined,
                    title: l.devTeamEmpty,
                    action: owner ? FilledButton.icon(onPressed: () => _manage(members), icon: const Icon(Icons.person_add_alt_1), label: Text(l.addMember)) : null,
                  ),
                for (final g in _groups(members)) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(g.$1(l), textAlign: TextAlign.center, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  ),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 16,
                    runSpacing: 16,
                    children: [for (final m in g.$2) DevFlipCard(key: ValueKey('${m.id}:${m.photoVersion}'), member: m)],
                  ),
                  const SizedBox(height: 28),
                ],
                Text(l.universityLine, textAlign: TextAlign.center, style: t.textTheme.bodySmall),
              ]),
            ),
        },
      ),
    );
  }

  /// Supervision first (supervisor + co-supervisors), then the team, then anyone else; order kept within a group.
  List<(String Function(AppLocalizations), List<DevMember>)> _groups(List<DevMember> all) {
    final sup = all.where((m) => m.group == 'supervisor' || m.group == 'co_supervisor').toList();
    final team = all.where((m) => m.group == 'student').toList();
    final other = all.where((m) => !const {'supervisor', 'co_supervisor', 'student'}.contains(m.group)).toList();
    return [
      if (sup.isNotEmpty) ((l) => l.supervision, sup),
      if (team.isNotEmpty) ((l) => l.teamMembers, team),
      if (other.isNotEmpty) ((l) => l.devGroupOther, other),
    ];
  }
}

/// "POWERED BY · Development team", under the navigation rail, at the bottom of sign-in and profile.
class PoweredBy extends StatelessWidget {
  const PoweredBy({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    void open() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const DevTeamPage()));
    if (compact) {
      return IconButton(tooltip: '${l.poweredBy} · ${l.devTeam}', onPressed: open, icon: const Icon(Icons.groups_2_outlined));
    }
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: open,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(l.poweredBy.toUpperCase(), style: t.textTheme.labelSmall?.copyWith(letterSpacing: 2, color: t.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 2),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.groups_2_outlined, size: 16, color: t.colorScheme.primary),
              const SizedBox(width: 6),
              Text(l.devTeam, style: t.textTheme.labelMedium?.copyWith(color: t.colorScheme.primary)),
            ]),
          ]),
        ),
      ),
    );
  }
}

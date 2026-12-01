import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/locator.dart';
import '../../../core/state/load_cubit.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/dashboard_widgets.dart';
import '../../../core/widgets/states.dart';
import '../data/platform_repository.dart';

/// Phase 8: the platform owner's dashboard. It shows how the platform is used (centers, accounts, sign-ins)
/// and never a child's name, profile or assessment: those belong to the centers.
class PlatformOverviewPage extends StatefulWidget {
  const PlatformOverviewPage({super.key});

  @override
  State<PlatformOverviewPage> createState() => _PlatformOverviewPageState();
}

class _PlatformOverviewPageState extends State<PlatformOverviewPage> {
  late final LoadCubit<PlatformOverview> _cubit = LoadCubit(() => sl<PlatformRepository>().overview());

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    return BlocBuilder<LoadCubit<PlatformOverview>, LoadState<PlatformOverview>>(
      bloc: _cubit,
      builder: (context, state) => switch (state) {
        Loading() => const LoadingView(),
        LoadFailed(:final failure) => ErrorView(failure: failure, onRetry: _cubit.reload),
        Loaded(data: final o) => RefreshIndicator(
            onRefresh: () => _cubit.reload(quiet: true),
            child: LayoutBuilder(builder: (context, c) {
              const maxW = 1280.0;
              final side = c.maxWidth > maxW ? (c.maxWidth - maxW) / 2 : 0.0;
              return ListView(padding: EdgeInsets.fromLTRB(16 + side, 12, 16 + side, 24), children: [
                Text(l.ownerOverview, style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(l.ownerOverviewHint, style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 12),
                KpiStrip(tiles: [
                  KpiTile(icon: Icons.apartment_outlined, label: l.navCenters, value: '${o.total('centers')}', sub: l.ownerActiveCenters(o.total('centersActive'))),
                  KpiTile(icon: Icons.admin_panel_settings_outlined, label: l.ownerAdmins, value: '${o.total('admins')}'),
                  KpiTile(icon: Icons.groups_outlined, label: l.ownerSpecialists, value: '${o.total('specialists')}'),
                  KpiTile(icon: Icons.child_care_outlined, label: l.ownerChildAccounts, value: '${o.total('children')}'),
                  KpiTile(icon: Icons.login_outlined, label: l.ownerActive30, value: '${o.total('active30d')}', sub: l.ownerNeverSignedIn(o.total('neverSignedIn'))),
                  KpiTile(
                    icon: Icons.block_outlined,
                    label: l.ownerDisabled,
                    value: '${o.total('disabledAccounts')}',
                    tone: o.total('disabledAccounts') > 0 ? t.colorScheme.error : null,
                  ),
                ]),
                const SizedBox(height: 16),
                DashCard(
                  title: l.ownerCentersActivity,
                  icon: Icons.apartment_outlined,
                  count: o.centers.length,
                  child: o.centers.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(l.noCenters, style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
                        )
                      : Column(children: [
                          for (final x in o.centers)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                backgroundColor: x.active ? t.colorScheme.primaryContainer : t.colorScheme.errorContainer,
                                child: Icon(Icons.apartment_outlined, color: x.active ? t.colorScheme.onPrimaryContainer : t.colorScheme.onErrorContainer),
                              ),
                              title: Text(x.name),
                              subtitle: Text([
                                '${l.centerCode}: ${x.code}',
                                l.ownerCenterCounts(x.staffCount, x.childrenCount),
                                l.ownerLastSignIn(x.lastSignInAt == null ? l.never : formatDate(x.lastSignInAt)),
                              ].join(l.listSeparator)),
                              trailing: x.active ? Text(l.ownerActive30Short(x.active30d)) : Chip(label: Text(l.suspended)),
                            ),
                        ]),
                ),
              ]);
            }),
          ),
      },
    );
  }
}

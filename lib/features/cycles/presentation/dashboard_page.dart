import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/locator.dart';
import '../../../core/session/session_cubit.dart';
import '../../../core/state/load_cubit.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/section_hint.dart';
import '../../../core/widgets/dashboard_widgets.dart';
import '../../../core/widgets/playful.dart';
import '../../../core/widgets/states.dart';
import '../../../l10n/app_localizations.dart';
import '../../children/presentation/child_details_page.dart';
import '../../weekly_plan/presentation/weekly_plan_page.dart';
import '../data/cycles_repository.dart';
import 'schedule_page.dart';
import 'session_widgets.dart';

/// Phase 8: "my work" for specialists and admins (admins also work as specialists): the children assigned to
/// this account as cards first, then plans waiting for a check and today's sessions. Center-wide numbers and
/// the old KPI tiles are gone; attendance lives in each child's profile.
class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late final LoadCubit<Dashboard> _cubit = LoadCubit(() => sl<CyclesRepository>().dashboard());

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    _cubit.reload(quiet: true);
  }

  void _openSchedule() {
    final l = context.l;
    _open(Scaffold(appBar: AppBar(title: Text(l.navSchedule)), body: const SchedulePage()));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    return BlocBuilder<LoadCubit<Dashboard>, LoadState<Dashboard>>(
      bloc: _cubit,
      builder: (context, state) => switch (state) {
        Loading() => const LoadingView(),
        LoadFailed(:final failure) => ErrorView(failure: failure, onRetry: _cubit.reload),
        Loaded(data: final d) => RefreshIndicator(
            onRefresh: () => _cubit.reload(quiet: true),
            child: LayoutBuilder(builder: (context, c) {
              const maxW = 1280.0;
              final side = c.maxWidth > maxW ? (c.maxWidth - maxW) / 2 : 0.0;
              final editable = sl<SessionCubit>().state.me?.canEdit ?? false;
              return ListView(padding: EdgeInsets.fromLTRB(16 + side, 4, 16 + side, 24), children: [
                const SectionHint(section: 'dashboard', padding: EdgeInsets.only(top: 8, bottom: 8)),
                PortalHero(
                  critter: Critter.bunny,
                  title: l.heroStaffHello(sl<SessionCubit>().state.me?.displayName ?? ''),
                  subtitle: d.children.isEmpty ? l.dashMine : '${l.dashMine} · ${l.dashChildrenCount(d.children.length)}',
                  color: AppColors.sea,
                ),
                const SizedBox(height: 16),
                if (d.children.isEmpty)
                  EmptyView(icon: Icons.child_care_outlined, title: l.dashNoChildren, message: l.dashNoChildrenHint)
                else
                  CardGrid(minWidth: 280, maxColumns: 4, children: [
                    for (final (i, k) in d.children.indexed)
                      Entrance(
                        delay: Duration(milliseconds: 60 * (i < 8 ? i : 8)),
                        child: Squish(child: _ChildCard(child: k, onTap: () => _open(ChildDetailsPage(childId: k.id)))),
                      ),
                  ]),
                const SizedBox(height: 16),
                CardGrid(minWidth: 340, maxColumns: 2, children: [
                  DashCard(
                    title: l.dashRetest,
                    icon: Icons.fact_check_outlined,
                    count: d.retest.length,
                    child: Column(children: [
                      if (d.retest.isEmpty) _empty(context, l.noRetest),
                      for (final x in d.retest)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.fact_check_outlined, color: t.colorScheme.primary),
                          title: Text(x.childName),
                          subtitle: Text(l.toCheckCount(x.toCheck)),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _open(WeeklyPlanPage(planId: x.planId)),
                        ),
                    ]),
                  ),
                  DashCard(
                    title: l.dashToday,
                    icon: Icons.today_outlined,
                    count: d.today.length,
                    action: TextButton(onPressed: _openSchedule, child: Text(l.dashAllSessions)),
                    child: Column(children: [
                      if (d.today.isEmpty) _empty(context, l.noSessionsToday),
                      for (final s in d.today) SessionTile(session: s, editable: editable, onChanged: (_) => _cubit.reload(quiet: true)),
                    ]),
                  ),
                ]),
              ]);
            }),
          ),
      },
    );
  }

  Widget _empty(BuildContext context, String text) =>
      Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(text, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)));
}

/// The label and colour of a child's assessment state on the dashboard card.
(String, Color, Color) assessmentStatusStyle(AppLocalizations l, ColorScheme s, String status) => switch (status) {
      'in_progress' => (l.assessmentRunning, s.secondaryContainer, s.onSecondaryContainer),
      'running' => (l.dashStatusInCycle, s.primaryContainer, s.onPrimaryContainer),
      'due' => (l.dashStatusDue, s.tertiaryContainer, s.onTertiaryContainer),
      'overdue' => (l.dashStatusOverdue, s.errorContainer, s.onErrorContainer),
      _ => (l.dashStatusFirst, s.surfaceContainerHighest, s.onSurfaceVariant),
    };

class _ChildCard extends StatelessWidget {
  const _ChildCard({required this.child, required this.onTap});

  final DashChild child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final k = child;
    final (label, bg, fg) = assessmentStatusStyle(l, t.colorScheme, k.assessmentStatus);
    final tr = k.training;
    final progress = tr == null || tr.total == 0 ? null : (tr.homeDone / tr.total).clamp(0, 1).toDouble();
    // A soft glow in the colour of the child's state (neon on dark, a tint on light).
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      elevation: 6,
      shadowColor: bg.withValues(alpha: 0.9),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: bg, width: 2)),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              AppAvatar(userId: k.id, name: k.fullName, hasPhoto: k.hasPhoto, version: k.photoVersion, radius: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(k.fullName, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(formatAge(l, k.ageMonths), style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                ]),
              ),
            ]),
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
                child: Text(label, style: t.textTheme.labelMedium?.copyWith(color: fg, fontWeight: FontWeight.w600)),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              k.lastAssessmentAt == null ? l.dashNoAssessmentYet : l.dashLastAssessment(formatDate(k.lastAssessmentAt)),
              style: t.textTheme.bodySmall,
            ),
            if (k.nextAssessmentOn != null) Text(l.dashNextAssessment(formatDate(k.nextAssessmentOn)), style: t.textTheme.bodySmall),
            const SizedBox(height: 10),
            if (tr == null)
              Text(l.dashNoPlan, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant))
            else ...[
              Row(children: [
                Expanded(child: Text(l.dashTraining(tr.homeDone, tr.total), style: t.textTheme.bodySmall)),
                if (tr.toCheck > 0) Text(l.toCheckCount(tr.toCheck), style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.tertiary)),
              ]),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(value: progress ?? 0, minHeight: 6),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

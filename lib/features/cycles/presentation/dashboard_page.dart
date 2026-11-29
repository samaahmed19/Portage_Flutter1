import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/locator.dart';
import '../../../core/widgets/section_hint.dart';
import '../../../core/errors/error_text.dart';
import '../../../core/session/session_cubit.dart';
import '../../../core/state/load_cubit.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/dashboard_widgets.dart';
import '../../../core/widgets/states.dart';
import '../../../l10n/app_localizations.dart';
import '../../children/presentation/child_details_page.dart';
import '../../staff/data/staff_repository.dart';
import '../../weekly_plan/presentation/weekly_plan_page.dart';
import '../data/cycles_repository.dart';
import 'session_widgets.dart';

String dashboardCardTitle(AppLocalizations l, String key) => switch (key) {
      'kpis' => l.dashKpis,
      'today' => l.dashToday,
      'week' => l.dashWeek,
      'due' => l.dashDue,
      'retest' => l.dashRetest,
      'attention' => l.dashAttention,
      'sessionsTrend' => l.dashSessionsTrend,
      'masteredTrend' => l.dashMasteredTrend,
      'domains' => l.dashDomains,
      _ => key,
    };

IconData dashboardCardIcon(String key) => switch (key) {
      'kpis' => Icons.insights_outlined,
      'today' => Icons.today_outlined,
      'week' => Icons.date_range_outlined,
      'due' => Icons.assignment_late_outlined,
      'retest' => Icons.fact_check_outlined,
      'attention' => Icons.notification_important_outlined,
      'sessionsTrend' => Icons.bar_chart,
      'masteredTrend' => Icons.verified_outlined,
      'domains' => Icons.donut_large_outlined,
      _ => Icons.dashboard_outlined,
    };

/// Feature 5: the staff dashboard (a specialist's children, a center, or every center for the platform owner).
/// KPI tiles, then cards in a responsive grid. Each account orders and hides its own cards ("Arrange"), and the
/// arrangement follows the account to any device.
class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  String? _specialistId;
  late final LoadCubit<Dashboard> _cubit = LoadCubit(() => sl<CyclesRepository>().dashboard(specialistId: _specialistId));
  List<StaffMember>? _staff;

  @override
  void initState() {
    super.initState();
    final me = sl<SessionCubit>().state.me;
    if (me?.canManageCenter ?? false) {
      sl<StaffRepository>().list().then((r) => r.fold((_) {}, (s) {
            if (mounted) setState(() => _staff = s);
          }));
    }
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _openChild(String childId) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ChildDetailsPage(childId: childId)));
    _cubit.reload(quiet: true);
  }

  Future<void> _arrange(Dashboard d) async {
    final result = await showModalBottomSheet<DashboardLayout>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ArrangeSheet(layout: d.layout),
    );
    if (result == null || !mounted) return;
    final l = context.l;
    final res = await sl<CyclesRepository>().saveLayout(result);
    if (!mounted) return;
    res.fold((f) => showMessage(context, errorText(l, f)), (_) => _cubit.reload(quiet: true));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final me = context.select((SessionCubit c) => c.state.me);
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
              final visible = d.layout.order.where((k) => !d.layout.hidden.contains(k)).toList();
              final cards = [for (final k in visible.where((k) => k != 'kpis')) _card(context, d, k)];
              return ListView(padding: EdgeInsets.fromLTRB(16 + side, 4, 16 + side, 24), children: [
                const SectionHint(section: 'dashboard', padding: EdgeInsets.only(top: 8, bottom: 8)),
                Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(d.mine ? l.dashMine : l.dashCenter, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                  if (_staff != null && _staff!.isNotEmpty)
                    DropdownButton<String?>(
                      value: _specialistId,
                      hint: Text(l.allSpecialists),
                      items: [
                        DropdownMenuItem<String?>(value: null, child: Text(l.allSpecialists)),
                        for (final s in _staff!) DropdownMenuItem<String?>(value: s.id, child: Text(s.displayName)),
                      ],
                      onChanged: (v) {
                        setState(() => _specialistId = v);
                        _cubit.reload();
                      },
                    ),
                  if (!(me?.isGuest ?? true))
                    OutlinedButton.icon(onPressed: () => _arrange(d), icon: const Icon(Icons.dashboard_customize_outlined), label: Text(l.arrangeDashboard)),
                ]),
                const SizedBox(height: 12),
                if (visible.contains('kpis')) ...[_kpis(context, d), const SizedBox(height: 12)],
                if (cards.isEmpty && !visible.contains('kpis'))
                  EmptyView(icon: Icons.dashboard_customize_outlined, title: l.dashAllHidden, message: l.dashAllHiddenHint)
                else
                  CardGrid(children: cards),
              ]);
            }),
          ),
      },
    );
  }

  Widget _kpis(BuildContext context, Dashboard d) {
    final l = context.l;
    final s = Theme.of(context).colorScheme;
    final att = d.kpis['attendance'];
    final home = d.kpis['homeRate'];
    return KpiStrip(tiles: [
      KpiTile(icon: Icons.child_care_outlined, label: l.kpiChildren, value: '${d.kpi('children')}', sub: l.kpiInCycle(d.kpi('inCycle'))),
      KpiTile(icon: Icons.today_outlined, label: l.kpiSessionsToday, value: '${d.kpi('sessionsToday')}', sub: l.kpiThisWeek(d.kpi('sessionsWeek'))),
      KpiTile(
        icon: Icons.assignment_late_outlined,
        label: l.kpiDue,
        value: '${d.kpi('due') + d.kpi('overdue')}',
        sub: d.kpi('overdue') > 0 ? l.kpiOverdue(d.kpi('overdue')) : null,
        tone: d.kpi('overdue') > 0 ? s.error : null,
      ),
      KpiTile(icon: Icons.edit_calendar_outlined, label: l.kpiToRecord, value: '${d.kpi('toRecord')}', tone: d.kpi('toRecord') > 0 ? s.tertiary : null),
      KpiTile(icon: Icons.how_to_reg_outlined, label: l.attendance, value: att == null ? '-' : '$att%', sub: l.last8Weeks),
      KpiTile(icon: Icons.home_outlined, label: l.kpiHomeRate, value: home == null ? '-' : '$home%', sub: l.kpiToRetest(d.kpi('toRetest'))),
      KpiTile(icon: Icons.verified_outlined, label: l.kpiMastered30, value: '${d.kpi('mastered30')}'),
      KpiTile(icon: Icons.assignment_ind_outlined, label: l.kpiFirstNeeded, value: '${d.kpi('firstAssessmentNeeded')}', sub: l.kpiInProgress(d.kpi('inProgress'))),
    ]);
  }

  Widget _empty(BuildContext context, String text) =>
      Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(text, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)));

  Widget _card(BuildContext context, Dashboard d, String key) {
    final l = context.l;
    final t = Theme.of(context);
    final title = dashboardCardTitle(l, key);
    final icon = dashboardCardIcon(key);
    final editable = !(sl<SessionCubit>().state.me?.isGuest ?? true);
    void changed(TherapySession _) => _cubit.reload(quiet: true);
    switch (key) {
      case 'today':
        return DashCard(title: title, icon: icon, count: d.today.length, child: Column(children: [
          if (d.today.isEmpty) _empty(context, l.noSessionsToday),
          for (final s in d.today) SessionTile(session: s, editable: editable, onChanged: changed),
        ]));
      case 'week':
        return _weekCard(context, d, title, icon, editable, changed);
      case 'due':
        return DashCard(title: title, icon: icon, count: d.due.length, child: Column(children: [
          if (d.due.isEmpty) _empty(context, l.noneDue),
          for (final x in d.due)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(x.status == 'overdue' ? Icons.warning_amber_outlined : Icons.event_available_outlined, color: x.status == 'overdue' ? t.colorScheme.error : t.colorScheme.primary),
              title: Text(x.childName),
              subtitle: Text(x.daysLeft >= 0 ? '${formatDate(x.dueOn)} · ${l.inDays(x.daysLeft)}' : '${formatDate(x.dueOn)} · ${l.daysLate(-x.daysLeft)}'),
              trailing: x.inProgressId != null ? Chip(label: Text(l.assessmentRunning)) : const Icon(Icons.chevron_right),
              onTap: () => _openChild(x.childId),
            ),
        ]));
      case 'retest':
        return DashCard(title: title, icon: icon, count: d.retest.length, child: Column(children: [
          if (d.retest.isEmpty) _empty(context, l.noRetest),
          for (final x in d.retest)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.fact_check_outlined, color: t.colorScheme.primary),
              title: Text(x.childName),
              subtitle: Text(l.toCheckCount(x.toCheck)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => WeeklyPlanPage(planId: x.planId)));
                _cubit.reload(quiet: true);
              },
            ),
        ]));
      case 'attention':
        return DashCard(title: title, icon: icon, count: d.attention.length, child: Column(children: [
          if (d.attention.isEmpty) _empty(context, l.noAttention),
          for (final x in d.attention)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(x.reason == 'missed' ? Icons.person_off_outlined : Icons.assignment_ind_outlined, color: t.colorScheme.error),
              title: Text(x.childName),
              subtitle: Text(x.reason == 'missed' ? l.attentionMissed(x.count) : l.attentionNoAssessment),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _openChild(x.childId),
            ),
        ]));
      case 'sessionsTrend':
        return DashCard(title: title, icon: icon, child: TrendBars(
          labels: [for (final w in d.sessionsTrend) '${w.week.day}/${w.week.month}'],
          series: [
            (l.sessionDone, t.colorScheme.primary, [for (final w in d.sessionsTrend) w.done]),
            (l.sessionMissed, t.colorScheme.error, [for (final w in d.sessionsTrend) w.missed]),
          ],
        ));
      case 'masteredTrend':
        return DashCard(title: title, icon: icon, child: TrendBars(
          labels: [for (final w in d.masteredTrend) '${w.week.day}/${w.week.month}'],
          series: [(l.masteredLabel, t.colorScheme.tertiary, [for (final w in d.masteredTrend) w.mastered])],
        ));
      case 'domains':
        return DashCard(title: title, icon: icon, child: d.domains.isEmpty
            ? _empty(context, l.noAssessmentsYet)
            : ShareBars(items: [
                for (final x in d.domains) (x.name(Localizations.localeOf(context).languageCode), x.share, '${(x.share * 100).round()}%'),
              ]));
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _weekCard(BuildContext context, Dashboard d, String title, IconData icon, bool editable, void Function(TherapySession) changed) {
    final l = context.l;
    final t = Theme.of(context);
    final days = <DateTime, List<TherapySession>>{};
    for (final s in d.week) {
      final at = s.scheduledAt;
      if (at == null) continue;
      days.putIfAbsent(DateTime(at.year, at.month, at.day), () => []).add(s);
    }
    return DashCard(title: title, icon: icon, count: d.week.length, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (d.week.isEmpty) _empty(context, l.noSessionsWeek),
      for (final e in days.entries) ...[
        Padding(padding: const EdgeInsets.only(top: 6, bottom: 4), child: Text(formatDay(context, e.key), style: t.textTheme.labelLarge?.copyWith(color: t.colorScheme.primary))),
        for (final s in e.value) SessionTile(session: s, editable: editable, onChanged: changed),
      ],
    ]));
  }
}

/// "Arrange the dashboard": drag cards into order and switch each one on or off (like the team's layout screens).
class _ArrangeSheet extends StatefulWidget {
  const _ArrangeSheet({required this.layout});

  final DashboardLayout layout;

  @override
  State<_ArrangeSheet> createState() => _ArrangeSheetState();
}

class _ArrangeSheetState extends State<_ArrangeSheet> {
  late final List<String> _order = [...widget.layout.order];
  late final Set<String> _hidden = {...widget.layout.hidden};

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              Expanded(child: Text(l.arrangeDashboard, style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
              TextButton.icon(
                onPressed: () => setState(() {
                  _order
                    ..clear()
                    ..addAll(DashboardLayout.cards);
                  _hidden.clear();
                }),
                icon: const Icon(Icons.restart_alt),
                label: Text(l.resetLayout),
              ),
            ]),
          ),
          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: Text(l.arrangeDashboardHint, style: t.textTheme.bodySmall)),
          Flexible(
            child: ReorderableListView.builder(
              shrinkWrap: true,
              buildDefaultDragHandles: false,
              itemCount: _order.length,
              // onReorderItem already gives the index after the item is removed (Flutter 3.41+).
              onReorderItem: (from, to) => setState(() => _order.insert(to, _order.removeAt(from))),
              itemBuilder: (context, i) {
                final k = _order[i];
                return ListTile(
                  key: ValueKey(k),
                  leading: ReorderableDragStartListener(index: i, child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.drag_indicator))),
                  title: Row(children: [Icon(dashboardCardIcon(k), size: 20), const SizedBox(width: 8), Expanded(child: Text(dashboardCardTitle(l, k)))]),
                  trailing: Switch(value: !_hidden.contains(k), onChanged: (v) => setState(() => v ? _hidden.remove(k) : _hidden.add(k))),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(DashboardLayout(order: _order, hidden: _hidden)),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              child: Text(l.save),
            ),
          ),
        ]),
      ),
    );
  }
}

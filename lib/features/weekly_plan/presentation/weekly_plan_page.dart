import 'package:dartz/dartz.dart' show Either;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/locator.dart';
import '../../../core/errors/error_text.dart';
import '../../../core/errors/failure.dart';
import '../../../core/session/session_cubit.dart';
import '../../../core/share/share_actions.dart';
import '../../../core/state/load_cubit.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/celebration.dart';
import '../../../core/widgets/joy.dart';
import '../../../core/widgets/info_rows.dart';
import '../../../core/widgets/states.dart';
import '../../games/presentation/plan_games_card.dart';
import '../../guides/presentation/guide_view.dart';
import '../data/weekly_plan_repository.dart';
import 'plan_badges.dart';

/// The weekly home plan: the activities the specialist chose from the errors report, grouped by domain.
/// The guardian sees the active plan on the child's home.
class WeeklyPlanPage extends StatefulWidget {
  const WeeklyPlanPage({super.key, this.plan, this.planId, this.justCreated = false}) : assert(plan != null || planId != null);

  final WeeklyPlan? plan;
  final String? planId;
  final bool justCreated;

  @override
  State<WeeklyPlanPage> createState() => _WeeklyPlanPageState();
}

class _WeeklyPlanPageState extends State<WeeklyPlanPage> {
  late final LoadCubit<WeeklyPlan> _cubit = LoadCubit(() => sl<WeeklyPlanRepository>().get(widget.planId ?? widget.plan!.id));

  @override
  void initState() {
    super.initState();
    if (widget.plan != null) _cubit.set(widget.plan!);
    if (widget.justCreated) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        celebrate(context, key: 'plan-${widget.plan?.id ?? widget.planId}');
        showMessage(context, context.l.planSent);
      });
    }
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Scaffold(
      appBar: AppBar(title: Text(l.weeklyPlan)),
      body: BlocBuilder<LoadCubit<WeeklyPlan>, LoadState<WeeklyPlan>>(
        bloc: _cubit,
        builder: (context, state) => switch (state) {
          Loading() => const LoadingView(),
          LoadFailed(:final failure) => ErrorView(failure: failure, onRetry: _cubit.reload),
          Loaded(data: final p) => RefreshIndicator(
              onRefresh: () => _cubit.reload(quiet: true),
              child: ListView(padding: const EdgeInsets.all(16), children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 820),
                    child: WeeklyPlanFollowUp(key: ValueKey(p.id), plan: p, onChanged: _cubit.set),
                  ),
                ),
              ]),
            ),
        },
      ),
    );
  }
}

/// Feature 4: the same plan for the specialist and the guardian, with what each of them can do on it.
/// The guardian (child account) marks each activity of the active plan as done or not done at home;
/// the specialist re-tests the activities in the next session and confirms the ones the child mastered.
class WeeklyPlanFollowUp extends StatefulWidget {
  const WeeklyPlanFollowUp({super.key, required this.plan, this.onChanged});

  final WeeklyPlan plan;
  final ValueChanged<WeeklyPlan>? onChanged;

  @override
  State<WeeklyPlanFollowUp> createState() => _WeeklyPlanFollowUpState();
}

class _WeeklyPlanFollowUpState extends State<WeeklyPlanFollowUp> {
  late WeeklyPlan _plan = widget.plan;
  final _busy = <String>{};
  String? _error;

  @override
  void didUpdateWidget(covariant WeeklyPlanFollowUp old) {
    super.didUpdateWidget(old);
    if (!identical(old.plan, widget.plan)) _plan = widget.plan;
  }

  Future<void> _change(PlanItem item, Future<Either<Failure, WeeklyPlan>> Function() call) async {
    final l = context.l;
    setState(() {
      _busy.add(item.id);
      _error = null;
    });
    final res = await call();
    if (!mounted) return;
    setState(() => _busy.remove(item.id));
    res.fold(
      (f) => setState(() => _error = errorText(l, f)),
      (p) {
        final before = _plan;
        setState(() => _plan = p);
        widget.onChanged?.call(p);
        _cheer(before, p, item.id);
      },
    );
  }

  /// Phase 7: the bear reacts to what just changed (a skill mastered, the whole week done, one activity done,
  /// or an encouraging wave after "not done" / "not yet").
  void _cheer(WeeklyPlan before, WeeklyPlan after, String itemId) {
    final l = context.l;
    List<PlanItem> items(WeeklyPlan p) => [for (final d in p.domains) ...d.items];
    PlanItem? find(WeeklyPlan p) => items(p).where((i) => i.id == itemId).firstOrNull;
    final a = find(before), b = find(after);
    if (b == null) return;
    if (b.mastered && !(a?.mastered ?? false)) {
      Joy.show(context, JoyKind.big, message: l.joyMastered, key: 'mastered-$itemId');
    } else if (b.checkResult == 'not_yet' && a?.checkResult != 'not_yet') {
      Joy.show(context, JoyKind.encourage, message: l.joyNotYet);
    } else if (b.homeStatus == 'done' && a?.homeStatus != 'done') {
      final all = items(after);
      final allDone = all.isNotEmpty && all.every((i) => i.homeStatus == 'done' || i.mastered);
      if (allDone) {
        Joy.show(context, JoyKind.big, message: l.joyPlanAllDone, key: 'plan-done-${after.id}');
      } else {
        Joy.show(context, JoyKind.small, message: l.joyItemDone);
      }
    } else if (b.homeStatus == 'not_done' && a?.homeStatus != 'not_done') {
      Joy.show(context, JoyKind.encourage, message: l.joyNotDone);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final me = context.select((SessionCubit c) => c.state.me);
    final p = _plan;
    final repo = sl<WeeklyPlanRepository>();
    final guardian = me != null && me.isChild && me.canEdit && me.id == p.childId && p.active;
    final staff = me != null && me.isStaff && me.canEdit;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (guardian) ...[ExplainNote(text: l.planGuardianHint, icon: Icons.home_outlined), const SizedBox(height: 12)],
      if (me != null && me.isChild && !p.active) ...[ExplainNote(text: l.planReplacedNote), const SizedBox(height: 12)],
      if (staff) ...[ExplainNote(text: l.planRetestHint, icon: Icons.fact_check_outlined), const SizedBox(height: 12)],
      // Phase 8: the family sees the plan first and the follow-up numbers under it; staff keep the numbers on top.
      if (!(me?.isChild ?? false)) ...[PlanProgressCard(progress: p.progress), const SizedBox(height: 12)],
      if (_error != null) ...[FormErrorBar(message: _error), const SizedBox(height: 8)],
      WeeklyPlanCard(
        plan: p,
        busy: _busy,
        onHome: guardian ? (item, value) => _change(item, () => repo.markHome(p.id, item.id, value)) : null,
        onCheck: staff ? (item, value) => _change(item, () => repo.check(p.id, item.id, value)) : null,
      ),
      // Phase 9: AI-written language games (staff review and approve; the family plays approved ones).
      if (p.active) PlanGamesCard(key: ValueKey('games-${p.id}'), plan: p),
      if (me?.isChild ?? false) ...[const SizedBox(height: 12), PlanProgressCard(progress: p.progress)],
    ]);
  }
}

/// Feature 4: how the week went (guardian's marks) and the re-test (specialist), in two small blocks.
class PlanProgressCard extends StatelessWidget {
  const PlanProgressCard({super.key, required this.progress});

  final PlanProgress progress;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    Widget block(String title, IconData icon, List<(String, int)> rows) => Expanded(
          child: Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(icon, size: 18, color: t.colorScheme.primary),
                  const SizedBox(width: 6),
                  Expanded(child: Text(title, style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
                ]),
                const SizedBox(height: 6),
                for (final r in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(children: [
                      Expanded(child: Text(r.$1, style: t.textTheme.bodyMedium)),
                      Text('${r.$2}', style: t.textTheme.titleSmall),
                    ]),
                  ),
              ]),
            ),
          ),
        );
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        block(l.atHomeThisWeek, Icons.home_outlined, [(l.homeDoneLabel, progress.homeDone), (l.homeNotDoneLabel, progress.homeNotDone), (l.homeOpenLabel, progress.homeOpen)]),
        const SizedBox(width: 12),
        block(l.retestTitle, Icons.fact_check_outlined, [(l.masteredLabel, progress.mastered), (l.notYetLabel, progress.notYet), (l.toCheckLabel, progress.toCheck)]),
      ]),
    );
  }
}

/// The plan as a card that can be copied, captured, downloaded, sent and printed.
/// With [onHome] the guardian marks each activity; with [onCheck] the specialist records the re-test.
class WeeklyPlanCard extends StatelessWidget {
  const WeeklyPlanCard({super.key, required this.plan, this.onHome, this.onCheck, this.busy = const {}});

  final WeeklyPlan plan;
  final void Function(PlanItem item, String? status)? onHome;
  final void Function(PlanItem item, String? result)? onCheck;
  final Set<String> busy;

  String _homeText(BuildContext context, PlanItem i) => switch (i.homeStatus) {
        'done' => context.l.homeDoneLabel,
        'not_done' => context.l.homeNotDoneLabel,
        _ => context.l.homeOpenLabel,
      };

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final week = plan.weekStart == null ? '' : formatDate(plan.weekStart);
    return ShareableCard(
      fileName: 'weekly-plan-${plan.id.substring(0, 8)}',
      shareText: [
        '${l.appName} · ${l.weeklyPlan}',
        plan.childName,
        '${l.weekOf}: $week',
        for (final d in plan.domains) ...[
          '',
          d.name(locale),
          for (final i in d.items) ...[
            '${i.itemNo}. ${i.textAr} (${_homeText(context, i)}${i.mastered ? ' · ${l.masteredLabel}' : ''})',
            if ((i.explanation ?? '').isNotEmpty) '   ${l.howToPractise}: ${i.explanation}',
          ],
        ],
        if ((plan.notes ?? '').isNotEmpty) ...['', '${l.planNotes}: ${plan.notes}'],
      ].join('\n'),
      child: SectionCard(
        title: plan.childName,
        icon: Icons.event_note_outlined,
        trailing: Chip(label: Text(plan.active ? l.planActive : l.planArchived)),
        children: [
          InfoRow(label: l.weekOf, value: week, icon: Icons.date_range_outlined),
          InfoRow(label: l.preparedBy, value: plan.createdByName, icon: Icons.medical_services_outlined),
          InfoRow(label: l.planActivities, value: '${plan.total}', icon: Icons.checklist),
          for (final d in plan.domains) ...[
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 4),
              child: Text('${d.name(locale)} (${d.items.length})', style: t.textTheme.titleSmall?.copyWith(color: t.colorScheme.primary, fontWeight: FontWeight.w700)),
            ),
            for (final i in d.items) _PlanItemRow(item: i, busy: busy.contains(i.id), onHome: onHome, onCheck: onCheck),
          ],
          if ((plan.notes ?? '').isNotEmpty) ...[const SizedBox(height: 12), ExplainNote(text: plan.notes!, icon: Icons.sticky_note_2_outlined)],
        ],
      ),
    );
  }
}

class _PlanItemRow extends StatelessWidget {
  const _PlanItemRow({required this.item, required this.busy, this.onHome, this.onCheck});

  final PlanItem item;
  final bool busy;
  final void Function(PlanItem item, String? status)? onHome;
  final void Function(PlanItem item, String? result)? onCheck;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final s = t.colorScheme;
    final highlight = onCheck != null && item.toCheck;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: highlight ? s.primary : s.outlineVariant, width: highlight ? 2 : 1),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CircleAvatar(
          radius: 14,
          backgroundColor: item.mastered ? s.primary : s.primaryContainer,
          child: item.mastered
              ? Icon(Icons.check, size: 16, color: s.onPrimary)
              : Text('${item.itemNo}', style: TextStyle(fontSize: 11, color: s.onPrimaryContainer)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.textAr, style: t.textTheme.bodyLarge),
            // Phase 8: every activity sent home carries how to practise it.
            if ((item.explanation ?? '').isNotEmpty)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: s.secondaryContainer.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(10)),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(Icons.lightbulb_outline, size: 18, color: s.onSecondaryContainer),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text.rich(TextSpan(children: [
                      TextSpan(text: '${l.howToPractise}: ', style: const TextStyle(fontWeight: FontWeight.w600)),
                      TextSpan(text: item.explanation),
                    ]), style: t.textTheme.bodyMedium?.copyWith(color: s.onSecondaryContainer)),
                  ),
                ]),
              ),
            // Phase 9b: the full step-by-step guide, opened on demand under the activity.
            if (item.guide != null)
              Theme(
                data: t.copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: const EdgeInsets.only(bottom: 8),
                  leading: Icon(Icons.menu_book_outlined, color: s.primary),
                  title: Text(l.guideHowTo, style: t.textTheme.titleSmall?.copyWith(color: s.primary, fontWeight: FontWeight.w700)),
                  children: [GuideView(guide: item.guide!, dense: true)],
                ),
              ),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              HomeStatusBadge(status: item.homeStatus),
              if (item.mastered) const MasteredBadge(),
              if (!item.mastered && item.checkResult == 'not_yet')
                StatusPill(icon: Icons.replay, label: l.notYetLabel, background: s.tertiaryContainer, foreground: s.onTertiaryContainer),
              if (highlight) StatusPill(icon: Icons.priority_high, label: l.toCheckLabel, background: s.primaryContainer, foreground: s.onPrimaryContainer),
            ]),
            if (busy)
              const Padding(padding: EdgeInsets.only(top: 10), child: SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2)))
            else if (onHome != null) ...[
              const SizedBox(height: 8),
              _Choice(
                selected: item.homeStatus,
                options: [('done', Icons.check, l.homeDoneAction), ('not_done', Icons.close, l.homeNotDoneAction)],
                onChanged: (v) => onHome!(item, v),
              ),
            ] else if (onCheck != null) ...[
              const SizedBox(height: 8),
              _Choice(
                selected: item.checkResult,
                options: [('mastered', Icons.verified_outlined, l.masteredAction), ('not_yet', Icons.replay, l.notYetAction)],
                onChanged: (v) => onCheck!(item, v),
              ),
            ],
          ]),
        ),
      ]),
    );
  }
}

/// Two exclusive choices with 48 px targets; tapping the chosen one again clears it.
class _Choice extends StatelessWidget {
  const _Choice({required this.selected, required this.options, required this.onChanged});

  final String? selected;
  final List<(String, IconData, String)> options;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<String>(
      segments: [for (final o in options) ButtonSegment<String>(value: o.$1, icon: Icon(o.$2), label: Text(o.$3))],
      selected: {if (selected != null) selected!},
      emptySelectionAllowed: true,
      showSelectedIcon: false,
      style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(0, 48)), tapTargetSize: MaterialTapTargetSize.padded),
      onSelectionChanged: (v) => onChanged(v.isEmpty ? null : v.first),
    );
  }
}

/// On the child's page (staff) and the child's home (guardian): the active plan, then the older ones.
class WeeklyPlansCard extends StatefulWidget {
  const WeeklyPlansCard({super.key, required this.childId, this.guardianView = false});

  final String childId;
  final bool guardianView;

  @override
  State<WeeklyPlansCard> createState() => WeeklyPlansCardState();
}

class WeeklyPlansCardState extends State<WeeklyPlansCard> {
  late final LoadCubit<List<WeeklyPlan>> _cubit = LoadCubit(() => sl<WeeklyPlanRepository>().forChild(widget.childId));

  Future<void> reload() => _cubit.reload(quiet: true);

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LoadCubit<List<WeeklyPlan>>, LoadState<List<WeeklyPlan>>>(
      bloc: _cubit,
      builder: (context, state) => switch (state) {
        Loading() => const Card(child: Padding(padding: EdgeInsets.all(24), child: LoadingView())),
        LoadFailed(:final failure) => ErrorView(failure: failure, onRetry: _cubit.reload),
        Loaded(:final data) => _content(context, data),
      },
    );
  }

  Widget _content(BuildContext context, List<WeeklyPlan> plans) {
    final active = plans.where((p) => p.active).firstOrNull;
    final older = plans.where((p) => !p.active).toList();
    if (widget.guardianView) {
      return active == null
          ? Card(child: EmptyView(icon: Icons.event_note_outlined, title: context.l.noPlanTitle, message: context.l.noPlanGuardian))
          : WeeklyPlanFollowUp(key: ValueKey(active.id), plan: active);
    }
    return SectionCard(
      title: context.l.weeklyPlans,
      icon: Icons.event_note_outlined,
      children: [
        if (plans.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(context.l.noPlanStaff, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
        for (final p in [if (active != null) active, ...older])
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(p.active ? Icons.event_available_outlined : Icons.history, color: p.active ? Theme.of(context).colorScheme.primary : null),
            title: Text('${context.l.weekOf} ${p.weekStart == null ? '' : formatDate(p.weekStart)}'),
            subtitle: Text(
              '${p.active ? context.l.planActive : context.l.planArchived} · ${context.l.planItemsCount(p.total)}'
              '${p.progress.toCheck > 0 ? ' · ${context.l.toCheckCount(p.progress.toCheck)}' : ''}'
              '${p.progress.mastered > 0 ? ' · ${context.l.masteredCount(p.progress.mastered)}' : ''}',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => WeeklyPlanPage(plan: p)));
              if (mounted) reload();
            },
          ),
      ],
    );
  }
}

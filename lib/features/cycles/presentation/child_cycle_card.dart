import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/locator.dart';
import '../../../core/errors/error_text.dart';
import '../../../core/state/load_cubit.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/dashboard_widgets.dart';
import '../../../core/widgets/info_rows.dart';
import '../../../core/widgets/states.dart';
import '../../../l10n/app_localizations.dart';
import '../../weekly_plan/presentation/plan_badges.dart';
import '../data/cycles_repository.dart';
import 'session_widgets.dart';

/// Why a new assessment cannot start now, in words.
String startLockText(AppLocalizations l, StartLock lock, {int minMonths = 2, int maxMonths = 36}) => switch (lock.code) {
      'ASSESSMENT_NOT_DUE' => l.assessmentNotDueBody(formatDate(lock.dueOn), lock.daysLeft ?? 0),
      'CHILD_TOO_YOUNG' => l.childTooYoung(minMonths),
      'CHILD_TOO_OLD' => l.childTooOld(maxMonths),
      _ => '',
    };

/// Feature 5 on the child's page (staff) and the child's home (guardian): the two-month cycle (week n of 8,
/// the next assessment), the weekly sessions, and the progress across assessments.
class ChildCycleCard extends StatefulWidget {
  const ChildCycleCard({super.key, required this.childId, this.guardianView = false, this.editable = false});

  final String childId;
  final bool guardianView;

  /// Staff who may record sessions.
  final bool editable;

  @override
  State<ChildCycleCard> createState() => ChildCycleCardState();
}

class ChildCycleCardState extends State<ChildCycleCard> {
  late final LoadCubit<ChildCycle> _cubit = LoadCubit(() => sl<CyclesRepository>().childCycle(widget.childId));
  bool _allSessions = false;
  bool _generating = false;

  Future<void> reload() => _cubit.reload(quiet: true);

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _generate(String assessmentId) async {
    final l = context.l;
    setState(() => _generating = true);
    final res = await sl<CyclesRepository>().generate(assessmentId);
    if (!mounted) return;
    setState(() => _generating = false);
    res.fold((f) => showMessage(context, errorText(l, f)), (_) => reload());
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LoadCubit<ChildCycle>, LoadState<ChildCycle>>(
      bloc: _cubit,
      builder: (context, state) => switch (state) {
        Loading() => const Card(child: Padding(padding: EdgeInsets.all(24), child: LoadingView())),
        LoadFailed(:final failure) => Card(child: ErrorView(failure: failure, onRetry: _cubit.reload)),
        Loaded(data: final c) => widget.guardianView ? _guardian(context, c) : _staff(context, c),
      },
    );
  }

  Widget _statusPill(BuildContext context, CurrentCycle cur) {
    final l = context.l;
    final s = Theme.of(context).colorScheme;
    return switch (cur.status) {
      'overdue' => StatusPill(icon: Icons.warning_amber_outlined, label: l.cycleOverdue, background: s.errorContainer, foreground: s.onErrorContainer),
      'due' => StatusPill(icon: Icons.event_available_outlined, label: l.cycleDue, background: s.tertiaryContainer, foreground: s.onTertiaryContainer),
      _ => StatusPill(icon: Icons.autorenew, label: l.cycleRunning, background: s.secondaryContainer, foreground: s.onSecondaryContainer),
    };
  }

  Widget _weekBar(BuildContext context, CurrentCycle cur) {
    final l = context.l;
    final t = Theme.of(context);
    final week = cur.week.clamp(1, cur.weeks);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text(l.cycleWeekOf(week, cur.weeks), style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
        _statusPill(context, cur),
      ]),
      const SizedBox(height: 8),
      // One segment per week of the cycle.
      Row(children: [
        for (var i = 1; i <= cur.weeks; i++)
          Expanded(
            child: Container(
              height: 8,
              margin: const EdgeInsetsDirectional.only(end: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                color: i < week
                    ? t.colorScheme.primary
                    : i == week
                        ? t.colorScheme.primary.withValues(alpha: 0.55)
                        : t.colorScheme.surfaceContainerHighest,
              ),
            ),
          ),
      ]),
    ]);
  }

  Widget _progress(BuildContext context, ChildCycle c) {
    final l = context.l;
    final t = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final last = c.history.last;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (c.history.length > 1) ...[
        Text(l.progressAcrossAssessments, style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        TrendBars(
          height: 120,
          labels: [for (final h in c.history) l.cycleShort(h.cycleNo)],
          series: [
            (l.canDoCount, t.colorScheme.primary, [for (final h in c.history) h.passed]),
            (l.masteredLabel, t.colorScheme.tertiary, [for (final h in c.history) h.mastered]),
          ],
        ),
        const SizedBox(height: 12),
      ],
      Text(l.domainsInLastAssessment, style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
      ShareBars(items: [
        for (final d in last.domains)
          (d.name(locale), d.share, '${d.passed + d.mastered}/${d.total}'),
      ]),
    ]);
  }

  Widget _staff(BuildContext context, ChildCycle c) {
    final l = context.l;
    final t = Theme.of(context);
    final cur = c.current;
    final lock = c.lock;
    final sessions = cur?.sessions ?? const <TherapySession>[];
    final shown = _allSessions ? sessions : sessions.where((s) => s.scheduled || s.toRecord).take(3).toList();
    return SectionCard(
      title: cur == null ? l.cycleTitle : l.cycleNumber(cur.cycleNo),
      icon: Icons.autorenew,
      children: [
        InfoRow(label: l.childAge, value: formatAge(l, c.ageMonths), icon: Icons.cake_outlined),
        if (cur == null && c.history.isEmpty) ...[
          const SizedBox(height: 4),
          ExplainNote(text: c.inProgressId != null ? l.firstAssessmentRunning : l.firstAssessmentNeeded(c.cycleWeeks), icon: Icons.assignment_outlined),
        ],
        if (cur != null) ...[
          const SizedBox(height: 8),
          _weekBar(context, cur),
          const SizedBox(height: 10),
          InfoRow(label: l.cycleStarted, value: formatDate(cur.startedOn), icon: Icons.flag_outlined),
          InfoRow(
            label: l.nextAssessmentOn,
            value: cur.daysLeft >= 0 ? '${formatDate(cur.dueOn)} · ${l.inDays(cur.daysLeft)}' : '${formatDate(cur.dueOn)} · ${l.daysLate(-cur.daysLeft)}',
            icon: Icons.event_outlined,
          ),
          InfoRow(
            label: l.attendance,
            value: cur.attendance == null ? l.noSessionsYet : '${cur.attendance}% · ${l.doneMissed(cur.done, cur.missed)}',
            icon: Icons.how_to_reg_outlined,
          ),
        ],
        if (lock != null && !lock.canStart && c.inProgressId == null) ...[
          const SizedBox(height: 8),
          ExplainNote(text: startLockText(l, lock, minMonths: c.minMonths, maxMonths: c.maxMonths), icon: Icons.lock_clock_outlined),
        ],
        if (cur != null) ...[
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: Text(l.weeklySessions, style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
            if (sessions.length > shown.length || _allSessions)
              TextButton(onPressed: () => setState(() => _allSessions = !_allSessions), child: Text(_allSessions ? l.showLess : l.showAll(sessions.length))),
          ]),
          const SizedBox(height: 4),
          if (sessions.isEmpty)
            widget.editable
                ? OutlinedButton.icon(
                    onPressed: _generating ? null : () => _generate(cur.assessmentId),
                    icon: _generating ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.event_repeat_outlined),
                    label: Text(l.generateSessions),
                  )
                : Text(l.noSessionsYet, style: t.textTheme.bodySmall)
          else if (shown.isEmpty)
            Text(l.allSessionsRecorded, style: t.textTheme.bodySmall)
          else
            for (final s in shown) SessionTile(session: s, showChild: false, showDay: true, editable: widget.editable, onChanged: (_) => reload()),
        ],
        if (c.history.isNotEmpty) ...[const SizedBox(height: 12), _progress(context, c)],
      ],
    );
  }

  Widget _guardian(BuildContext context, ChildCycle c) {
    final l = context.l;
    final cur = c.current;
    if (cur == null) {
      return Card(child: EmptyView(icon: Icons.event_note_outlined, title: l.cycleTitle, message: l.guardianNoCycle));
    }
    final next = cur.next;
    return SectionCard(title: l.cycleNumber(cur.cycleNo), icon: Icons.autorenew, children: [
      _weekBar(context, cur),
      const SizedBox(height: 10),
      InfoRow(
        label: l.nextSession,
        value: next == null ? l.noUpcomingSession : '${formatDay(context, next.scheduledAt)} · ${formatTime(next.scheduledAt)}',
        icon: Icons.event_outlined,
      ),
      InfoRow(label: l.nextAssessmentOn, value: formatDate(cur.dueOn), icon: Icons.assignment_outlined),
      if (c.history.isNotEmpty) ...[const SizedBox(height: 12), _progress(context, c)],
    ]);
  }
}

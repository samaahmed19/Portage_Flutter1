import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/locator.dart';
import '../../../core/errors/error_text.dart';
import '../../../core/session/session_cubit.dart';
import '../../../core/share/share_actions.dart';
import '../../../core/state/load_cubit.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/celebration.dart';
import '../../../core/widgets/info_rows.dart';
import '../../../core/widgets/states.dart';
import '../data/assessment_repository.dart';
import 'domain_assessment_page.dart';

/// One assessment: the five domains with their progress. Each domain is assessed on its own and
/// stops after 10 failures in a row. When every domain is done, the specialist finishes the
/// assessment (it is then locked) and sees the activities the child could not do.
class AssessmentOverviewPage extends StatefulWidget {
  const AssessmentOverviewPage({super.key, required this.assessmentId});

  final String assessmentId;

  @override
  State<AssessmentOverviewPage> createState() => _AssessmentOverviewPageState();
}

class _AssessmentOverviewPageState extends State<AssessmentOverviewPage> {
  late final LoadCubit<Assessment> _cubit = LoadCubit(() => sl<AssessmentRepository>().get(widget.assessmentId));
  bool _busy = false;

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _openDomain(Assessment a, DomainProgress d) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DomainAssessmentPage(assessment: a, domain: d)));
    _cubit.reload(quiet: true);
  }

  Future<void> _finish() async {
    final l = context.l;
    if (!await confirmDialog(context, title: l.finishAssessment, message: l.finishAssessmentConfirm)) return;
    setState(() => _busy = true);
    final res = await sl<AssessmentRepository>().finish(widget.assessmentId);
    if (!mounted) return;
    setState(() => _busy = false);
    res.fold((f) => showMessage(context, errorText(l, f)), (a) {
      _cubit.set(a);
      celebrate(context, key: 'assessment-${a.id}');
    });
  }

  Future<void> _cancel() async {
    final l = context.l;
    if (!await confirmDialog(context, title: l.cancelAssessment, message: l.cancelAssessmentConfirm, confirm: l.cancelAssessment, danger: true)) return;
    final res = await sl<AssessmentRepository>().cancel(widget.assessmentId);
    if (!mounted) return;
    res.fold((f) => showMessage(context, errorText(l, f)), (_) => Navigator.of(context).pop());
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final canEdit = context.select((SessionCubit c) => c.state.me?.canEdit ?? false);
    return Scaffold(
      appBar: AppBar(title: Text(l.assessment)),
      body: BlocBuilder<LoadCubit<Assessment>, LoadState<Assessment>>(
        bloc: _cubit,
        builder: (context, state) => switch (state) {
          Loading() => const LoadingView(),
          LoadFailed(:final failure) => ErrorView(failure: failure, onRetry: _cubit.reload),
          Loaded(data: final a) => RefreshIndicator(
              onRefresh: () => _cubit.reload(quiet: true),
              child: ListView(padding: const EdgeInsets.all(16), children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 820),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      _Header(a: a),
                      const SizedBox(height: 12),
                      if (a.open) ...[ExplainNote(text: l.assessmentRuleNote(a.stopAfter)), const SizedBox(height: 12)],
                      LayoutBuilder(builder: (context, c) {
                        final cols = c.maxWidth >= 720 ? 2 : 1;
                        return Wrap(spacing: 12, runSpacing: 12, children: [
                          for (final d in a.domains)
                            SizedBox(
                              width: cols == 1 ? c.maxWidth : (c.maxWidth - 12) / 2,
                              child: _DomainCard(d: d, onTap: d.totalItems == 0 ? null : () => _openDomain(a, d)),
                            ),
                        ]);
                      }),
                      const SizedBox(height: 16),
                      if (a.open && canEdit) ...[
                        FilledButton.icon(
                          onPressed: a.readyToFinish && !_busy ? _finish : null,
                          icon: const Icon(Icons.task_alt),
                          label: Text(a.readyToFinish ? l.finishAssessment : l.finishAssessmentWhenDone),
                        ),
                        const SizedBox(height: 8),
                        TextButton.icon(onPressed: _cancel, icon: const Icon(Icons.delete_outline), label: Text(l.cancelAssessment)),
                      ],
                      if (!a.open) _ErrorsSummary(a: a),
                    ]),
                  ),
                ),
              ]),
            ),
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.a});

  final Assessment a;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final status = switch (a.status) {
      'completed' => l.statusCompleted,
      'cancelled' => l.statusCancelled,
      _ => l.statusInProgress,
    };
    return SectionCard(
      title: a.childName,
      icon: Icons.child_care_outlined,
      trailing: Chip(label: Text(status)),
      children: [
        InfoRow(label: l.ageAtAssessment, value: formatAge(l, a.childAgeMonths), icon: Icons.cake_outlined),
        InfoRow(label: l.startedOn, value: '${formatDateTime(l, a.startedAt)} · ${a.startedByName}', icon: Icons.event_outlined),
        if (a.completedAt != null) InfoRow(label: l.completedOn, value: formatDateTime(l, a.completedAt), icon: Icons.task_alt),
        const SizedBox(height: 8),
        LinearProgressIndicator(value: a.items == 0 ? 0 : a.answered / a.items, minHeight: 6, borderRadius: BorderRadius.circular(6)),
        const SizedBox(height: 6),
        Text(l.assessmentTotals(a.answered, a.items, a.passed, a.failed), style: t.textTheme.bodySmall),
      ],
    );
  }
}

class _DomainCard extends StatelessWidget {
  const _DomainCard({required this.d, required this.onTap});

  final DomainProgress d;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final (label, color, icon) = switch (d.status) {
      'stopped' => (l.domainStopped, t.colorScheme.error, Icons.pan_tool_outlined),
      'completed' => (l.domainCompleted, t.colorScheme.primary, Icons.check_circle_outline),
      'in_progress' => (l.domainInProgress, t.colorScheme.secondary, Icons.play_circle_outline),
      _ => (l.domainPending, t.colorScheme.outline, Icons.radio_button_unchecked),
    };
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(icon, color: color),
              const SizedBox(width: 8),
              Expanded(child: Text(d.name(locale), style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600))),
              Text(label, style: t.textTheme.labelMedium?.copyWith(color: color)),
            ]),
            const SizedBox(height: 10),
            LinearProgressIndicator(
              value: d.totalItems == 0 ? 1 : d.answered / d.totalItems,
              minHeight: 6,
              borderRadius: BorderRadius.circular(6),
            ),
            const SizedBox(height: 8),
            Text(
              d.totalItems == 0
                  ? l.domainNoActivitiesForAge
                  : l.domainCounts(d.answered, d.totalItems, d.passed, d.failed),
              style: t.textTheme.bodySmall,
            ),
            if (d.status == 'in_progress' && d.consecutiveFails > 0)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(l.consecutiveFails(d.consecutiveFails, d.stopAfter), style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.error)),
              ),
            if (d.status == 'stopped' && d.stoppedAtPosition != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(l.stoppedAt(d.stoppedAtPosition!), style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.error)),
              ),
          ]),
        ),
      ),
    );
  }
}

/// After finishing: the activities the child could not do, ready to share or print.
/// (The full errors report and the home plan are FEATURE 3.)
class _ErrorsSummary extends StatefulWidget {
  const _ErrorsSummary({required this.a});

  final Assessment a;

  @override
  State<_ErrorsSummary> createState() => _ErrorsSummaryState();
}

class _ErrorsSummaryState extends State<_ErrorsSummary> {
  late final LoadCubit<List<ErrorsGroup>> _cubit = LoadCubit(() => sl<AssessmentRepository>().errors(widget.a.id));

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final locale = Localizations.localeOf(context).languageCode;
    return BlocBuilder<LoadCubit<List<ErrorsGroup>>, LoadState<List<ErrorsGroup>>>(
      bloc: _cubit,
      builder: (context, state) => switch (state) {
        Loading() => const LoadingView(),
        LoadFailed(:final failure) => ErrorView(failure: failure, onRetry: _cubit.reload),
        Loaded(:final data) => ShareableCard(
            fileName: 'assessment-errors-${widget.a.id.substring(0, 8)}',
            shareText: [
              '${l.appName} · ${l.couldNotDo}',
              widget.a.childName,
              for (final g in data) ...['', g.nameAr, for (final i in g.items) '${i.itemNo}. ${i.text}'],
            ].join('\n'),
            child: SectionCard(
              title: l.couldNotDo,
              icon: Icons.assignment_late_outlined,
              children: [
                if (data.isEmpty) Text(l.noErrors),
                for (final g in data) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 4),
                    child: Text('${locale == 'ar' ? g.nameAr : g.nameEn} (${g.items.length})',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.primary)),
                  ),
                  for (final i in g.items)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        SizedBox(width: 36, child: Text('${i.itemNo}.', textAlign: TextAlign.end)),
                        const SizedBox(width: 8),
                        Expanded(child: Text(i.text)),
                      ]),
                    ),
                ],
                const SizedBox(height: 8),
                ExplainNote(text: l.errorsReportComing),
              ],
            ),
          ),
      },
    );
  }
}

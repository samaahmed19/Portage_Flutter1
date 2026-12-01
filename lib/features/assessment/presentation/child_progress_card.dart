import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/locator.dart';
import '../../../core/state/load_cubit.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/info_rows.dart';
import '../../../core/widgets/states.dart';
import '../data/assessment_repository.dart';
import 'errors_report_page.dart';

/// Phase 8 (child profile, staff): the latest errors report, then training progress by domain: skills
/// acquired (they leave the active list but stay here), activities that still need practice, and the
/// family's home marks on the current plan.
class ChildProgressCard extends StatefulWidget {
  const ChildProgressCard({super.key, required this.childId, this.onChanged});

  final String childId;

  /// Called after the errors report closes (a plan may have been made).
  final VoidCallback? onChanged;

  @override
  State<ChildProgressCard> createState() => ChildProgressCardState();
}

class ChildProgressCardState extends State<ChildProgressCard> {
  late final LoadCubit<ChildProgress> _cubit = LoadCubit(() => sl<AssessmentRepository>().progress(widget.childId));

  Future<void> reload() => _cubit.reload(quiet: true);

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _openReport(String id) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ErrorsReportPage(assessmentId: id)));
    reload();
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LoadCubit<ChildProgress>, LoadState<ChildProgress>>(
      bloc: _cubit,
      builder: (context, state) => switch (state) {
        Loading() => const Card(child: Padding(padding: EdgeInsets.all(24), child: LoadingView())),
        LoadFailed(:final failure) => Card(child: ErrorView(failure: failure, onRetry: _cubit.reload)),
        Loaded(data: final p) => _content(context, p),
      },
    );
  }

  Widget _content(BuildContext context, ChildProgress p) {
    final l = context.l;
    final t = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final latest = p.latestAssessmentId;
    return SectionCard(title: l.progressByDomain, icon: Icons.insights_outlined, children: [
      if (latest == null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(l.progressNoAssessment, style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
        )
      else ...[
        Row(children: [
          Expanded(child: Text(l.dashLastAssessment(formatDate(p.latestAssessmentAt)), style: t.textTheme.bodyMedium)),
          FilledButton.tonalIcon(onPressed: () => _openReport(latest), icon: const Icon(Icons.fact_check_outlined), label: Text(l.errorsReport)),
        ]),
        const SizedBox(height: 8),
        for (final d in p.domains) _domain(context, d, locale),
      ],
    ]);
  }

  Widget _domain(BuildContext context, DomainProgressSummary d, String locale) {
    final l = context.l;
    final t = Theme.of(context);
    final h = d.home;
    final open = d.needsPractice.length;
    final acquired = d.acquired.length;
    final total = d.passed + d.failed;
    final share = total == 0 ? 0.0 : ((d.passed + acquired).clamp(0, total) / total).toDouble();
    return Theme(
      data: t.copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsetsDirectional.only(start: 8, bottom: 8),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        title: Text(d.name(locale), style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: 4),
          ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: share, minHeight: 6)),
          const SizedBox(height: 4),
          Text(
            [
              l.progressAcquired(acquired),
              l.progressNeedsPractice(open),
              if (h != null) l.progressHome(h.done, h.total),
            ].join(l.listSeparator),
            style: t.textTheme.bodySmall,
          ),
        ]),
        children: [
          if (open > 0) ...[
            Text(l.progressNeedsPracticeTitle, style: t.textTheme.labelLarge?.copyWith(color: t.colorScheme.tertiary)),
            for (final i in d.needsPractice) _item(context, i, Icons.radio_button_unchecked, t.colorScheme.tertiary),
          ],
          if (acquired > 0) ...[
            const SizedBox(height: 6),
            Text(l.progressAcquiredTitle, style: t.textTheme.labelLarge?.copyWith(color: t.colorScheme.primary)),
            for (final i in d.acquired) _item(context, i, Icons.verified_outlined, t.colorScheme.primary),
          ],
          if (open == 0 && acquired == 0) Text(l.progressNothingOpen, style: t.textTheme.bodySmall),
        ],
      ),
    );
  }

  Widget _item(BuildContext context, ProgressItem i, IconData icon, Color color) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(child: Text('${i.itemNo}. ${i.textAr}', style: t.textTheme.bodyMedium)),
        if (i.acquiredAt != null) Text(formatDate(i.acquiredAt), style: t.textTheme.bodySmall),
      ]),
    );
  }
}

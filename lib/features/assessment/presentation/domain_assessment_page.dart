import 'package:flutter/material.dart';

import '../../../core/di/locator.dart';
import '../../../core/errors/error_text.dart';
import '../../../core/session/session_cubit.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/states.dart';
import '../../catalog/presentation/catalog_labels.dart';
import '../../weekly_plan/presentation/plan_badges.dart';
import '../data/assessment_repository.dart';
import 'errors_report_page.dart';

/// The assessment table of ONE domain: activities in order (from two months up to the child's age),
/// "can do" / "cannot do" for each. The next activity is highlighted; earlier answers can be
/// corrected; the last answer can be undone. 10 failures in a row stop the domain and close the page.
class DomainAssessmentPage extends StatefulWidget {
  const DomainAssessmentPage({super.key, required this.assessment, required this.domain});

  final Assessment assessment;
  final DomainProgress domain;

  @override
  State<DomainAssessmentPage> createState() => _DomainAssessmentPageState();
}

class _DomainAssessmentPageState extends State<DomainAssessmentPage> {
  final _repo = sl<AssessmentRepository>();
  final _scroll = ScrollController();
  final _keys = <String, GlobalKey>{};
  late DomainProgress _domain = widget.domain;
  List<AssessmentItem>? _items;
  String? _error;
  String? _savingId;

  bool get _editable => widget.assessment.open && (sl<SessionCubit>().state.me?.canEdit ?? false);

  @override
  void initState() {
    super.initState();
    _load(scrollToNext: true);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool scrollToNext = false}) async {
    final res = await _repo.items(widget.assessment.id, widget.domain.domainId);
    if (!mounted) return;
    res.fold((f) => setState(() => _error = errorText(context.l, f)), (items) {
      setState(() {
        _items = items;
        _error = null;
      });
      if (scrollToNext) WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToNext());
    });
  }

  void _scrollToNext() {
    final next = _items?.where((i) => i.isNext).firstOrNull;
    final ctx = next == null ? null : _keys[next.id]?.currentContext;
    if (ctx != null) Scrollable.ensureVisible(ctx, alignment: 0.3, duration: const Duration(milliseconds: 300));
  }

  Future<void> _answer(AssessmentItem item, String? result) async {
    if (_savingId != null) return;
    final l = context.l;
    setState(() => _savingId = item.id);
    final res = await _repo.answer(widget.assessment.id, item.id, result);
    if (!mounted) return;
    setState(() => _savingId = null);
    await res.fold((f) async => showMessage(context, errorText(l, f)), (out) async {
      _domain = out.domain;
      if (out.justStopped || out.justCompleted) {
        await _domainDone(out);
        return;
      }
      await _load(scrollToNext: true);
    });
  }

  /// Phase 8: the specialist judges the child already succeeds at the age stage being tested here. Its open
  /// items become passes marked "skipped"; the guide's order is kept (only the current stage can be skipped).
  Future<void> _skipStage(AssessmentItem next) async {
    final l = context.l;
    final stage = [ageRangeText(l, next.ageFromMonths, next.ageToMonths), if ((next.ageLabel ?? '').isNotEmpty) '(${next.ageLabel})'].join(' ');
    if (!await confirmDialog(context, title: l.skipStage, message: l.skipStageConfirm(stage), confirm: l.skipStage)) return;
    setState(() => _savingId = next.id);
    final res = await _repo.skipStage(widget.assessment.id, _domain.domainId);
    if (!mounted) return;
    setState(() => _savingId = null);
    await res.fold((f) async => showMessage(context, errorText(l, f)), (out) async {
      showMessage(context, l.stageSkipped(out.skipped));
      final fresh = await _repo.get(widget.assessment.id);
      if (!mounted) return;
      final a = fresh.fold((_) => null, (v) => v);
      final d = a?.domains.where((x) => x.domainId == _domain.domainId).firstOrNull;
      if (d != null) _domain = d;
      if (out.justCompleted && a != null && d != null) {
        await _domainDone(AnswerOutcome(domain: d, justStopped: false, justCompleted: true, readyToFinish: a.readyToFinish));
        return;
      }
      await _load(scrollToNext: true);
    });
  }

  /// Feature 3 flow: a stopped (or completed) domain moves straight to the next domain; after the last one,
  /// the assessment is finished and the errors report opens.
  Future<void> _domainDone(AnswerOutcome out) async {
    final l = context.l;
    final fresh = await _repo.get(widget.assessment.id);
    if (!mounted) return;
    final a = fresh.fold((_) => null, (v) => v);
    final order = (a ?? widget.assessment).domains.where((d) => d.totalItems > 0).toList();
    final here = order.indexWhere((d) => d.domainId == _domain.domainId);
    bool open(DomainProgress d) => d.status == 'pending' || d.status == 'in_progress';
    final next = [...order.skip(here + 1), ...order.take(here < 0 ? 0 : here)].where(open).firstOrNull;
    final stopped = out.justStopped;
    final title = stopped ? l.domainStoppedTitle : l.domainCompletedTitle;
    final body = stopped ? l.domainStoppedBody(out.domain.stopAfter, out.domain.failed) : l.domainCompletedBody(out.domain.passed, out.domain.failed);
    final locale = Localizations.localeOf(context).languageCode;

    if (a != null && next != null) {
      final go = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          icon: Icon(stopped ? Icons.pan_tool_outlined : Icons.check_circle_outline),
          title: Text(title),
          content: Text('$body\n\n${l.nextDomainIs(next.name(locale))}'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.backToDomains)),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l.goToNextDomain)),
          ],
        ),
      );
      if (!mounted) return;
      if (go == true) {
        await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => DomainAssessmentPage(assessment: a, domain: next)));
      } else {
        Navigator.of(context).pop();
      }
      return;
    }

    // Every domain is done: finish and open the errors report.
    final finish = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.task_alt),
        title: Text(l.allDomainsDoneTitle),
        content: Text('$body\n\n${l.allDomainsDoneBody}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.backToDomains)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l.finishAndOpenReport)),
        ],
      ),
    );
    if (!mounted) return;
    if (finish != true) {
      Navigator.of(context).pop();
      return;
    }
    final done = await _repo.finish(widget.assessment.id);
    if (!mounted) return;
    done.fold((f) {
      showMessage(context, errorText(l, f));
      Navigator.of(context).pop();
    }, (_) {
      Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => ErrorsReportPage(assessmentId: widget.assessment.id)));
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final items = _items;
    final lastAnswered = items?.where((i) => i.result != null).lastOrNull;
    final run = _domain.consecutiveFails;

    return Scaffold(
      appBar: AppBar(title: Text(_domain.name(locale))),
      body: Column(children: [
        // Sticky progress + the consecutive-failure meter.
        Material(
          color: t.colorScheme.surfaceContainerLow,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(l.domainCounts(_domain.answered, _domain.totalItems, _domain.passed, _domain.failed), style: t.textTheme.bodyMedium),
              const SizedBox(height: 6),
              Row(children: [
                Text(l.inARow, style: t.textTheme.bodySmall),
                const SizedBox(width: 8),
                Expanded(
                  child: Row(children: [
                    for (var i = 0; i < _domain.stopAfter; i++)
                      Expanded(
                        child: Container(
                          height: 8,
                          margin: const EdgeInsets.symmetric(horizontal: 1.5),
                          decoration: BoxDecoration(
                            color: i < run ? t.colorScheme.error : t.colorScheme.outlineVariant,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                  ]),
                ),
                const SizedBox(width: 8),
                Text('$run/${_domain.stopAfter}', style: t.textTheme.labelMedium?.copyWith(color: run > 0 ? t.colorScheme.error : null)),
              ]),
            ]),
          ),
        ),
        if (_error != null) Padding(padding: const EdgeInsets.all(16), child: FormErrorBar(message: _error)),
        Expanded(
          child: items == null
              ? const LoadingView()
              : ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
                  itemCount: items.length,
                  itemBuilder: (_, i) {
                    final it = items[i];
                    final key = _keys.putIfAbsent(it.id, GlobalKey.new);
                    final showStage = i == 0 || items[i - 1].ageFromMonths != it.ageFromMonths;
                    // The stage holding the next item to test can be skipped as a whole.
                    final next = items.where((x) => x.isNext).firstOrNull;
                    final skippable = showStage && _editable && _savingId == null && next != null && next.ageFromMonths == it.ageFromMonths &&
                        next.ageToMonths == it.ageToMonths && next.ageLabel == it.ageLabel;
                    return Column(key: key, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (showStage)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
                          child: Row(children: [
                            Expanded(
                              child: Text(
                                [ageRangeText(l, it.ageFromMonths, it.ageToMonths), if ((it.ageLabel ?? '').isNotEmpty) '(${it.ageLabel})'].join(' '),
                                style: t.textTheme.titleSmall?.copyWith(color: t.colorScheme.primary),
                              ),
                            ),
                            if (skippable)
                              TextButton.icon(onPressed: () => _skipStage(next), icon: const Icon(Icons.fast_forward_outlined, size: 18), label: Text(l.skipStage)),
                          ]),
                        ),
                      _ItemRow(
                        item: it,
                        editable: _editable && !it.locked,
                        saving: _savingId == it.id,
                        canUndo: _editable && lastAnswered?.id == it.id && it.result != null,
                        onAnswer: (r) => _answer(it, r),
                      ),
                    ]);
                  },
                ),
        ),
      ]),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item, required this.editable, required this.saving, required this.canUndo, required this.onAnswer});

  final AssessmentItem item;
  final bool editable;
  final bool saving;
  final bool canUndo;
  final ValueChanged<String?> onAnswer;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final s = t.colorScheme;
    final pass = item.result == 'pass';
    final fail = item.result == 'fail';
    final dim = item.locked && item.result == null;
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: item.isNext ? s.primary : s.outlineVariant.withValues(alpha: 0.6), width: item.isNext ? 2 : 1),
      ),
      child: Opacity(
        opacity: dim ? 0.45 : 1,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
          child: Row(children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: fail ? s.errorContainer : (pass ? s.primaryContainer : s.surfaceContainerHighest),
              child: Text('${item.itemNo}', style: TextStyle(fontSize: 12, color: fail ? s.onErrorContainer : s.onSurface)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item.textAr, style: t.textTheme.bodyLarge),
                // Feature 4: failed here, confirmed as mastered later after the weekly plan.
                if (item.mastered) const Padding(padding: EdgeInsets.only(top: 4), child: MasteredBadge()),
                // Phase 8: how this answer came about, and the previous assessment's result for comparison.
                if (item.skipped || item.carried || (item.prevResult != null && !item.carried))
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Wrap(spacing: 6, runSpacing: 4, children: [
                      if (item.skipped) _Tag(icon: Icons.fast_forward_outlined, text: l.tagSkipped, color: s.secondary),
                      if (item.carried) _Tag(icon: Icons.history, text: l.tagCarried, color: s.primary),
                      if (item.prevResult != null && !item.carried)
                        _Tag(
                          icon: Icons.compare_arrows,
                          text: l.tagPrevious(switch (item.prevResult) {
                            'pass' => l.canDo,
                            'acquired' => l.prevAcquired,
                            _ => l.cannotDo,
                          }),
                          color: item.prevResult == 'fail' ? s.error : s.tertiary,
                        ),
                    ]),
                  ),
              ]),
            ),
            const SizedBox(width: 8),
            if (saving)
              const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2))
            else ...[
              _ResultButton(
                selected: pass,
                enabled: editable,
                icon: Icons.check,
                tooltip: l.canDo,
                color: s.primary,
                onTap: () => onAnswer('pass'),
              ),
              const SizedBox(width: 4),
              _ResultButton(
                selected: fail,
                enabled: editable,
                icon: Icons.close,
                tooltip: l.cannotDo,
                color: s.error,
                onTap: () => onAnswer('fail'),
              ),
              if (canUndo) IconButton(tooltip: l.undo, icon: const Icon(Icons.undo), onPressed: () => onAnswer(null)),
            ],
          ]),
        ),
      ),
    );
  }
}

class _ResultButton extends StatelessWidget {
  const _ResultButton({required this.selected, required this.enabled, required this.icon, required this.tooltip, required this.color, required this.onTap});

  final bool selected;
  final bool enabled;
  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        selected: selected,
        label: tooltip,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: enabled && !selected ? onTap : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? color : Colors.transparent,
              border: Border.all(color: enabled || selected ? color : Theme.of(context).disabledColor, width: 2),
            ),
            child: Icon(icon, size: 22, color: selected ? Theme.of(context).colorScheme.surface : (enabled ? color : Theme.of(context).disabledColor)),
          ),
        ),
      ),
    );
  }
}

/// A small label under an activity (skipped stage, carried over, last result).
class _Tag extends StatelessWidget {
  const _Tag({required this.icon, required this.text, required this.color});

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Flexible(child: Text(text, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color))),
      ]),
    );
  }
}

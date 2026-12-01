import 'package:flutter/material.dart';

import '../../../core/di/locator.dart';
import '../../../core/errors/error_text.dart';
import '../../../core/errors/failure.dart';
import '../../../core/session/session_cubit.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/states.dart';
import '../../weekly_plan/data/weekly_plan_repository.dart';
import '../../weekly_plan/presentation/plan_badges.dart';
import '../../weekly_plan/presentation/weekly_plan_page.dart';
import '../data/assessment_repository.dart';

/// Feature 3: the errors report. One section per assessed domain with the activities the child could not do.
/// The specialist opens a domain from the steps at the top, ticks the activities for this week's home plan,
/// moves to the next domain, and finally sends the selection to the weekly plan.
class ErrorsReportPage extends StatefulWidget {
  const ErrorsReportPage({super.key, required this.assessmentId});

  final String assessmentId;

  @override
  State<ErrorsReportPage> createState() => _ErrorsReportPageState();
}

class _ErrorsReportPageState extends State<ErrorsReportPage> {
  Assessment? _assessment;
  List<ErrorsGroup>? _groups;
  Failure? _failure;
  int _index = 0;
  final _selected = <String>{};

  /// Phase 8: explanations the specialist wrote for the family (item id → text); others use the book's note.
  final _explanations = <String, String>{};
  bool _suggestedApplied = false;
  bool _sending = false;
  String? _sendError;

  static const _max = 20;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failure = null);
    final repo = sl<AssessmentRepository>();
    final a = await repo.get(widget.assessmentId);
    final e = await repo.errors(widget.assessmentId);
    if (!mounted) return;
    setState(() {
      a.fold((f) => _failure = f, (v) => _assessment = v);
      e.fold((f) => _failure ??= f, (v) => _groups = v);
      // Start on the first domain that still has activities to train.
      final sections = _sections();
      final first = sections.indexWhere((s) => s.$2.any((i) => !i.mastered));
      _index = first < 0 ? 0 : first;
      // Phase 8: activities still open from the last plan are ticked for the next one (the specialist can untick).
      final canEdit = sl<SessionCubit>().state.me?.canEdit ?? false;
      if (!_suggestedApplied && canEdit && _assessment?.status == 'completed') {
        _suggestedApplied = true;
        for (final s in sections) {
          for (final i in s.$2) {
            if (i.suggested && !i.mastered && _selected.length < _max) _selected.add(i.id);
          }
        }
      }
    });
  }

  bool get _hasSuggested => _sections().any((s) => s.$2.any((i) => i.suggested && !i.mastered));

  Future<void> _editExplanation(ErrorItem it) async {
    final l = context.l;
    final c = TextEditingController(text: _explanations[it.id] ?? it.explanation ?? '');
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.explanationForFamily),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(it.text, style: Theme.of(ctx).textTheme.bodyMedium),
          const SizedBox(height: 12),
          TextField(controller: c, maxLines: 4, maxLength: 1000, decoration: InputDecoration(labelText: l.explanationForFamily, hintText: l.explanationHint)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: Text(l.save)),
        ],
      ),
    );
    c.dispose();
    if (v == null || !mounted) return;
    setState(() => _explanations[it.id] = v);
  }

  /// Every assessed domain (five sections), with its failed activities (possibly none).
  List<(DomainProgress, List<ErrorItem>)> _sections() {
    final a = _assessment, g = _groups;
    if (a == null || g == null) return const [];
    return [
      for (final d in a.domains.where((d) => d.totalItems > 0))
        (d, g.where((x) => x.domainId == d.domainId).firstOrNull?.items ?? const []),
    ];
  }

  int _selectedIn(List<ErrorItem> items) => items.where((i) => _selected.contains(i.id)).length;

  void _toggle(String id) {
    setState(() {
      _sendError = null;
      if (!_selected.remove(id)) {
        if (_selected.length >= _max) {
          _sendError = context.l.planTooMany(_max);
          return;
        }
        _selected.add(id);
      }
    });
  }

  Future<void> _send() async {
    final l = context.l;
    final sections = _sections();
    final domains = sections.where((s) => _selectedIn(s.$2) > 0).length;
    final notes = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.sendToPlanTitle),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(l.sendToPlanBody(_selected.length, domains)),
          const SizedBox(height: 12),
          TextField(controller: notes, maxLines: 3, maxLength: 500, decoration: InputDecoration(labelText: l.planNotes, hintText: l.planNotesHint)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l.sendToPlan)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _sending = true;
      _sendError = null;
    });
    // Keep the order of the report: by domain, then by the activity's place in the domain.
    final ordered = [for (final s in sections) for (final i in s.$2) if (_selected.contains(i.id)) i.id];
    final explanations = {for (final id in ordered) if ((_explanations[id] ?? '').isNotEmpty) id: _explanations[id]!};
    final res = await sl<WeeklyPlanRepository>().create(widget.assessmentId, ordered, notes: notes.text, explanations: explanations);
    if (!mounted) return;
    setState(() => _sending = false);
    res.fold(
      (f) => setState(() => _sendError = errorText(l, f)),
      (plan) => Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => WeeklyPlanPage(plan: plan, justCreated: true))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final canEdit = sl<SessionCubit>().state.me?.canEdit ?? false;
    final a = _assessment;
    final sections = _sections();
    final f = _failure;

    Widget body;
    if (f != null) {
      body = ErrorView(failure: f, onRetry: _load);
    } else if (a == null || _groups == null) {
      body = const LoadingView();
    } else if (sections.every((s) => s.$2.isEmpty)) {
      body = EmptyView(icon: Icons.emoji_events_outlined, title: l.noErrorsTitle, message: l.noErrors);
    } else {
      final cur = sections[_index.clamp(0, sections.length - 1)];
      final editable = canEdit && a.status == 'completed';
      // Feature 4: an activity mastered after a weekly plan stays in the report with a check, but cannot be chosen again.
      final open = cur.$2.where((i) => !i.mastered).toList();
      body = Column(children: [
        // Steps: the domains of the report.
        Material(
          color: t.colorScheme.surfaceContainerLow,
          child: SizedBox(
            height: 92,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              itemCount: sections.length,
              separatorBuilder: (_, __) => Center(child: Icon(Icons.chevron_right, color: t.colorScheme.outline, textDirection: Directionality.of(context))),
              itemBuilder: (_, i) {
                final s = sections[i];
                final chosen = _selectedIn(s.$2);
                final on = i == _index;
                final left = s.$2.where((x) => !x.mastered).length;
                final mastered = s.$2.length - left;
                return _DomainStep(
                  number: i + 1,
                  title: s.$1.name(locale),
                  subtitle: [
                    if (s.$2.isEmpty) l.noErrorsShort else l.errorsCount(left),
                    if (mastered > 0) l.masteredCount(mastered),
                  ].join(' · '),
                  chosen: chosen,
                  selected: on,
                  onTap: () => setState(() => _index = i),
                );
              },
            ),
          ),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (editable) ...[ExplainNote(text: l.errorsReportHint), const SizedBox(height: 12)],
                  if (editable && _hasSuggested) ...[ExplainNote(text: l.suggestedPreselected, icon: Icons.replay_outlined), const SizedBox(height: 12)],
                  if (canEdit && a.status != 'completed') ...[ExplainNote(text: l.finishBeforePlan, icon: Icons.info_outline), const SizedBox(height: 12)],
                  Row(children: [
                    Expanded(child: Text(cur.$1.name(locale), style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
                    if (editable && open.isNotEmpty)
                      TextButton(
                        onPressed: () => setState(() {
                          final all = open.every((i) => _selected.contains(i.id));
                          for (final i in open) {
                            if (all) {
                              _selected.remove(i.id);
                            } else if (_selected.length < _max) {
                              _selected.add(i.id);
                            }
                          }
                        }),
                        child: Text(open.every((i) => _selected.contains(i.id)) ? l.clearDomain : l.selectDomain),
                      ),
                  ]),
                  const SizedBox(height: 8),
                  if (cur.$2.isEmpty)
                    Card(child: EmptyView(icon: Icons.check_circle_outline, title: l.noErrorsShort, message: l.domainNoErrors))
                  else
                    for (final it in cur.$2)
                      Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: _selected.contains(it.id) ? t.colorScheme.primary : t.colorScheme.outlineVariant, width: _selected.contains(it.id) ? 2 : 1),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: editable && !it.mastered ? () => _toggle(it.id) : null,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 56),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                              child: Row(children: [
                                if (editable && !it.mastered)
                                  Checkbox(value: _selected.contains(it.id), onChanged: (_) => _toggle(it.id))
                                else
                                  const SizedBox(width: 8),
                                it.mastered
                                    ? CircleAvatar(radius: 16, backgroundColor: t.colorScheme.primary, child: Icon(Icons.check, size: 18, color: t.colorScheme.onPrimary))
                                    : CircleAvatar(radius: 16, backgroundColor: t.colorScheme.errorContainer, child: Text('${it.itemNo}', style: TextStyle(fontSize: 12, color: t.colorScheme.onErrorContainer))),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(it.text, style: t.textTheme.bodyLarge),
                                    if ((it.ageLabel ?? '').isNotEmpty) Text(it.ageLabel!, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                                    if (it.mastered) const Padding(padding: EdgeInsets.only(top: 4), child: MasteredBadge()),
                                    // Phase 8: the earlier result and "still open from the last plan".
                                    if (!it.mastered && (it.suggested || it.prevResult != null))
                                      Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Text(
                                          [
                                            if (it.suggested) l.fromLastPlan,
                                            if (it.prevResult == 'fail') l.tagPrevious(l.cannotDo),
                                            if (it.prevResult == 'pass') l.tagPrevious(l.canDo),
                                            if (it.prevResult == 'acquired') l.tagPrevious(l.prevAcquired),
                                          ].join(l.listSeparator),
                                          style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.tertiary),
                                        ),
                                      ),
                                    // The explanation the family will read with this activity.
                                    if (_selected.contains(it.id)) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        (_explanations[it.id] ?? it.explanation ?? '').isEmpty
                                            ? l.noExplanationYet
                                            : '${l.explanationForFamily}: ${_explanations[it.id] ?? it.explanation}',
                                        style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                                      ),
                                    ],
                                  ]),
                                ),
                                if (editable && _selected.contains(it.id))
                                  IconButton(tooltip: l.explanationForFamily, icon: const Icon(Icons.edit_note_outlined), onPressed: () => _editExplanation(it)),
                              ]),
                            ),
                          ),
                        ),
                      ),
                ]),
              ),
            ),
          ]),
        ),
        if (editable)
          Material(
            elevation: 6,
            color: t.colorScheme.surface,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (_sendError != null) ...[FormErrorBar(message: _sendError), const SizedBox(height: 8)],
                  Row(children: [
                    Expanded(
                      child: Text(
                        _selected.isEmpty ? l.nothingSelected : l.selectedSummary(_selected.length, sections.where((s) => _selectedIn(s.$2) > 0).length),
                        style: t.textTheme.bodyMedium,
                      ),
                    ),
                    if (_index < sections.length - 1)
                      OutlinedButton(onPressed: () => setState(() => _index++), child: Text(l.nextDomain)),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: _selected.isEmpty || _sending ? null : _send,
                      icon: _sending ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.event_note_outlined),
                      label: Text(l.sendToPlan),
                    ),
                  ]),
                ]),
              ),
            ),
          ),
      ]);
    }
    return Scaffold(appBar: AppBar(title: Text(a == null ? l.errorsReport : l.errorsReportOf(a.childName))), body: body);
  }
}

class _DomainStep extends StatelessWidget {
  const _DomainStep({required this.number, required this.title, required this.subtitle, required this.chosen, required this.selected, required this.onTap});

  final int number;
  final String title;
  final String subtitle;
  final int chosen;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final s = t.colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          constraints: const BoxConstraints(minWidth: 150, minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? s.primaryContainer : s.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? s.primary : s.outlineVariant, width: selected ? 2 : 1),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: chosen > 0 ? s.primary : s.surfaceContainerHighest,
              child: chosen > 0
                  ? Icon(Icons.check, size: 16, color: s.onPrimary)
                  : Text('$number', style: TextStyle(fontSize: 12, color: s.onSurface)),
            ),
            const SizedBox(width: 8),
            Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
              Text(chosen > 0 ? '$subtitle · ${context.l.chosenCount(chosen)}' : subtitle, style: t.textTheme.bodySmall),
            ]),
          ]),
        ),
      ),
    );
  }
}

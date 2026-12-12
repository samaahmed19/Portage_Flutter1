import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/di/locator.dart';
import '../../../core/errors/error_text.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/info_rows.dart';
import '../../../core/widgets/states.dart';
import '../data/guides_repository.dart';
import 'guide_view.dart';

/// Phase 9b (center admins and the platform owner): writes the missing "how to practise" guides in the background,
/// with live progress and a stop button. [counts] (staff of a center) shows how many are written and approved.
class GuideJobPanel extends StatefulWidget {
  const GuideJobPanel({super.key, this.counts, this.domainId, this.onFinished});

  final ({int total, int withGuide, int approved})? counts;
  final String? domainId;
  final VoidCallback? onFinished;

  @override
  State<GuideJobPanel> createState() => _GuideJobPanelState();
}

class _GuideJobPanelState extends State<GuideJobPanel> {
  final _repo = sl<GuidesRepository>();
  GuideJob? _job;
  Timer? _poll;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final res = await _repo.job();
    if (!mounted) return;
    final was = _job?.running ?? false;
    setState(() => _job = res.fold((_) => _job, (j) => j));
    final running = _job?.running ?? false;
    _poll?.cancel();
    if (running) _poll = Timer(const Duration(seconds: 3), _refresh);
    if (was && !running) widget.onFinished?.call();
  }

  Future<void> _start() async {
    final l = context.l;
    setState(() => _busy = true);
    final res = await _repo.generate(domainId: widget.domainId);
    if (!mounted) return;
    setState(() => _busy = false);
    res.fold((f) => showMessage(context, errorText(l, f)), (_) => _refresh());
  }

  Future<void> _stop() async {
    await _repo.stop();
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final j = _job;
    final c = widget.counts;
    final running = j?.running ?? false;
    return SectionCard(title: l.guidesTitle, icon: Icons.menu_book_outlined, children: [
      Text(l.guidesHint, style: t.textTheme.bodySmall),
      const SizedBox(height: 8),
      if (c != null) Text(l.guidesCounts(c.withGuide, c.total, c.approved), style: t.textTheme.titleSmall),
      if (running) ...[
        const SizedBox(height: 8),
        LinearProgressIndicator(value: j!.total == 0 ? null : (j.done + j.failed) / j.total, minHeight: 6),
        const SizedBox(height: 4),
        Text(l.guidesProgress(j.done, j.total), style: t.textTheme.bodySmall),
      ] else if (j != null && j.failed > 0) ...[
        const SizedBox(height: 4),
        Text(l.guidesFailed(j.failed), style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.error)),
      ],
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        if (!running)
          FilledButton.tonalIcon(
            onPressed: _busy ? null : _start,
            icon: _busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.auto_awesome),
            label: Text(widget.domainId == null ? l.guidesGenerateAll : l.guidesGenerateDomain),
          )
        else
          OutlinedButton.icon(onPressed: _stop, icon: const Icon(Icons.stop_circle_outlined), label: Text(l.guidesStop)),
      ]),
    ]);
  }
}

/// Phase 9b (center staff): an activity's guide under it in the activities book: the text, whether this center
/// approved it, and approve / edit / rewrite / withdraw.
class ActivityGuideTile extends StatefulWidget {
  const ActivityGuideTile({super.key, required this.item, required this.aiEnabled, required this.onChanged});

  final GuideItem item;
  final bool aiEnabled;
  final VoidCallback onChanged;

  @override
  State<ActivityGuideTile> createState() => _ActivityGuideTileState();
}

class _ActivityGuideTileState extends State<ActivityGuideTile> {
  final _repo = sl<GuidesRepository>();
  bool _busy = false;

  Future<void> _do(Future<void> Function() work) async {
    setState(() => _busy = true);
    await work();
    if (mounted) setState(() => _busy = false);
    widget.onChanged();
  }

  Future<void> _approve(ActivityGuide g) => _do(() async {
        final l = context.l;
        final res = await _repo.approve(g.id);
        if (mounted) res.fold((f) => showMessage(context, errorText(l, f)), (_) => showMessage(context, l.guideApprovedMsg));
      });

  Future<void> _edit(ActivityGuide g) async {
    final edited = await Navigator.of(context).push<GuideContent>(
      MaterialPageRoute(builder: (_) => GuideEditPage(activityText: widget.item.textAr, initial: g.content)),
    );
    if (edited == null || !mounted) return;
    await _do(() async {
      final l = context.l;
      final res = await _repo.approve(g.id, content: edited);
      if (mounted) res.fold((f) => showMessage(context, errorText(l, f)), (_) => showMessage(context, l.guideApprovedMsg));
    });
  }

  Future<void> _rewrite() => _do(() async {
        final l = context.l;
        final res = await _repo.regenerate(widget.item.activityId);
        if (mounted) res.fold((f) => showMessage(context, errorText(l, f)), (_) {});
      });

  Future<void> _withdraw(ActivityGuide g) async {
    final l = context.l;
    if (!await confirmDialog(context, title: l.guideWithdraw, message: l.guideWithdrawConfirm, confirm: l.guideWithdraw)) return;
    await _do(() async {
      final res = await _repo.withdraw(g.id);
      if (mounted) res.fold((f) => showMessage(context, errorText(l, f)), (_) {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final s = t.colorScheme;
    final g = widget.item.guide;
    if (g == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(children: [
          Icon(Icons.menu_book_outlined, size: 16, color: s.onSurfaceVariant),
          const SizedBox(width: 6),
          Expanded(child: Text(l.guideNone, style: t.textTheme.bodySmall?.copyWith(color: s.onSurfaceVariant))),
          if (widget.aiEnabled)
            _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : TextButton(onPressed: _rewrite, child: Text(l.guideWrite)),
        ]),
      );
    }
    final (label, bg, fg) = g.approved
        ? (g.edited ? l.guideApprovedEdited : l.guideApproved, s.primaryContainer, s.onPrimaryContainer)
        : (l.guideDraft, s.tertiaryContainer, s.onTertiaryContainer);
    return Theme(
      data: t.copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 8),
        leading: Icon(Icons.menu_book_outlined, color: s.primary),
        title: Text(l.guideHowTo, style: t.textTheme.titleSmall?.copyWith(color: s.primary, fontWeight: FontWeight.w700)),
        subtitle: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Container(
            margin: const EdgeInsets.only(top: 4),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
            child: Text(g.newerDraft ? '$label${l.listSeparator}${l.guideNewerDraft}' : label, style: t.textTheme.labelSmall?.copyWith(color: fg)),
          ),
        ),
        children: [
          if (!g.approved) ExplainNote(text: l.guideReviewNote, icon: Icons.fact_check_outlined),
          if (!g.approved) const SizedBox(height: 8),
          GuideView(guide: g.content, dense: true),
          if (g.sourceModel != null) Text(l.guideSource(g.sourceModel!), style: t.textTheme.labelSmall?.copyWith(color: s.onSurfaceVariant)),
          const SizedBox(height: 8),
          if (_busy)
            const LinearProgressIndicator()
          else
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (!g.approved || g.newerDraft) FilledButton.icon(onPressed: () => _approve(g), icon: const Icon(Icons.verified_outlined, size: 18), label: Text(l.guideApprove)),
              OutlinedButton.icon(onPressed: () => _edit(g), icon: const Icon(Icons.edit_outlined, size: 18), label: Text(l.guideEdit)),
              if (widget.aiEnabled) OutlinedButton.icon(onPressed: _rewrite, icon: const Icon(Icons.refresh, size: 18), label: Text(l.guideRewrite)),
              if (g.approved) TextButton(onPressed: () => _withdraw(g), child: Text(l.guideWithdraw)),
            ]),
        ],
      ),
    );
  }
}

/// Edits a guide before this center approves it (saving approves the edited copy).
class GuideEditPage extends StatefulWidget {
  const GuideEditPage({super.key, required this.activityText, required this.initial});

  final String activityText;
  final GuideContent initial;

  @override
  State<GuideEditPage> createState() => _GuideEditPageState();
}

class _GuideEditPageState extends State<GuideEditPage> {
  late final _goal = TextEditingController(text: widget.initial.goal);
  late final _materials = TextEditingController(text: widget.initial.materials.join('\n'));
  late final _steps = TextEditingController(text: widget.initial.steps.join('\n'));
  late final _easier = TextEditingController(text: widget.initial.easier);
  late final _harder = TextEditingController(text: widget.initial.harder);
  late final _success = TextEditingController(text: widget.initial.successSign);
  late final _safety = TextEditingController(text: widget.initial.safety);
  late final _summary = TextEditingController(text: widget.initial.summary);

  @override
  void dispose() {
    for (final c in [_goal, _materials, _steps, _easier, _harder, _success, _safety, _summary]) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> _lines(TextEditingController c) => c.text.split('\n').map((x) => x.trim()).where((x) => x.isNotEmpty).toList();

  void _save() {
    Navigator.of(context).pop(GuideContent(
      goal: _goal.text.trim(),
      materials: _lines(_materials),
      steps: _lines(_steps),
      easier: _easier.text.trim(),
      harder: _harder.text.trim(),
      successSign: _success.text.trim(),
      safety: _safety.text.trim(),
      summary: _summary.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    Widget field(TextEditingController c, String label, {String? help, int lines = 2}) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(controller: c, minLines: 1, maxLines: lines + 4, decoration: InputDecoration(labelText: label, helperText: help, helperMaxLines: 2)),
        );
    return Scaffold(
      appBar: AppBar(title: Text(l.guideEdit), actions: [TextButton(onPressed: _save, child: Text(l.guideSaveApprove))]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(widget.activityText, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        field(_goal, l.guideGoal),
        field(_materials, l.guideMaterials, help: l.guideOnePerLine),
        field(_steps, l.guideSteps, help: l.guideStepsHelp, lines: 6),
        field(_easier, l.guideEasier),
        field(_harder, l.guideHarder),
        field(_success, l.guideSuccess),
        field(_safety, l.guideSafety),
        field(_summary, l.guideSummary, help: l.guideSummaryHelp),
      ]),
    );
  }
}

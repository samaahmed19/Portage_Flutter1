import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/locator.dart';
import '../../../core/errors/error_text.dart';
import '../../../core/session/session_cubit.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/states.dart';
import '../../catalog/presentation/catalog_labels.dart';
import '../data/assessment_repository.dart';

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
      if (out.justStopped) {
        // The rule: stop the domain at once and leave its page.
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            icon: const Icon(Icons.pan_tool_outlined),
            title: Text(l.domainStoppedTitle),
            content: Text(l.domainStoppedBody(out.domain.stopAfter, out.domain.failed)),
            actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(l.backToDomains))],
          ),
        );
        if (mounted) Navigator.of(context).pop();
        return;
      }
      if (out.justCompleted) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            icon: const Icon(Icons.check_circle_outline),
            title: Text(l.domainCompletedTitle),
            content: Text(l.domainCompletedBody(out.domain.passed, out.domain.failed)),
            actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(l.backToDomains))],
          ),
        );
        if (mounted) Navigator.of(context).pop();
        return;
      }
      await _load(scrollToNext: true);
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
                    return Column(key: key, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (showStage)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
                          child: Text(
                            [ageRangeText(l, it.ageFromMonths, it.ageToMonths), if ((it.ageLabel ?? '').isNotEmpty) '(${it.ageLabel})'].join(' '),
                            style: t.textTheme.titleSmall?.copyWith(color: t.colorScheme.primary),
                          ),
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
            Expanded(child: Text(item.textAr, style: t.textTheme.bodyLarge)),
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
            width: 44,
            height: 44,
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

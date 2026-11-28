import 'package:flutter/material.dart';

import '../../core/di/locator.dart';
import '../../core/errors/error_text.dart';
import '../../core/errors/failure.dart';
import '../../core/utils/l10n_ext.dart';
import '../../core/widgets/states.dart';
import '../../l10n/app_localizations.dart';
import 'data/assessment_repository.dart';
import 'presentation/assessment_overview_page.dart';

/// Opens the child's running assessment, or starts a new one (straight after creating the account,
/// or from the child's page), then shows the overview.
class AssessmentEntryPage extends StatefulWidget {
  const AssessmentEntryPage({super.key, required this.childId, required this.childName});

  final String childId;
  final String childName;

  @override
  State<AssessmentEntryPage> createState() => _AssessmentEntryPageState();
}

class _AssessmentEntryPageState extends State<AssessmentEntryPage> {
  Failure? _failure;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open({String? earlyReason}) async {
    setState(() => _failure = null);
    final repo = sl<AssessmentRepository>();
    final list = await repo.forChild(widget.childId);
    final running = list.fold((_) => null, (all) => all.where((a) => a.open).firstOrNull);
    String? id = running?.id;
    if (id == null) {
      final res = await repo.start(widget.childId, reason: earlyReason);
      id = res.fold((f) => f.code == 'ASSESSMENT_IN_PROGRESS' ? f.fields['assessmentId'] : null, (a) => a.id);
      if (id == null) {
        if (mounted) setState(() => _failure = res.fold((f) => f, (_) => Failure.unknown));
        return;
      }
    }
    if (!mounted) return;
    await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => AssessmentOverviewPage(assessmentId: id!)));
  }

  /// Feature 5: a center admin may start the next assessment before it is due, with a reason (audited).
  Future<void> _startEarly() async {
    final l = context.l;
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(l.startEarlyTitle),
          content: SizedBox(
            width: 420,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(l.startEarlyBody),
              const SizedBox(height: 12),
              TextField(
                controller: reason,
                maxLines: 2,
                maxLength: 500,
                onChanged: (_) => setLocal(() {}),
                decoration: InputDecoration(labelText: l.startEarlyReason),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
            FilledButton(onPressed: reason.text.trim().isEmpty ? null : () => Navigator.pop(ctx, true), child: Text(l.startEarly)),
          ],
        ),
      ),
    );
    final text = reason.text.trim();
    reason.dispose();
    if (ok == true && mounted) await _open(earlyReason: text);
  }

  Widget _lockView(AppLocalizations l, Failure f) {
    final back = OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: Text(l.back));
    if (f.code == 'ASSESSMENT_NOT_DUE') {
      final days = int.tryParse(f.fields['daysLeft'] ?? '') ?? 0;
      return EmptyView(
        icon: Icons.lock_clock_outlined,
        title: l.assessmentNotDueTitle,
        message: l.assessmentNotDueBody(f.fields['dueOn'] ?? '', days),
        action: Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
          back,
          if (f.fields['canOverride'] == 'true') FilledButton.tonal(onPressed: _startEarly, child: Text(l.startEarly)),
        ]),
      );
    }
    return EmptyView(
      icon: Icons.child_care_outlined,
      title: l.assessmentAgeTitle,
      message: f.code == 'CHILD_TOO_YOUNG'
          ? l.childTooYoung(int.tryParse(f.fields['minMonths'] ?? '') ?? 2)
          : l.childTooOld(int.tryParse(f.fields['maxMonths'] ?? '') ?? 36),
      action: back,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final f = _failure;
    return Scaffold(
      appBar: AppBar(title: Text(l.assessmentTitle(widget.childName))),
      body: f == null
          ? const LoadingView()
          : f.code == 'CATALOG_EMPTY'
              ? EmptyView(
                  icon: Icons.extension_off_outlined,
                  title: l.catalogEmptyTitle,
                  message: l.catalogEmptyBody,
                  action: OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: Text(l.back)),
                )
              : const {'ASSESSMENT_NOT_DUE', 'CHILD_TOO_YOUNG', 'CHILD_TOO_OLD'}.contains(f.code)
                  ? _lockView(l, f)
                  : f.code == 'GUEST_READ_ONLY'
                  ? EmptyView(icon: Icons.visibility_outlined, title: errorText(l, f), message: l.guestStartAssessment)
                  : ErrorView(failure: f, onRetry: _open),
    );
  }
}

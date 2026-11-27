import 'package:flutter/material.dart';

import '../../core/di/locator.dart';
import '../../core/errors/error_text.dart';
import '../../core/errors/failure.dart';
import '../../core/utils/l10n_ext.dart';
import '../../core/widgets/states.dart';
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

  Future<void> _open() async {
    setState(() => _failure = null);
    final repo = sl<AssessmentRepository>();
    final list = await repo.forChild(widget.childId);
    final running = list.fold((_) => null, (all) => all.where((a) => a.open).firstOrNull);
    String? id = running?.id;
    if (id == null) {
      final res = await repo.start(widget.childId);
      id = res.fold((f) => f.code == 'ASSESSMENT_IN_PROGRESS' ? f.fields['assessmentId'] : null, (a) => a.id);
      if (id == null) {
        if (mounted) setState(() => _failure = res.fold((f) => f, (_) => Failure.unknown));
        return;
      }
    }
    if (!mounted) return;
    await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => AssessmentOverviewPage(assessmentId: id!)));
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
              : f.code == 'GUEST_READ_ONLY'
                  ? EmptyView(icon: Icons.visibility_outlined, title: errorText(l, f), message: l.guestStartAssessment)
                  : ErrorView(failure: f, onRetry: _open),
    );
  }
}

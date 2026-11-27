import 'package:flutter/material.dart';

import '../../core/utils/l10n_ext.dart';
import '../../core/widgets/states.dart';

/// Entry point of the Portage assessment (FEATURE 2). The account flow already lands here;
/// the assessment itself is built in the next phase.
class AssessmentEntryPage extends StatelessWidget {
  const AssessmentEntryPage({super.key, required this.childId, required this.childName});

  final String childId;
  final String childName;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Scaffold(
      appBar: AppBar(title: Text(l.assessmentTitle(childName))),
      body: EmptyView(
        icon: Icons.assignment_outlined,
        title: l.assessmentComingTitle,
        message: l.assessmentComingBody,
        action: OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: Text(l.back)),
      ),
    );
  }
}

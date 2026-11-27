import 'package:flutter/material.dart';

import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/celebration.dart';
import '../../../core/widgets/credentials_card.dart';
import '../../assessment/assessment_entry_page.dart';
import '../data/children_repository.dart';

/// Shown once after a child account is created: the sign-in details, then straight on to the assessment.
class ChildCreatedPage extends StatefulWidget {
  const ChildCreatedPage({super.key, required this.created});

  final CreatedChild created;

  @override
  State<ChildCreatedPage> createState() => _ChildCreatedPageState();
}

class _ChildCreatedPageState extends State<ChildCreatedPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) celebrate(context, key: 'child-${widget.created.child.id}');
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = widget.created;
    return Scaffold(
      appBar: AppBar(title: Text(l.childCreatedTitle)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              CredentialsCard(
                title: l.childAccountTitle,
                name: c.child.child?.fullName ?? c.child.displayName,
                username: c.credentials.username,
                password: c.credentials.password,
                note: l.childCredentialsNote,
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
                  builder: (_) => AssessmentEntryPage(childId: c.child.id, childName: c.child.child?.fullName ?? c.child.displayName),
                )),
                icon: const Icon(Icons.assignment_outlined),
                label: Text(l.startAssessment),
              ),
              const SizedBox(height: 8),
              OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: Text(l.backToChildren)),
            ]),
          ),
        ),
      ),
    );
  }
}

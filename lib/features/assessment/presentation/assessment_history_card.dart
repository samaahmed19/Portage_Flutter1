import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/locator.dart';
import '../../../core/state/load_cubit.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/info_rows.dart';
import '../../../core/widgets/states.dart';
import '../data/assessment_repository.dart';
import 'assessment_overview_page.dart';

/// The child's assessments, newest first (on the child's page).
class AssessmentHistoryCard extends StatefulWidget {
  const AssessmentHistoryCard({super.key, required this.childId});

  final String childId;

  @override
  State<AssessmentHistoryCard> createState() => AssessmentHistoryCardState();
}

class AssessmentHistoryCardState extends State<AssessmentHistoryCard> {
  late final LoadCubit<List<Assessment>> _cubit = LoadCubit(() => sl<AssessmentRepository>().forChild(widget.childId));

  Future<void> reload() => _cubit.reload(quiet: true);

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return SectionCard(
      title: l.assessments,
      icon: Icons.assignment_outlined,
      children: [
        BlocBuilder<LoadCubit<List<Assessment>>, LoadState<List<Assessment>>>(
          bloc: _cubit,
          builder: (context, state) => switch (state) {
            Loading() => const LoadingView(),
            LoadFailed(:final failure) => ErrorView(failure: failure, onRetry: _cubit.reload),
            Loaded(:final data) when data.isEmpty => Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(l.noAssessmentsYet, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ),
            Loaded(:final data) => Column(children: [
                for (final a in data)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(a.open ? Icons.pending_actions_outlined : Icons.task_alt,
                        color: a.open ? Theme.of(context).colorScheme.secondary : Theme.of(context).colorScheme.primary),
                    title: Text(a.open ? l.statusInProgress : l.statusCompleted),
                    subtitle: Text('${formatDateTime(l, a.startedAt)} · ${formatAge(l, a.childAgeMonths)}\n'
                        '${l.assessmentTotals(a.answered, a.items, a.passed, a.failed)}'),
                    isThreeLine: true,
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AssessmentOverviewPage(assessmentId: a.id)));
                      _cubit.reload(quiet: true);
                    },
                  ),
              ]),
          },
        ),
      ],
    );
  }
}

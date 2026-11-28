import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/locator.dart';
import '../../../core/share/share_actions.dart';
import '../../../core/state/load_cubit.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/celebration.dart';
import '../../../core/widgets/info_rows.dart';
import '../../../core/widgets/states.dart';
import '../data/weekly_plan_repository.dart';

/// The weekly home plan: the activities the specialist chose from the errors report, grouped by domain.
/// The guardian sees the active plan on the child's home.
class WeeklyPlanPage extends StatefulWidget {
  const WeeklyPlanPage({super.key, this.plan, this.planId, this.justCreated = false}) : assert(plan != null || planId != null);

  final WeeklyPlan? plan;
  final String? planId;
  final bool justCreated;

  @override
  State<WeeklyPlanPage> createState() => _WeeklyPlanPageState();
}

class _WeeklyPlanPageState extends State<WeeklyPlanPage> {
  late final LoadCubit<WeeklyPlan> _cubit = LoadCubit(() => sl<WeeklyPlanRepository>().get(widget.planId ?? widget.plan!.id));

  @override
  void initState() {
    super.initState();
    if (widget.plan != null) _cubit.set(widget.plan!);
    if (widget.justCreated) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        celebrate(context, key: 'plan-${widget.plan?.id ?? widget.planId}');
        showMessage(context, context.l.planSent);
      });
    }
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Scaffold(
      appBar: AppBar(title: Text(l.weeklyPlan)),
      body: BlocBuilder<LoadCubit<WeeklyPlan>, LoadState<WeeklyPlan>>(
        bloc: _cubit,
        builder: (context, state) => switch (state) {
          Loading() => const LoadingView(),
          LoadFailed(:final failure) => ErrorView(failure: failure, onRetry: _cubit.reload),
          Loaded(data: final p) => ListView(padding: const EdgeInsets.all(16), children: [
              Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 820), child: WeeklyPlanCard(plan: p))),
            ]),
        },
      ),
    );
  }
}

/// The plan as a card that can be copied, captured, downloaded, sent and printed.
class WeeklyPlanCard extends StatelessWidget {
  const WeeklyPlanCard({super.key, required this.plan});

  final WeeklyPlan plan;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final week = plan.weekStart == null ? '' : formatDate(plan.weekStart);
    return ShareableCard(
      fileName: 'weekly-plan-${plan.id.substring(0, 8)}',
      shareText: [
        '${l.appName} · ${l.weeklyPlan}',
        plan.childName,
        '${l.weekOf}: $week',
        for (final d in plan.domains) ...['', d.name(locale), for (final i in d.items) '${i.itemNo}. ${i.textAr}'],
        if ((plan.notes ?? '').isNotEmpty) ...['', '${l.planNotes}: ${plan.notes}'],
      ].join('\n'),
      child: SectionCard(
        title: plan.childName,
        icon: Icons.event_note_outlined,
        trailing: Chip(label: Text(plan.active ? l.planActive : l.planArchived)),
        children: [
          InfoRow(label: l.weekOf, value: week, icon: Icons.date_range_outlined),
          InfoRow(label: l.preparedBy, value: plan.createdByName, icon: Icons.medical_services_outlined),
          InfoRow(label: l.planActivities, value: '${plan.total}', icon: Icons.checklist),
          for (final d in plan.domains) ...[
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 4),
              child: Text('${d.name(locale)} (${d.items.length})', style: t.textTheme.titleSmall?.copyWith(color: t.colorScheme.primary, fontWeight: FontWeight.w700)),
            ),
            for (final i in d.items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  CircleAvatar(radius: 14, backgroundColor: t.colorScheme.primaryContainer, child: Text('${i.itemNo}', style: TextStyle(fontSize: 11, color: t.colorScheme.onPrimaryContainer))),
                  const SizedBox(width: 10),
                  Expanded(child: Text(i.textAr, style: t.textTheme.bodyLarge)),
                ]),
              ),
          ],
          if ((plan.notes ?? '').isNotEmpty) ...[const SizedBox(height: 12), ExplainNote(text: plan.notes!, icon: Icons.sticky_note_2_outlined)],
        ],
      ),
    );
  }
}

/// On the child's page (staff) and the child's home (guardian): the active plan, then the older ones.
class WeeklyPlansCard extends StatefulWidget {
  const WeeklyPlansCard({super.key, required this.childId, this.guardianView = false});

  final String childId;
  final bool guardianView;

  @override
  State<WeeklyPlansCard> createState() => WeeklyPlansCardState();
}

class WeeklyPlansCardState extends State<WeeklyPlansCard> {
  late final LoadCubit<List<WeeklyPlan>> _cubit = LoadCubit(() => sl<WeeklyPlanRepository>().forChild(widget.childId));

  Future<void> reload() => _cubit.reload(quiet: true);

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LoadCubit<List<WeeklyPlan>>, LoadState<List<WeeklyPlan>>>(
      bloc: _cubit,
      builder: (context, state) => switch (state) {
        Loading() => const Card(child: Padding(padding: EdgeInsets.all(24), child: LoadingView())),
        LoadFailed(:final failure) => ErrorView(failure: failure, onRetry: _cubit.reload),
        Loaded(:final data) => _content(context, data),
      },
    );
  }

  Widget _content(BuildContext context, List<WeeklyPlan> plans) {
    final active = plans.where((p) => p.active).firstOrNull;
    final older = plans.where((p) => !p.active).toList();
    if (widget.guardianView) {
      return active == null
          ? Card(child: EmptyView(icon: Icons.event_note_outlined, title: context.l.noPlanTitle, message: context.l.noPlanGuardian))
          : WeeklyPlanCard(plan: active);
    }
    return SectionCard(
      title: context.l.weeklyPlans,
      icon: Icons.event_note_outlined,
      children: [
        if (plans.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(context.l.noPlanStaff, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
        for (final p in [if (active != null) active, ...older])
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(p.active ? Icons.event_available_outlined : Icons.history, color: p.active ? Theme.of(context).colorScheme.primary : null),
            title: Text('${context.l.weekOf} ${p.weekStart == null ? '' : formatDate(p.weekStart)}'),
            subtitle: Text('${p.active ? context.l.planActive : context.l.planArchived} · ${context.l.planItemsCount(p.total)}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => WeeklyPlanPage(plan: p))),
          ),
      ],
    );
  }
}

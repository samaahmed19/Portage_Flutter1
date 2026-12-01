import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/locator.dart';
import '../../activity_log/activity_log_page.dart';
import '../../../core/errors/error_text.dart';
import '../../../core/session/session_cubit.dart';
import '../../../core/state/load_cubit.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/credentials_card.dart';
import '../../../core/widgets/info_rows.dart';
import '../../../core/widgets/password_field.dart';
import '../../../core/widgets/states.dart';
import '../../assessment/assessment_entry_page.dart';
import '../../assessment/presentation/assessment_history_card.dart';
import '../../assessment/presentation/child_progress_card.dart';
import '../../cycles/presentation/child_cycle_card.dart';
import '../../weekly_plan/presentation/weekly_plan_page.dart';
import '../../profile/data/account_target.dart';
import '../../profile/data/profile_models.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/presentation/edit_profile_page.dart';
import '../../profile/presentation/profile_view.dart';
import '../../staff/data/staff_repository.dart';
import '../data/children_repository.dart';

class ChildDetailsPage extends StatefulWidget {
  const ChildDetailsPage({super.key, required this.childId});

  final String childId;

  @override
  State<ChildDetailsPage> createState() => _ChildDetailsPageState();
}

class _ChildDetailsPageState extends State<ChildDetailsPage> {
  late final AccountTarget _target = AccountTarget.child(widget.childId);
  final _history = GlobalKey<AssessmentHistoryCardState>();
  final _plans = GlobalKey<WeeklyPlansCardState>();
  final _cycle = GlobalKey<ChildCycleCardState>();
  final _progress = GlobalKey<ChildProgressCardState>();

  void _reloadAll() {
    _history.currentState?.reload();
    _plans.currentState?.reload();
    _cycle.currentState?.reload();
    _progress.currentState?.reload();
  }

  late final LoadCubit<Profile> _cubit = LoadCubit(() => sl<ProfileRepository>().load(_target));

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _edit(Profile p) async {
    final updated = await Navigator.of(context).push<Profile>(MaterialPageRoute(builder: (_) => EditProfilePage(target: _target, profile: p)));
    if (updated != null) _cubit.set(updated);
  }

  Future<void> _resetPassword(Profile p) async {
    final l = context.l;
    final custom = TextEditingController();
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.resetPassword),
        content: SizedBox(
          width: 420,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ExplainNote(text: l.resetChildPasswordHelp),
            const SizedBox(height: 12),
            PasswordField(controller: custom, label: l.newPasswordOptional, showMascot: false, showLabel: l.showPassword, hideLabel: l.hidePassword),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l.cancel)),
          OutlinedButton(onPressed: () => Navigator.pop(ctx, ''), child: Text(l.resetToDefault)),
          FilledButton(onPressed: () => Navigator.pop(ctx, custom.text), child: Text(l.setPassword)),
        ],
      ),
    );
    custom.dispose();
    if (choice == null || !mounted) return;
    if (choice.isNotEmpty && choice.length < 8) {
      showMessage(context, l.errWeakPassword);
      return;
    }
    final res = await sl<ChildrenRepository>().resetPassword(p.id, newPassword: choice);
    if (!mounted) return;
    res.fold((f) => showMessage(context, errorText(l, f)), (creds) {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: CredentialsCard(title: l.newCredentials, name: p.child?.fullName ?? p.displayName, username: creds.username, password: creds.password),
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l.close))],
        ),
      );
      _cubit.reload(quiet: true);
    });
  }

  Future<void> _reassign(Profile p) async {
    final l = context.l;
    final staffRes = await sl<StaffRepository>().list();
    if (!mounted) return;
    final staff = staffRes.fold((f) {
      showMessage(context, errorText(l, f));
      return <StaffMember>[];
    }, (s) => s);
    if (staff.isEmpty) return;
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l.changeSpecialist),
        children: [
          for (final s in staff)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, s.id),
              child: Row(children: [
                Icon(s.id == p.child?.specialistId ? Icons.radio_button_checked : Icons.radio_button_off, size: 20),
                const SizedBox(width: 10),
                Expanded(child: Text(s.displayName)),
                Text('${s.childrenCount}', style: Theme.of(ctx).textTheme.bodySmall),
              ]),
            ),
        ],
      ),
    );
    if (picked == null || picked == p.child?.specialistId || !mounted) return;
    final res = await sl<ChildrenRepository>().assignSpecialist(p.id, picked);
    if (!mounted) return;
    res.fold((f) => showMessage(context, errorText(l, f)), (updated) {
      _cubit.set(updated);
      showMessage(context, l.saved);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final me = context.select((SessionCubit c) => c.state.me);
    return Scaffold(
      appBar: AppBar(title: Text(l.childProfile)),
      body: BlocBuilder<LoadCubit<Profile>, LoadState<Profile>>(
        bloc: _cubit,
        builder: (context, state) => switch (state) {
          Loading() => const LoadingView(),
          LoadFailed(:final failure) => ErrorView(failure: failure, onRetry: _cubit.reload),
          Loaded(data: final p) => RefreshIndicator(
              onRefresh: () => _cubit.reload(quiet: true),
              child: ListView(padding: const EdgeInsets.all(16), children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      // Phase 8 order: who the child is, the next step, the current plan and report, progress,
                      // then the record (assessment history, cycle and attendance) and the less frequent actions.
                      ProfileCard(profile: p, onEdit: (me?.canEdit ?? false) ? () => _edit(p) : null),
                      const SizedBox(height: 12),
                      if (me?.canEdit ?? false) ...[
                        FilledButton.icon(
                          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                          onPressed: () async {
                            await Navigator.of(context).push(
                                MaterialPageRoute<void>(builder: (_) => AssessmentEntryPage(childId: p.id, childName: p.child?.fullName ?? p.displayName)));
                            _reloadAll();
                          },
                          icon: const Icon(Icons.assignment_outlined),
                          label: Text(l.startOrContinueAssessment),
                        ),
                        const SizedBox(height: 12),
                      ],
                      WeeklyPlansCard(key: _plans, childId: p.id),
                      const SizedBox(height: 12),
                      ChildProgressCard(key: _progress, childId: p.id, onChanged: _reloadAll),
                      const SizedBox(height: 12),
                      AssessmentHistoryCard(key: _history, childId: p.id),
                      const SizedBox(height: 12),
                      ChildCycleCard(key: _cycle, childId: p.id, editable: me?.canEdit ?? false),
                      if (me?.canEdit ?? false) ...[
                        const SizedBox(height: 12),
                        SectionCard(title: l.childMore, icon: Icons.more_horiz, children: [
                          ActionTile(icon: Icons.password_outlined, label: l.resetPassword, onTap: () => _resetPassword(p)),
                          if (me?.canManageCenter ?? false)
                            ActionTile(icon: Icons.swap_horiz, label: l.changeSpecialist, onTap: () => _reassign(p)),
                          ActionTile(icon: Icons.history, label: l.childHistory, onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(builder: (_) => ActivityLogPage(childId: p.id, childName: p.child?.fullName ?? p.displayName)))),
                        ]),
                      ],
                    ]),
                  ),
                ),
              ]),
            ),
        },
      ),
    );
  }
}

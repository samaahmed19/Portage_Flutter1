import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/locator.dart';
import '../../activity_log/activity_log_page.dart';
import '../../../core/widgets/section_hint.dart';
import '../../../core/session/session_cubit.dart';
import '../../../core/state/load_cubit.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/info_rows.dart';
import '../../../core/widgets/preferences_buttons.dart';
import '../../../core/widgets/states.dart';
import '../data/account_target.dart';
import '../data/profile_models.dart';
import '../data/profile_repository.dart';
import 'change_password_dialog.dart';
import 'devices_page.dart';
import 'edit_profile_page.dart';
import 'profile_view.dart';
import 'sounds_section.dart';
import '../../about/dev_team_page.dart';

/// "My profile" for every account type.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  static const _target = AccountTarget.me();
  late final LoadCubit<Profile> _cubit = LoadCubit(() => sl<ProfileRepository>().load(_target));

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _edit(Profile p) async {
    final updated = await Navigator.of(context).push<Profile>(MaterialPageRoute(builder: (_) => EditProfilePage(target: _target, profile: p)));
    if (updated != null) {
      _cubit.set(updated);
    } else {
      _cubit.reload(quiet: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final me = context.select((SessionCubit c) => c.state.me);
    return BlocListener<SessionCubit, SessionState>(
      // A photo or name change elsewhere refreshes this page too.
      listenWhen: (a, b) => a.me?.photoVersion != b.me?.photoVersion,
      listener: (_, __) => _cubit.reload(quiet: true),
      child: BlocBuilder<LoadCubit<Profile>, LoadState<Profile>>(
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
                      if (p.usesDefaultPassword) ...[
                        ExplainNote(text: l.defaultPasswordWarning, icon: Icons.warning_amber_outlined),
                        const SizedBox(height: 12),
                      ],
                      if (p.child != null && !p.child!.profileComplete) ...[
                        ExplainNote(text: l.completeProfileHint, icon: Icons.assignment_ind_outlined),
                        const SizedBox(height: 12),
                      ],
                      ProfileCard(profile: p, onEdit: () => _edit(p)),
                      const SizedBox(height: 12),
                      SectionCard(title: l.account, icon: Icons.manage_accounts_outlined, children: [
                        ActionTile(icon: Icons.edit_outlined, label: l.editProfile, onTap: () => _edit(p)),
                        ActionTile(icon: Icons.password_outlined, label: l.changePassword, onTap: () => showChangePasswordDialog(context)),
                        if ((me?.isPlatform ?? false) || (me?.canManageCenter ?? false))
                          ActionTile(icon: Icons.history, label: l.activityLog, onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ActivityLogPage()))),
                        ActionTile(
                          icon: Icons.devices_outlined,
                          label: l.connectedDevices,
                          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const DevicesPage(target: _target))),
                        ),
                      ]),
                      const SizedBox(height: 12),
                      SectionCard(title: l.appearance, icon: Icons.palette_outlined, children: [
                        Row(children: [Expanded(child: Text(l.language)), const LanguageButton()]),
                        Row(children: [Expanded(child: Text(l.theme)), const ThemeButton()]),
                        const SectionHintsSwitch(),
                      ]),
                      const SizedBox(height: 12),
                      const SoundsSection(),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () async {
                          if (await confirmDialog(context, title: l.signOut, message: l.signOutConfirm, confirm: l.signOut) && context.mounted) {
                            await context.read<SessionCubit>().logout();
                          }
                        },
                        icon: const Icon(Icons.logout),
                        label: Text(l.signOut),
                      ),
                      const SizedBox(height: 16),
                      const Center(child: PoweredBy()),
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

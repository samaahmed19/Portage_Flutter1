import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/locator.dart';
import '../../../core/share/share_actions.dart';
import '../../../core/state/load_cubit.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/states.dart';
import '../../profile/data/account_target.dart';
import '../../profile/data/profile_models.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/presentation/edit_profile_page.dart';
import '../../profile/presentation/profile_view.dart';

/// A staff member's profile, as seen by a center admin (editable, shareable).
class StaffDetailsPage extends StatefulWidget {
  const StaffDetailsPage({super.key, required this.staffId});

  final String staffId;

  @override
  State<StaffDetailsPage> createState() => _StaffDetailsPageState();
}

class _StaffDetailsPageState extends State<StaffDetailsPage> {
  late final AccountTarget _target = AccountTarget.staff(widget.staffId);
  late final LoadCubit<Profile> _cubit = LoadCubit(() => sl<ProfileRepository>().load(_target));

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Scaffold(
      appBar: AppBar(title: Text(l.details)),
      body: BlocBuilder<LoadCubit<Profile>, LoadState<Profile>>(
        bloc: _cubit,
        builder: (context, state) => switch (state) {
          Loading() => const LoadingView(),
          LoadFailed(:final failure) => ErrorView(failure: failure, onRetry: _cubit.reload),
          Loaded(data: final p) => ListView(padding: const EdgeInsets.all(16), children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: ProfileCard(
                    profile: p,
                    actions: const {ShareAction.download},
                    onEdit: () async {
                      final updated = await Navigator.of(context).push<Profile>(MaterialPageRoute(builder: (_) => EditProfilePage(target: _target, profile: p)));
                      if (updated != null) _cubit.set(updated);
                    },
                  ),
                ),
              ),
            ]),
        },
      ),
    );
  }
}

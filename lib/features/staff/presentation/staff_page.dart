import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/locator.dart';
import '../../../core/widgets/section_hint.dart';
import '../../../core/errors/error_text.dart';
import '../../../core/session/session_cubit.dart';
import '../../../core/state/load_cubit.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/credentials_card.dart';
import '../../../core/widgets/states.dart';
import '../../profile/data/account_target.dart';
import '../../profile/presentation/devices_page.dart';
import '../../profile/presentation/profile_view.dart';
import '../data/staff_repository.dart';
import 'create_staff_page.dart';
import 'staff_details_page.dart';

/// Center staff: add / delete specialists, grant or revoke admin rights, reset passwords, sign devices out.
class StaffPage extends StatefulWidget {
  const StaffPage({super.key, this.centerId, this.embedded = true});

  /// Platform owner browsing a center.
  final String? centerId;
  final bool embedded;

  @override
  State<StaffPage> createState() => _StaffPageState();
}

enum _Act { details, grant, revoke, reset, devices, delete }

class _StaffPageState extends State<StaffPage> {
  late final LoadCubit<List<StaffMember>> _cubit = LoadCubit(() => sl<StaffRepository>().list(centerId: widget.centerId));

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _add() async {
    final added = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => CreateStaffPage(centerId: widget.centerId)));
    if (added == true) _cubit.reload(quiet: true);
  }

  Future<void> _act(_Act a, StaffMember s, List<StaffMember> all) async {
    final l = context.l;
    final repo = sl<StaffRepository>();
    switch (a) {
      case _Act.details:
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => StaffDetailsPage(staffId: s.id)));
        _cubit.reload(quiet: true);
      case _Act.grant || _Act.revoke:
        final grant = a == _Act.grant;
        if (!await confirmDialog(context, title: grant ? l.grantAdmin : l.revokeAdmin, message: grant ? l.grantAdminConfirm(s.displayName) : l.revokeAdminConfirm(s.displayName))) return;
        final res = await repo.setAdmin(s.id, grant);
        if (!mounted) return;
        res.fold((f) => showMessage(context, errorText(l, f)), (_) {
          showMessage(context, l.saved);
          _cubit.reload(quiet: true);
          // Your own rights may have changed.
          sl<SessionCubit>().refreshMe();
        });
      case _Act.reset:
        if (!await confirmDialog(context, title: l.resetPassword, message: l.resetStaffPasswordConfirm(s.displayName))) return;
        final res = await repo.resetPassword(s.id);
        if (!mounted) return;
        res.fold((f) => showMessage(context, errorText(l, f)), (c) => showDialog<void>(
              context: context,
              builder: (ctx) => AlertDialog(
                content: SizedBox(width: 520, child: SingleChildScrollView(
                  child: CredentialsCard(title: l.newCredentials, name: s.displayName, username: c.username, password: c.password, shownOnce: true))),
                actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l.close))],
              ),
            ));
      case _Act.devices:
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DevicesPage(target: AccountTarget.staff(s.id), title: s.displayName)));
      case _Act.delete:
        await _delete(s, all);
    }
  }

  Future<void> _delete(StaffMember s, List<StaffMember> all) async {
    final l = context.l;
    String? reassignTo;
    if (s.childrenCount > 0) {
      final others = all.where((o) => o.id != s.id).toList();
      if (others.isEmpty) {
        showMessage(context, l.errSpecialistHasChildren);
        return;
      }
      reassignTo = await showDialog<String>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: Text(l.moveChildrenTo(s.childrenCount)),
          children: [for (final o in others) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, o.id), child: Text(o.displayName))],
        ),
      );
      if (reassignTo == null) return;
    }
    if (!mounted) return;
    if (!await confirmDialog(context, title: l.deleteSpecialist, message: l.deleteSpecialistConfirm(s.displayName), confirm: l.delete, danger: true)) return;
    final res = await sl<StaffRepository>().remove(s.id, reassignToId: reassignTo);
    if (!mounted) return;
    res.fold((f) => showMessage(context, errorText(l, f)), (_) {
      showMessage(context, l.deleted);
      _cubit.reload(quiet: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final me = context.select((SessionCubit c) => c.state.me);
    final body = BlocBuilder<LoadCubit<List<StaffMember>>, LoadState<List<StaffMember>>>(
      bloc: _cubit,
      builder: (context, state) => switch (state) {
        Loading() => const LoadingView(),
        LoadFailed(:final failure) => ErrorView(failure: failure, onRetry: _cubit.reload),
        Loaded(:final data) when data.isEmpty => EmptyView(icon: Icons.groups_outlined, title: l.noStaffYet,
            action: FilledButton.icon(onPressed: _add, icon: const Icon(Icons.person_add), label: Text(l.addSpecialist))),
        Loaded(:final data) => RefreshIndicator(
            onRefresh: () => _cubit.reload(quiet: true),
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              itemCount: data.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final s = data[i];
                final isMe = s.id == me?.id;
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        onTap: () => _act(_Act.details, s, data),
                        leading: AppAvatar(userId: s.id, name: s.displayName, hasPhoto: s.hasPhoto, version: s.photoVersion),
                        title: Text(s.displayName + (isMe ? ' (${l.you})' : '')),
                        subtitle: Text('${roleLabel(l, s.role, isAdmin: s.isAdmin, isMainAdmin: s.isMainAdmin)} · ${l.childrenCount(s.childrenCount)}'
                            '${s.isHidden ? ' · ${l.hiddenAccount}' : ''}'),
                        trailing: PopupMenuButton<_Act>(
                          tooltip: l.actions,
                          onSelected: (a) => _act(a, s, data),
                          itemBuilder: (_) => [
                            PopupMenuItem(value: _Act.details, child: Text(l.details)),
                            if (!s.isMainAdmin && s.role == 'specialist')
                              PopupMenuItem(value: s.isAdmin ? _Act.revoke : _Act.grant, child: Text(s.isAdmin ? l.revokeAdmin : l.grantAdmin)),
                            if (!isMe) PopupMenuItem(value: _Act.reset, child: Text(l.resetPassword)),
                            PopupMenuItem(value: _Act.devices, child: Text(l.connectedDevices)),
                            if (!isMe && (!s.isMainAdmin || (me?.isPlatform ?? false)))
                              PopupMenuItem(value: _Act.delete, child: Text(l.delete, style: TextStyle(color: Theme.of(context).colorScheme.error))),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      },
    );
    return Scaffold(
      appBar: widget.embedded ? null : AppBar(title: Text(l.navStaff)),
      floatingActionButton: FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.person_add), label: Text(l.addSpecialist)),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [const SectionHint(section: 'staff'), Expanded(child: body)]),
    );
  }
}

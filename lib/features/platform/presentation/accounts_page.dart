import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/locator.dart';
import '../../../core/errors/error_text.dart';
import '../../../core/state/load_cubit.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/credentials_card.dart';
import '../../../core/widgets/states.dart';
import '../../profile/presentation/profile_view.dart';
import '../../staff/presentation/create_staff_page.dart';
import '../data/platform_repository.dart';

enum _AccAct { reset, toggle }

/// Every account on the platform (hidden ones included): search, reset password, enable/disable, and add a
/// specialist to an active center. Phase 8: accounts no longer move between centers, and the owner does not
/// create or open children (their records belong to the center).
class AccountsPage extends StatefulWidget {
  const AccountsPage({super.key});

  @override
  State<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends State<AccountsPage> {
  final _search = TextEditingController();
  String? _role;
  Timer? _debounce;
  late final LoadCubit<List<PlatformAccount>> _cubit = LoadCubit(() => sl<PlatformRepository>().accounts(q: _search.text, role: _role));

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _cubit.close();
    super.dispose();
  }

  Future<CenterInfo?> _pickCenter() async {
    final l = context.l;
    final res = await sl<PlatformRepository>().centers();
    if (!mounted) return null;
    // Only active centers take new accounts; a suspended center is listed on the Centers page.
    final centers = res.fold((f) {
      showMessage(context, errorText(l, f));
      return <CenterInfo>[];
    }, (c) => c.where((x) => x.status == 'active').toList());
    if (!mounted) return null;
    if (centers.isEmpty) {
      showMessage(context, l.noActiveCenters);
      return null;
    }
    if (centers.length == 1) return centers.first;
    return showDialog<CenterInfo>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l.chooseCenter),
        children: [
          Padding(padding: const EdgeInsets.fromLTRB(24, 0, 24, 8), child: Text(l.centerCodeHint, style: Theme.of(ctx).textTheme.bodySmall)),
          for (final c in centers)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, c),
              child: ListTile(contentPadding: EdgeInsets.zero, title: Text(c.name), subtitle: Text('${l.centerCode}: ${c.code}')),
            ),
        ],
      ),
    );
  }

  Future<void> _addSpecialist() async {
    final center = await _pickCenter();
    if (center == null || !mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CreateStaffPage(centerId: center.id)));
    _cubit.reload(quiet: true);
  }

  Future<void> _act(_AccAct a, PlatformAccount acc) async {
    final l = context.l;
    final repo = sl<PlatformRepository>();
    switch (a) {
      case _AccAct.reset:
        if (!await confirmDialog(context, title: l.resetPassword, message: l.resetStaffPasswordConfirm(acc.displayName))) return;
        final res = await repo.resetPassword(acc.id);
        if (!mounted) return;
        res.fold((f) => showMessage(context, errorText(l, f)), (c) => showDialog<void>(
              context: context,
              builder: (ctx) => AlertDialog(
                content: SizedBox(width: 520, child: SingleChildScrollView(
                    child: CredentialsCard(title: l.newCredentials, name: acc.displayName, username: c.username, password: c.password))),
                actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l.close))],
              ),
            ));
      case _AccAct.toggle:
        final active = acc.status == 'active';
        if (!await confirmDialog(context, title: active ? l.disableAccount : l.enableAccount, message: acc.displayName, danger: active)) return;
        final res = await repo.setStatus(acc.id, !active);
        if (!mounted) return;
        res.fold((f) => showMessage(context, errorText(l, f)), (_) => _cubit.reload(quiet: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final roles = <String?, String>{
      null: l.all,
      'center_admin': l.roleCenterAdmin,
      'specialist': l.roleSpecialist,
      'child': l.roleChild,
    };
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(onPressed: _addSpecialist, icon: const Icon(Icons.person_add_alt), label: Text(l.addSpecialist)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: AppTextField(
              controller: _search,
              label: l.searchAccounts,
              prefixIcon: Icons.search,
              onChanged: (_) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 350), () => _cubit.reload(quiet: true));
              },
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(children: [
            for (final e in roles.entries)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoiceChip(
                  label: Text(e.value),
                  selected: _role == e.key,
                  onSelected: (_) {
                    setState(() => _role = e.key);
                    _cubit.reload(quiet: true);
                  },
                ),
              ),
          ]),
        ),
        Expanded(
          child: BlocBuilder<LoadCubit<List<PlatformAccount>>, LoadState<List<PlatformAccount>>>(
            bloc: _cubit,
            builder: (context, state) => switch (state) {
              Loading() => const LoadingView(),
              LoadFailed(:final failure) => ErrorView(failure: failure, onRetry: _cubit.reload),
              Loaded(:final data) when data.isEmpty => EmptyView(icon: Icons.person_search_outlined, title: l.noResults),
              Loaded(:final data) => ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                  itemCount: data.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final a = data[i];
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 720),
                        child: Card(
                          child: ListTile(
                            title: Text(a.displayName),
                            subtitle: Text([
                              a.username,
                              roleLabel(l, a.role, isMainAdmin: a.isMainAdmin),
                              if (a.centerName != null) a.centerName!,
                              if (a.isHidden) l.hiddenAccount,
                              if (a.status != 'active') l.disabled,
                            ].join(' · ')),
                            trailing: a.role == 'platform_owner'
                                ? null
                                : PopupMenuButton<_AccAct>(
                                    onSelected: (x) => _act(x, a),
                                    itemBuilder: (_) => [
                                      PopupMenuItem(value: _AccAct.reset, child: Text(l.resetPassword)),
                                      PopupMenuItem(value: _AccAct.toggle, child: Text(a.status == 'active' ? l.disableAccount : l.enableAccount)),
                                    ],
                                  ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
            },
          ),
        ),
      ]),
    );
  }
}

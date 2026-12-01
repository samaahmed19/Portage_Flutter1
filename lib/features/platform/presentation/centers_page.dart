import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/locator.dart';
import '../../../core/errors/error_text.dart';
import '../../../core/state/load_cubit.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/credentials_card.dart';
import '../../../core/widgets/states.dart';
import '../../staff/presentation/staff_page.dart';
import '../data/platform_repository.dart';
import 'create_center_page.dart';

enum _CenterAct { staff, toggle, backup }

class CentersPage extends StatefulWidget {
  const CentersPage({super.key});

  @override
  State<CentersPage> createState() => _CentersPageState();
}

class _CentersPageState extends State<CentersPage> {
  late final LoadCubit<List<CenterInfo>> _cubit = LoadCubit(() => sl<PlatformRepository>().centers());

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _add() async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const CreateCenterPage()));
    if (ok == true) _cubit.reload(quiet: true);
  }

  Future<void> _act(_CenterAct a, CenterInfo c) async {
    final l = context.l;
    final repo = sl<PlatformRepository>();
    switch (a) {
      case _CenterAct.staff:
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => StaffPage(centerId: c.id, embedded: false)));
        _cubit.reload(quiet: true);
      case _CenterAct.toggle:
        final msg = c.active ? l.suspendCenterConfirm(c.name) : l.activateCenterConfirm(c.name);
        if (!await confirmDialog(context, title: c.active ? l.suspendCenter : l.activateCenter, message: msg, danger: c.active)) return;
        final res = await repo.setCenterStatus(c.id, !c.active);
        if (!mounted) return;
        res.fold((f) => showMessage(context, errorText(l, f)), (_) => _cubit.reload(quiet: true));
      case _CenterAct.backup:
        if (!await confirmDialog(context, title: l.resetBackupAdmin, message: l.resetBackupAdminConfirm)) return;
        final res = await repo.resetBackupAdmin(c.id);
        if (!mounted) return;
        res.fold((f) => showMessage(context, errorText(l, f)), (cred) => showDialog<void>(
              context: context,
              builder: (ctx) => AlertDialog(
                content: SizedBox(width: 520, child: SingleChildScrollView(child: CredentialsCard(
                    title: l.backupAdminAccount, name: c.name, username: cred.username, password: cred.password, note: l.backupAdminNote, shownOnce: true))),
                actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l.close))],
              ),
            ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.add_business_outlined), label: Text(l.addCenter)),
      body: BlocBuilder<LoadCubit<List<CenterInfo>>, LoadState<List<CenterInfo>>>(
        bloc: _cubit,
        builder: (context, state) => switch (state) {
          Loading() => const LoadingView(),
          LoadFailed(:final failure) => ErrorView(failure: failure, onRetry: _cubit.reload),
          Loaded(:final data) when data.isEmpty => EmptyView(icon: Icons.apartment_outlined, title: l.noCentersYet,
              action: FilledButton.icon(onPressed: _add, icon: const Icon(Icons.add_business_outlined), label: Text(l.addCenter))),
          Loaded(:final data) => RefreshIndicator(
              onRefresh: () => _cubit.reload(quiet: true),
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                itemCount: data.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final c = data[i];
                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: Card(
                        child: ListTile(
                          onTap: () => _act(_CenterAct.staff, c),
                          leading: Icon(Icons.apartment_outlined, color: c.active ? Theme.of(context).colorScheme.primary : Theme.of(context).disabledColor),
                          title: Text(c.name),
                          subtitle: Text('${l.centerCode}: ${c.code} · ${l.staffCount(c.staffCount)} · ${l.childrenCount(c.childrenCount)}'
                              '${c.active ? '' : ' · ${l.suspended}'}'),
                          trailing: PopupMenuButton<_CenterAct>(
                            onSelected: (a) => _act(a, c),
                            itemBuilder: (_) => [
                              PopupMenuItem(value: _CenterAct.staff, child: Text(l.navStaff)),
                              PopupMenuItem(value: _CenterAct.toggle, child: Text(c.active ? l.suspendCenter : l.activateCenter)),
                              PopupMenuItem(value: _CenterAct.backup, child: Text(l.resetBackupAdmin)),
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
      ),
    );
  }
}

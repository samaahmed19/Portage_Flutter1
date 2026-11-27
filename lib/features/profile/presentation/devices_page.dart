import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/locator.dart';
import '../../../core/errors/error_text.dart';
import '../../../core/state/load_cubit.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/states.dart';
import '../data/account_target.dart';
import '../data/profile_models.dart';
import '../data/profile_repository.dart';

/// Connected devices of an account: sign out one device, or all the others.
class DevicesPage extends StatefulWidget {
  const DevicesPage({super.key, required this.target, this.title});

  final AccountTarget target;
  final String? title;

  @override
  State<DevicesPage> createState() => _DevicesPageState();
}

class _DevicesPageState extends State<DevicesPage> {
  late final LoadCubit<List<SessionInfo>> _cubit = LoadCubit(() => sl<ProfileRepository>().sessions(widget.target));

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _revoke(SessionInfo s) async {
    final l = context.l;
    if (!await confirmDialog(context, title: l.signOutDevice, message: l.signOutDeviceConfirm, confirm: l.signOut, danger: true)) return;
    final res = await sl<ProfileRepository>().revokeSession(widget.target, s.id);
    if (!mounted) return;
    res.fold((f) => showMessage(context, errorText(l, f)), (_) => _cubit.reload(quiet: true));
  }

  Future<void> _revokeAll() async {
    final l = context.l;
    final msg = widget.target.isMe ? l.signOutOthersConfirm : l.signOutAllConfirm;
    if (!await confirmDialog(context, title: l.signOutAll, message: msg, confirm: l.signOut, danger: true)) return;
    final res = await sl<ProfileRepository>().revokeAll(widget.target);
    if (!mounted) return;
    res.fold((f) => showMessage(context, errorText(l, f)), (_) {
      showMessage(context, l.done);
      _cubit.reload(quiet: true);
    });
  }

  IconData _icon(String? platform) => switch (platform) {
        'android' || 'ios' => Icons.smartphone,
        'web' => Icons.language,
        'windows' || 'macos' || 'linux' => Icons.computer,
        _ => Icons.devices_other,
      };

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title == null ? l.connectedDevices : '${l.connectedDevices} · ${widget.title}')),
      body: BlocBuilder<LoadCubit<List<SessionInfo>>, LoadState<List<SessionInfo>>>(
        bloc: _cubit,
        builder: (context, state) => switch (state) {
          Loading() => const LoadingView(),
          LoadFailed(:final failure) => ErrorView(failure: failure, onRetry: _cubit.reload),
          Loaded(:final data) when data.isEmpty => EmptyView(icon: Icons.devices_outlined, title: l.noDevices),
          Loaded(:final data) => ListView(padding: const EdgeInsets.all(16), children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (final s in data)
                      Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: Icon(_icon(s.platform)),
                          title: Text([s.deviceName ?? l.unknownDevice, if (s.current) '(${l.thisDevice})'].join(' ')),
                          subtitle: Text('${l.lastActive}: ${formatDateTime(l, s.lastSeenAt)}${s.ip == null ? '' : '  ·  ${s.ip}'}'),
                          trailing: (s.current || widget.target.sessionPath(s.id) == null)
                              ? null
                              : IconButton(tooltip: l.signOut, icon: const Icon(Icons.logout), onPressed: () => _revoke(s)),
                        ),
                      ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _revokeAll,
                      icon: const Icon(Icons.phonelink_erase_outlined),
                      label: Text(widget.target.isMe ? l.signOutOthers : l.signOutAll),
                    ),
                  ]),
                ),
              ),
            ]),
        },
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/config/api_config.dart';
import '../../../core/di/locator.dart';
import '../../../core/errors/error_text.dart';
import '../../../core/session/session_cubit.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/brand.dart';
import '../../../core/widgets/password_field.dart';
import '../../../core/widgets/password_mascot.dart';
import '../../../core/widgets/preferences_buttons.dart';
import '../../../core/widgets/states.dart';
import '../../about/dev_team_page.dart';

/// One sign-in box for everybody: username, or a phone/email enabled on the account.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  late final _identifier = TextEditingController(text: sl<SessionCubit>().lastIdentifier ?? '');
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final res = await context.read<SessionCubit>().login(_identifier.text, _password.text);
    if (!mounted) return;
    res.fold((f) => setState(() {
          _busy = false;
          _error = errorText(context.l, f);
        }), (_) {});
  }

  Future<void> _guest() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final res = await context.read<SessionCubit>().guest();
    if (!mounted) return;
    res.fold((f) => setState(() {
          _busy = false;
          _error = errorText(context.l, f);
        }), (_) {});
  }

  Future<void> _serverAddress() async {
    final config = sl<ApiConfig>();
    final ctrl = TextEditingController(text: config.baseUrl);
    final l = context.l;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.serverAddress),
        content: SizedBox(
          width: 420,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ExplainNote(text: l.serverAddressHelp),
            const SizedBox(height: 12),
            AppTextField(controller: ctrl, label: l.serverAddress, forceLtr: true, keyboardType: TextInputType.url, enabled: !config.isLockedByBuild),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
          if (!config.isLockedByBuild) FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l.save)),
        ],
      ),
    );
    if (saved == true) await config.save(ctrl.text);
    ctrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final expired = context.select((SessionCubit c) => c.state.expired);
    return Scaffold(
      appBar: AppBar(actions: [
        const LanguageButton(),
        const ThemeButton(),
        IconButton(tooltip: l.serverAddress, onPressed: _serverAddress, icon: const Icon(Icons.dns_outlined)),
        const SizedBox(width: 8),
      ]),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                // One bear for the sign-in form, above the fields (as in CS Gawda).
                child: PasswordMascotScope(
                  showMascot: false,
                  child: Form(
                  key: _form,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const BrandHeader(),
                    const SizedBox(height: 16),
                    Center(child: PasswordMascotScope.mascot(size: 120)),
                    const SizedBox(height: 16),
                    if (expired) ...[ExplainNote(text: l.sessionEndedNote, icon: Icons.logout), const SizedBox(height: 16)],
                    AppTextField(
                      controller: _identifier,
                      label: l.loginIdentifier,
                      helper: l.loginIdentifierHelp,
                      prefixIcon: Icons.person_outline,
                      forceLtr: true,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.username],
                      validator: (v) => (v == null || v.trim().length < 2) ? l.fieldRequired : null,
                    ),
                    const SizedBox(height: 16),
                    PasswordField(
                      controller: _password,
                      label: l.password,
                      showLabel: l.showPassword,
                      hideLabel: l.hidePassword,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      onSubmitted: (_) => _submit(),
                      validator: (v) => (v == null || v.isEmpty) ? l.fieldRequired : null,
                    ),
                    const SizedBox(height: 20),
                    FormErrorBar(message: _error),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(l.signIn),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _guest,
                      icon: const Icon(Icons.travel_explore_outlined),
                      label: Text(l.exploreAsGuest),
                    ),
                    const SizedBox(height: 4),
                    Text(l.exploreAsGuestHelp, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 16),
                    Text(l.forgotPasswordHint, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 12),
                    const Center(child: PoweredBy()),
                  ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

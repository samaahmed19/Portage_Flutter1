import 'package:flutter/material.dart';

import '../../../core/di/locator.dart';
import '../../../core/errors/error_text.dart';
import '../../../core/session/session_cubit.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/password_field.dart';
import '../../../core/widgets/password_mascot.dart';
import '../../../core/widgets/states.dart';
import '../data/profile_repository.dart';

/// Change your own password. This device stays signed in; other devices are signed out.
Future<void> showChangePasswordDialog(BuildContext context) => showDialog<void>(context: context, builder: (_) => const _ChangePasswordDialog());

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    final l = context.l;
    setState(() {
      _busy = true;
      _error = null;
    });
    final res = await sl<ProfileRepository>().changePassword(_current.text, _next.text);
    if (!mounted) return;
    res.fold((f) => setState(() {
          _busy = false;
          _error = errorText(l, f);
        }), (_) {
      sl<SessionCubit>().refreshMe();
      Navigator.pop(context);
      showMessage(context, l.passwordChanged);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return AlertDialog(
      title: Text(l.changePassword),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _form,
          // One bear above the three password fields.
          child: PasswordMascotScope(
            size: 84,
            child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              PasswordField(controller: _current, label: l.currentPassword, showLabel: l.showPassword, hideLabel: l.hidePassword,
                  validator: (v) => (v ?? '').isEmpty ? l.fieldRequired : null),
              const SizedBox(height: 12),
              PasswordField(controller: _next, label: l.newPassword, showLabel: l.showPassword, hideLabel: l.hidePassword,
                  validator: (v) => (v ?? '').length < 8 ? l.errWeakPassword : null),
              const SizedBox(height: 12),
              PasswordField(controller: _confirm, label: l.confirmPassword, showLabel: l.showPassword, hideLabel: l.hidePassword,
                  validator: (v) => v != _next.text ? l.passwordsDontMatch : null, onSubmitted: (_) => _save()),
              const SizedBox(height: 12),
              FormErrorBar(message: _error),
              ExplainNote(text: l.changePasswordNote),
            ]),
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(onPressed: _busy ? null : _save, child: Text(l.save)),
      ],
    );
  }
}

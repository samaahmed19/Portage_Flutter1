import 'package:flutter/material.dart';

import '../../../core/di/locator.dart';
import '../../../core/errors/error_text.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/celebration.dart';
import '../../../core/widgets/credentials_card.dart';
import '../../../core/widgets/form_stepper.dart';
import '../../../core/widgets/password_field.dart';
import '../../../core/widgets/states.dart';
import '../../../core/utils/username_input.dart';
import '../data/platform_repository.dart';

/// New center: center details → main admin. The hidden backup admin is created automatically
/// and its password is shown once on the result screen.
class CreateCenterPage extends StatefulWidget {
  const CreateCenterPage({super.key});

  @override
  State<CreateCenterPage> createState() => _CreateCenterPageState();
}

class _CreateCenterPageState extends State<CreateCenterPage> {
  final _name = TextEditingController();
  final _code = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _adminName = TextEditingController();
  final _adminUsername = TextEditingController();
  final _adminPassword = TextEditingController();
  CreatedCenter? _created;

  @override
  void dispose() {
    for (final c in [_name, _code, _phone, _address, _adminName, _adminUsername, _adminPassword]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<String?> _create() async {
    final l = context.l;
    final res = await sl<PlatformRepository>().createCenter(
      name: _name.text,
      code: _code.text,
      phone: _phone.text,
      address: _address.text,
      adminName: _adminName.text,
      adminUsername: _adminUsername.text,
      adminPassword: _adminPassword.text,
    );
    return res.fold((f) {
      if (f.code == 'DUPLICATE_VALUE' && f.fields.containsKey('code')) return l.centerCodeTaken;
      if (f.code == 'DUPLICATE_VALUE' && f.fields.containsKey('username')) return l.usernameTaken;
      return errorText(l, f);
    }, (c) {
      setState(() => _created = c);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) celebrate(context, key: 'center-${c.center.id}');
      });
      return null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = _created;
    if (c != null) {
      return Scaffold(
        appBar: AppBar(title: Text(l.centerCreated)),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                CredentialsCard(title: l.mainAdminAccount, name: c.center.name, username: c.mainAdmin.username, password: c.mainAdmin.password,
                    shownOnce: _adminPassword.text.isEmpty),
                const SizedBox(height: 16),
                CredentialsCard(title: l.backupAdminAccount, name: c.center.name, username: c.backupAdmin.username, password: c.backupAdmin.password,
                    note: l.backupAdminNote, shownOnce: true),
                const SizedBox(height: 16),
                FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l.done)),
              ]),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(l.addCenter)),
      body: FormStepper(
        finishLabel: l.createCenter,
        onFinish: _create,
        steps: [
          FormStepItem(
            title: l.stepCenter,
            icon: Icons.apartment_outlined,
            child: Column(children: [
              AppTextField(controller: _name, label: l.centerName, required: true, requiredMark: l.required, autofocus: true,
                  validator: (v) => (v ?? '').trim().length < 2 ? l.fieldRequired : null),
              const SizedBox(height: 12),
              AppTextField(controller: _code, label: l.centerCode, helper: l.centerCodeHelp, required: true, requiredMark: l.required, forceLtr: true,
                  validator: (v) => RegExp(r'^[a-z0-9][a-z0-9-]{1,29}$').hasMatch((v ?? '').trim().toLowerCase()) ? null : l.invalidCenterCode),
              const SizedBox(height: 12),
              AppTextField(controller: _phone, label: l.kindPhone, optionalMark: l.optional, forceLtr: true, keyboardType: TextInputType.phone),
              const SizedBox(height: 12),
              AppTextField(controller: _address, label: l.address, optionalMark: l.optional, maxLines: 2),
            ]),
          ),
          FormStepItem(
            title: l.stepMainAdmin,
            icon: Icons.admin_panel_settings_outlined,
            child: Column(children: [
              ExplainNote(text: l.mainAdminHelp),
              const SizedBox(height: 12),
              AppTextField(controller: _adminName, label: l.name, required: true, requiredMark: l.required,
                  validator: (v) => (v ?? '').trim().length < 2 ? l.fieldRequired : null),
              const SizedBox(height: 12),
              AppTextField(controller: _adminUsername, label: l.username, optionalMark: l.optional, forceLtr: true, inputFormatters: const [UsernameInputFormatter()], helper: l.adminUsernameHelp,
                  validator: (v) => (v ?? '').trim().isEmpty || RegExp(r'^[a-z0-9][a-z0-9._-]{2,39}$').hasMatch(v!.trim().toLowerCase()) ? null : l.invalidUsername),
              const SizedBox(height: 12),
              PasswordField(controller: _adminPassword, label: l.password, showLabel: l.showPassword, hideLabel: l.hidePassword,
                  validator: (v) => (v ?? '').isEmpty || v!.length >= 8 ? null : l.errWeakPassword),
            ]),
          ),
        ],
      ),
    );
  }
}

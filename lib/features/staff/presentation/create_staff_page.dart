import 'package:flutter/material.dart';

import '../../../core/widgets/draft_controller.dart';
import '../../../core/di/locator.dart';
import '../../../core/errors/error_text.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/credentials_card.dart';
import '../../../core/widgets/form_stepper.dart';
import '../../../core/widgets/password_field.dart';
import '../../../core/widgets/states.dart';
import '../../../core/utils/username_input.dart';
import '../data/staff_repository.dart';

/// Add a specialist: name and contacts → sign-in (username/password optional, generated when empty).
class CreateStaffPage extends StatefulWidget {
  const CreateStaffPage({super.key, this.centerId});

  /// Platform owner only: the center to add to.
  final String? centerId;

  @override
  State<CreateStaffPage> createState() => _CreateStaffPageState();
}

class _CreateStaffPageState extends State<CreateStaffPage> {
  // Drafts (from CS Gawda); the password is never kept.
  final _name = DraftController('staff.create.name');
  final _phone = DraftController('staff.create.phone');
  final _email = DraftController('staff.create.email');
  final _username = DraftController('staff.create.username');
  final _password = TextEditingController();
  bool _isAdmin = false;
  CreatedStaff? _created;

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _username, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<String?> _create() async {
    final l = context.l;
    final res = await sl<StaffRepository>().create(
      displayName: _name.text,
      username: _username.text,
      password: _password.text,
      phone: _phone.text,
      email: _email.text,
      isAdmin: _isAdmin,
      centerId: widget.centerId,
    );
    return res.fold((f) => f.fields.containsKey('username') && f.code == 'DUPLICATE_VALUE' ? l.usernameTaken : errorText(l, f), (c) {
      DraftController.clearAll();
      setState(() => _created = c);
      return null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final created = _created;
    if (created != null) {
      return Scaffold(
        appBar: AppBar(title: Text(l.specialistAdded)),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                CredentialsCard(
                  title: l.specialistAccountTitle,
                  name: created.staff.displayName,
                  username: created.credentials.username,
                  password: created.credentials.password,
                  shownOnce: _password.text.isEmpty,
                ),
                if (created.loginConflicts.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  ExplainNote(text: l.loginConflicts(created.loginConflicts.join(l.listSeparator)), icon: Icons.info_outline),
                ],
                const SizedBox(height: 16),
                FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l.done)),
              ]),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(l.addSpecialist)),
      body: FormStepper(
        finishLabel: l.createAccount,
        onFinish: _create,
        steps: [
          FormStepItem(
            title: l.stepBasic,
            icon: Icons.badge_outlined,
            child: Column(children: [
              AppTextField(
                controller: _name,
                label: l.name,
                required: true,
                requiredMark: l.required,
                autofocus: true,
                validator: (v) => (v == null || v.trim().length < 2) ? l.fieldRequired : null,
              ),
              const SizedBox(height: 12),
              AppTextField(controller: _phone, label: l.kindPhone, optionalMark: l.optional, forceLtr: true, keyboardType: TextInputType.phone,
                  validator: (v) => (v ?? '').trim().isEmpty || (v ?? '').replaceAll(RegExp(r'\D'), '').length >= 8 ? null : l.invalidPhone),
              const SizedBox(height: 12),
              AppTextField(controller: _email, label: l.kindEmail, optionalMark: l.optional, forceLtr: true, keyboardType: TextInputType.emailAddress,
                  validator: (v) => (v ?? '').trim().isEmpty || RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(v!.trim()) ? null : l.invalidEmail),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l.giveAdminRights),
                subtitle: Text(l.giveAdminRightsHelp),
                value: _isAdmin,
                onChanged: (v) => setState(() => _isAdmin = v),
              ),
            ]),
          ),
          FormStepItem(
            title: l.stepSignIn,
            icon: Icons.key_outlined,
            child: Column(children: [
              ExplainNote(text: l.staffCredentialsHelp),
              const SizedBox(height: 12),
              AppTextField(
                controller: _username,
                label: l.username,
                optionalMark: l.optional,
                forceLtr: true,
                inputFormatters: const [UsernameInputFormatter()],
                validator: (v) => (v ?? '').trim().isEmpty || RegExp(r'^[a-z0-9][a-z0-9._-]{2,39}$').hasMatch(v!.trim().toLowerCase()) ? null : l.invalidUsername,
              ),
              const SizedBox(height: 12),
              PasswordField(controller: _password, label: l.password, showLabel: l.showPassword, hideLabel: l.hidePassword,
                  validator: (v) => (v ?? '').isEmpty || v!.length >= 8 ? null : l.errWeakPassword),
            ]),
          ),
        ],
      ),
    );
  }
}

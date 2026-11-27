import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/di/locator.dart';
import '../../../core/errors/error_text.dart';
import '../../../core/session/session_cubit.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/celebration.dart';
import '../../../core/widgets/form_stepper.dart';
import '../../../core/widgets/states.dart';
import '../data/account_target.dart';
import '../data/profile_models.dart';
import '../data/profile_repository.dart';
import 'contacts_editor.dart';

/// Edits a profile as a stepper. For a child (filled by the guardian or the specialist):
/// child data → guardian → contacts → photo. For staff: name → contacts → photo (own account only).
class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key, required this.target, required this.profile});

  final AccountTarget target;
  final Profile profile;

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  late final Profile _p = widget.profile;
  late final ChildInfo? _c = widget.profile.child;
  late final _displayName = TextEditingController(text: _p.displayName);
  late final _fullName = TextEditingController(text: _c?.fullName ?? '');
  late final _nameEn = TextEditingController(text: _c?.nameEn ?? '');
  late final _guardianName = TextEditingController(text: _c?.guardianName ?? '');
  late final _guardianRelation = TextEditingController(text: _c?.guardianRelation ?? '');
  late final _address = TextEditingController(text: _c?.address ?? '');
  late final _notes = TextEditingController(text: _c?.notes ?? '');
  late final List<ContactDraft> _contacts = _p.contacts.map(ContactDraft.from).toList();
  late String? _birthDate = _c?.birthDate;
  late String? _gender = _c?.gender;
  Uint8List? _newPhoto;
  late bool _hasPhoto = _p.hasPhoto;
  late int _photoVersion = _p.photoVersion;
  Profile? _latest;

  @override
  void dispose() {
    for (final c in [_displayName, _fullName, _nameEn, _guardianName, _guardianRelation, _address, _notes]) {
      c.dispose();
    }
    for (final d in _contacts) {
      d.dispose();
    }
    super.dispose();
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final initial = DateTime.tryParse(_birthDate ?? '') ?? DateTime(now.year - 3, now.month);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 18),
      lastDate: now,
    );
    if (picked != null) {
      setState(() => _birthDate = '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}');
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final l = context.l;
    final file = await ImagePicker().pickImage(source: source, maxWidth: 1024, maxHeight: 1024, imageQuality: 85);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (bytes.length > 2 * 1024 * 1024) {
      if (mounted) showMessage(context, l.errFileTooLarge);
      return;
    }
    final res = await sl<ProfileRepository>().uploadPhoto(widget.target, bytes, file.name.isEmpty ? 'photo.jpg' : file.name);
    if (!mounted) return;
    res.fold((f) => showMessage(context, errorText(l, f)), (p) {
      setState(() {
        _newPhoto = bytes;
        _hasPhoto = p.hasPhoto;
        _photoVersion = p.photoVersion;
        _latest = p;
      });
      // Every avatar of the signed-in account refreshes at once (photo version bump).
      if (widget.target.isMe) sl<SessionCubit>().refreshMe();
    });
  }

  Future<String?> _save() async {
    final l = context.l;
    final repo = sl<ProfileRepository>();
    final body = <String, dynamic>{
      if (_c == null) 'displayName': _displayName.text.trim(),
      if (_c != null)
        'child': {
          'fullName': _fullName.text.trim(),
          'nameEn': _nameEn.text.trim(),
          if (_birthDate != null) 'birthDate': _birthDate,
          if (_gender != null) 'gender': _gender,
          'guardianName': _guardianName.text.trim(),
          'guardianRelation': _guardianRelation.text.trim(),
          'address': _address.text.trim(),
          'notes': _notes.text.trim(),
        },
    };
    final wasComplete = _c?.profileComplete ?? true;
    final updated = await repo.update(widget.target, body);
    final failure = updated.fold((f) => f, (_) => null);
    if (failure != null) return errorText(l, failure);
    final withContacts = await repo.replaceContacts(widget.target, _contacts.map((d) => d.toContact()).toList());
    return withContacts.fold((f) => errorText(l, f), (p) {
      if (!mounted) return null;
      if (widget.target.isMe) sl<SessionCubit>().refreshMe();
      if (p.loginConflicts.isNotEmpty) {
        showMessage(context, l.loginConflicts(p.loginConflicts.join(l.listSeparator)));
      } else {
        showMessage(context, l.saved);
      }
      if (!wasComplete && (p.child?.profileComplete ?? false)) celebrate(context, key: 'profile-complete-${p.id}');
      Navigator.of(context).pop(p);
      return null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final isChild = _c != null;
    final photoStep = FormStepItem(
      title: l.stepPhoto,
      icon: Icons.photo_camera_outlined,
      child: Column(children: [
        Center(
          child: _newPhoto != null
              ? CircleAvatar(radius: 64, backgroundImage: MemoryImage(_newPhoto!))
              : AppAvatar(userId: _p.id, name: isChild ? _fullName.text : _displayName.text, hasPhoto: _hasPhoto, version: _photoVersion, radius: 64),
        ),
        const SizedBox(height: 16),
        Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
          FilledButton.tonalIcon(onPressed: () => _pickPhoto(ImageSource.gallery), icon: const Icon(Icons.photo_library_outlined), label: Text(l.chooseFromDevice)),
          OutlinedButton.icon(onPressed: () => _pickPhoto(ImageSource.camera), icon: const Icon(Icons.photo_camera_outlined), label: Text(l.takePhoto)),
        ]),
        const SizedBox(height: 16),
        ExplainNote(text: l.photoHelp),
      ]),
    );

    final contactsStep = FormStepItem(
      title: l.stepContacts,
      icon: Icons.contact_phone_outlined,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ExplainNote(text: isChild ? l.childContactsHelp : l.staffContactsHelp),
        const SizedBox(height: 12),
        ContactsEditor(drafts: _contacts, onChanged: () => setState(() {})),
      ]),
    );

    final steps = isChild
        ? [
            FormStepItem(
              title: l.stepChildData,
              icon: Icons.child_care_outlined,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                AppTextField(
                  controller: _fullName,
                  label: l.childName,
                  required: true,
                  requiredMark: l.required,
                  validator: (v) => (v == null || v.trim().length < 2) ? l.fieldRequired : null,
                ),
                const SizedBox(height: 12),
                AppTextField(controller: _nameEn, label: l.childNameEn, optionalMark: l.optional, forceLtr: true),
                const SizedBox(height: 12),
                InputDecorator(
                  decoration: InputDecoration(labelText: l.birthDate, prefixIcon: const Icon(Icons.event_outlined)),
                  child: InkWell(
                    onTap: _pickBirthDate,
                    child: Text(_birthDate ?? l.chooseDate, textDirection: TextDirection.ltr),
                  ),
                ),
                const SizedBox(height: 16),
                Text(l.gender, style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  emptySelectionAllowed: true,
                  segments: [
                    ButtonSegment(value: 'male', label: Text(l.genderMale), icon: const Icon(Icons.boy)),
                    ButtonSegment(value: 'female', label: Text(l.genderFemale), icon: const Icon(Icons.girl)),
                  ],
                  selected: {if (_gender != null) _gender!},
                  onSelectionChanged: (s) => setState(() => _gender = s.isEmpty ? null : s.first),
                ),
              ]),
            ),
            FormStepItem(
              title: l.stepGuardian,
              icon: Icons.family_restroom_outlined,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                AppTextField(controller: _guardianName, label: l.guardianName),
                const SizedBox(height: 12),
                AppTextField(controller: _guardianRelation, label: l.guardianRelation, hint: l.guardianRelationHint),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  for (final r in [l.relationMother, l.relationFather, l.relationGrandparent, l.relationSibling])
                    ActionChip(label: Text(r), onPressed: () => setState(() => _guardianRelation.text = r)),
                ]),
                const SizedBox(height: 12),
                AppTextField(controller: _address, label: l.address, maxLines: 2),
                const SizedBox(height: 12),
                AppTextField(controller: _notes, label: l.notes, maxLines: 4, optionalMark: l.optional),
              ]),
            ),
            contactsStep,
            if (widget.target.photoPath != null) photoStep,
          ]
        : [
            FormStepItem(
              title: l.stepBasic,
              icon: Icons.badge_outlined,
              child: AppTextField(
                controller: _displayName,
                label: l.name,
                required: true,
                requiredMark: l.required,
                validator: (v) => (v == null || v.trim().isEmpty) ? l.fieldRequired : null,
              ),
            ),
            contactsStep,
            if (widget.target.photoPath != null) photoStep,
          ];

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        // A photo uploaded on the way still counts if the person leaves without saving.
        if (didPop && result == null && _latest != null && widget.target.isMe) sl<SessionCubit>().refreshMe();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l.editProfile)),
        body: FormStepper(finishLabel: l.save, onFinish: _save, steps: steps),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../../core/share/share_actions.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/info_rows.dart';
import '../../../l10n/app_localizations.dart';
import '../data/profile_models.dart';

String contactKindLabel(AppLocalizations l, String kind) => switch (kind) {
      'phone' => l.kindPhone,
      'email' => l.kindEmail,
      'whatsapp' => l.kindWhatsapp,
      'facebook' => l.kindFacebook,
      'instagram' => l.kindInstagram,
      'telegram' => l.kindTelegram,
      'website' => l.kindWebsite,
      _ => l.kindOther,
    };

String missingFieldLabel(AppLocalizations l, String f) => switch (f) {
      'guardianName' => l.guardianName,
      'guardianRelation' => l.guardianRelation,
      'birthDate' => l.birthDate,
      'gender' => l.gender,
      'phone' => l.kindPhone,
      _ => f,
    };

String genderLabel(AppLocalizations l, String? g) => switch (g) {
      'male' => l.genderMale,
      'female' => l.genderFemale,
      _ => '',
    };

String roleLabel(AppLocalizations l, String role, {bool isAdmin = false, bool isMainAdmin = false}) {
  if (isMainAdmin) return l.roleMainAdmin;
  return switch (role) {
    'platform_owner' => l.rolePlatformOwner,
    'center_admin' => l.roleCenterAdmin,
    'specialist' => isAdmin ? l.roleSpecialistAdmin : l.roleSpecialist,
    _ => l.roleChild,
  };
}

/// A full profile (child or staff) in one shareable card: edit / copy / screenshot / download / send / print.
class ProfileCard extends StatelessWidget {
  const ProfileCard({super.key, required this.profile, this.onEdit, this.actions = const {ShareAction.screenshot, ShareAction.download, ShareAction.print}});

  final Profile profile;
  final VoidCallback? onEdit;

  /// Phase 8: no copy or send under a profile; a specialist's card keeps download only.
  final Set<ShareAction> actions;

  String _text(AppLocalizations l) {
    final p = profile;
    final c = p.child;
    final lines = <String>[
      l.appName,
      '${l.name}: ${c?.fullName ?? p.displayName}',
      '${l.username}: ${p.username}',
      '${l.role}: ${roleLabel(l, p.role, isAdmin: p.isAdmin, isMainAdmin: p.isMainAdmin)}',
      if (c != null) ...[
        '${l.age}: ${formatAge(l, c.ageMonthsNow)}',
        if (c.birthDate != null) '${l.birthDate}: ${c.birthDate}',
        if (c.gender != null) '${l.gender}: ${genderLabel(l, c.gender)}',
        if (c.specialistName != null) '${l.specialist}: ${c.specialistName}',
        if (c.guardianName != null) '${l.guardianName}: ${c.guardianName} ${c.guardianRelation ?? ''}'.trim(),
        if (c.address != null) '${l.address}: ${c.address}',
      ],
      for (final ct in p.contacts) '${contactKindLabel(l, ct.kind)}: ${ct.value}',
    ];
    return lines.join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final p = profile;
    final c = p.child;
    return ShareableCard(
      shareText: _text(l),
      fileName: 'profile-${p.username}',
      onEdit: onEdit,
      actions: actions,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              AppAvatar(userId: p.id, name: c?.fullName ?? p.displayName, hasPhoto: p.hasPhoto, version: p.photoVersion, radius: 34),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(c?.fullName ?? p.displayName, style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                  Text(p.username, textDirection: TextDirection.ltr, style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 4),
                  Text(roleLabel(l, p.role, isAdmin: p.isAdmin, isMainAdmin: p.isMainAdmin), style: t.textTheme.labelLarge?.copyWith(color: t.colorScheme.primary)),
                ]),
              ),
            ]),
            const Divider(height: 28),
            if (c != null) ...[
              InfoRow(label: l.age, value: formatAge(l, c.ageMonthsNow), icon: Icons.cake_outlined),
              InfoRow(label: l.birthDate, value: c.birthDate ?? '', icon: Icons.event_outlined, ltr: true),
              InfoRow(label: l.gender, value: genderLabel(l, c.gender), icon: Icons.wc_outlined),
              InfoRow(label: l.specialist, value: c.specialistName ?? '', icon: Icons.medical_services_outlined),
              InfoRow(label: l.guardianName, value: c.guardianName ?? '', icon: Icons.family_restroom_outlined),
              InfoRow(label: l.guardianRelation, value: c.guardianRelation ?? '', icon: Icons.link_outlined),
              InfoRow(label: l.address, value: c.address ?? '', icon: Icons.home_outlined),
              if ((c.notes ?? '').isNotEmpty) InfoRow(label: l.notes, value: c.notes!, icon: Icons.notes_outlined),
            ],
            for (final ct in p.contacts)
              InfoRow(
                label: ct.label == null || ct.label!.isEmpty ? contactKindLabel(l, ct.kind) : '${contactKindLabel(l, ct.kind)} (${ct.label})',
                value: ct.value,
                icon: ct.loginEnabled ? Icons.key_outlined : Icons.alternate_email,
                ltr: true,
              ),
            if (p.contacts.isEmpty) InfoRow(label: l.contacts, value: '', icon: Icons.contact_phone_outlined),
            if (c != null && !c.profileComplete) ...[
              const SizedBox(height: 8),
              Text('${l.profileMissing}: ${c.missing.map((f) => missingFieldLabel(l, f)).join(l.listSeparator)}',
                  style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.tertiary)),
            ],
          ]),
        ),
      ),
    );
  }
}

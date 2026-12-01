import 'package:flutter/material.dart';

import '../share/share_actions.dart';
import '../utils/l10n_ext.dart';
import 'brand.dart';
import 'info_rows.dart';
import 'states.dart';

/// Sign-in details for a new or reset account, ready to copy, screenshot, download, send or print.
class CredentialsCard extends StatelessWidget {
  const CredentialsCard({
    super.key,
    required this.title,
    required this.name,
    required this.username,
    required this.password,
    this.note,
    this.shownOnce = false,
  });

  final String title;
  final String name;
  final String username;
  final String password;
  final String? note;
  final bool shownOnce;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final text = '${l.appName}\n$title\n${l.name}: $name\n${l.username}: $username\n${l.password}: $password';
    return ShareableCard(
      shareText: text,
      fileName: 'account-$username',
      actions: const {ShareAction.copy, ShareAction.download},
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const BrandMark(size: 40),
              const SizedBox(width: 12),
              Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
            ]),
            const SizedBox(height: 16),
            InfoRow(label: l.name, value: name, icon: Icons.badge_outlined),
            InfoRow(label: l.username, value: username, icon: Icons.person_outline, ltr: true, mono: true),
            InfoRow(label: l.password, value: password, icon: Icons.lock_outline, ltr: true, mono: true),
            const SizedBox(height: 12),
            ExplainNote(text: note ?? l.credentialsNote, icon: Icons.shield_outlined),
            if (shownOnce) ...[
              const SizedBox(height: 8),
              ExplainNote(text: l.shownOnceNote, icon: Icons.visibility_off_outlined),
            ],
          ]),
        ),
      ),
    );
  }
}

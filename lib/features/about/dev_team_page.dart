import 'package:flutter/material.dart';

import '../../core/utils/l10n_ext.dart';
import '../../core/widgets/info_rows.dart';

/// The people behind Smart Portage (names are data, shown in the current language).
class _Member {
  const _Member(this.ar, this.en, {this.id, this.dept});
  final String ar;
  final String en;
  final String? id;
  final String? dept;
  String name(String locale) => locale == 'ar' ? ar : en;
}

const _supervisor = _Member('د. ريهام حسين جبر', 'Dr. Reham Hussein Gabr');
const _coSupervisors = [_Member('م. محمود حماد', 'Eng. Mahmoud Hammad'), _Member('م. شيماء أنور', 'Eng. Shaimaa Anwar')];
const _team = [
  _Member('سما أحمد محمد عبد الكريم', 'Sama Ahmed Mohamed Abdelkarim', id: '23012612', dept: 'CS'),
  _Member('دينا رجب السيد', 'Dina Ragab Elsayed', id: '23014889', dept: 'CS'),
  _Member('نوران مشهور داهش', 'Nouran Mashhour Dahesh', id: '23016247', dept: 'CS'),
  _Member('مريم محمد عبد اللطيف عيطة', 'Mariam Mohamed Abdellatif Eita', id: '23012683', dept: 'CS'),
  _Member('دعاء هشام أحمد', 'Doaa Hesham Ahmed', id: '23013233', dept: 'CS'),
  _Member('كارل رامي سعد', 'Karl Ramy Saad', id: '23110164', dept: 'CS'),
  _Member('فادي فتحي بحيري', 'Fady Fathy Beheiry', id: '23014845', dept: 'IS'),
  _Member('محمد عادل عبده عبد اللطيف بدر', 'Mohamed Adel Abdo Abdellatif Badr', id: '23013272', dept: 'CS'),
];

class DevTeamPage extends StatelessWidget {
  const DevTeamPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    Widget person(_Member m, IconData icon, {String? sub}) => ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(backgroundColor: t.colorScheme.primaryContainer, child: Icon(icon, color: t.colorScheme.onPrimaryContainer)),
          title: Text(m.name(locale), style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
          subtitle: sub == null ? null : Text(sub),
        );
    return Scaffold(
      appBar: AppBar(title: Text(l.devTeam)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(l.appName, textAlign: TextAlign.center, style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, color: t.colorScheme.primary)),
              const SizedBox(height: 4),
              Text(l.devTeamIntro, textAlign: TextAlign.center, style: t.textTheme.bodyMedium),
              const SizedBox(height: 16),
              SectionCard(title: l.supervision, icon: Icons.school_outlined, children: [
                person(_supervisor, Icons.workspace_premium_outlined, sub: l.supervisor),
                for (final m in _coSupervisors) person(m, Icons.person_outline, sub: l.coSupervisor),
              ]),
              const SizedBox(height: 12),
              SectionCard(title: l.teamMembers, icon: Icons.groups_2_outlined, children: [
                for (final m in _team) person(m, Icons.code, sub: '${m.dept} · ${m.id}'),
              ]),
              const SizedBox(height: 12),
              Text(l.universityLine, textAlign: TextAlign.center, style: t.textTheme.bodySmall),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// "POWERED BY · Development team", under the navigation rail, at the bottom of sign-in and profile.
class PoweredBy extends StatelessWidget {
  const PoweredBy({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    void open() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const DevTeamPage()));
    if (compact) {
      return IconButton(tooltip: '${l.poweredBy} · ${l.devTeam}', onPressed: open, icon: const Icon(Icons.groups_2_outlined));
    }
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: open,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(l.poweredBy.toUpperCase(), style: t.textTheme.labelSmall?.copyWith(letterSpacing: 2, color: t.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 2),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.groups_2_outlined, size: 16, color: t.colorScheme.primary),
              const SizedBox(width: 6),
              Text(l.devTeam, style: t.textTheme.labelMedium?.copyWith(color: t.colorScheme.primary)),
            ]),
          ]),
        ),
      ),
    );
  }
}

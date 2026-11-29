import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/di/locator.dart';
import '../../../core/share/link_open.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/states.dart';
import '../../../l10n/app_localizations.dart';
import '../data/dev_team_repository.dart';

/// Ported from CS Gawda (lib/features/developers/presentation/views/widgets/developer_flip_card.dart):
/// tapping the card flips it in 3D to the contact methods on the back; each row opens on tap.
/// Portage differences: theme colours instead of the dark glass look (CLAUDE.md: tokens only, no heavy
/// gradients), and no URL package -- links open in a new tab on the web and are copied elsewhere.
class DevFlipCard extends StatefulWidget {
  const DevFlipCard({super.key, required this.member, this.width = 280, this.height = 400});

  final DevMember member;
  final double width;
  final double height;

  @override
  State<DevFlipCard> createState() => _DevFlipCardState();
}

class _DevFlipCardState extends State<DevFlipCard> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 500));
  bool _front = true;

  void _flip() {
    _front ? _c.forward() : _c.reverse();
    setState(() => _front = !_front);
  }

  Future<void> _open(DevLink link) async {
    final l = context.l;
    final uri = link.resolve(greeting: l.devWhatsappGreeting);
    if (uri == null) return;
    final opened = await openLink(uri);
    if (!opened && mounted) showMessage(context, l.linkCopied);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Semantics(
      button: true,
      label: '${widget.member.name(ar)}. ${_front ? context.l.tapForContacts : context.l.tapToFlipBack}',
      child: GestureDetector(
        onTap: _flip,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final angle = (reduce ? (_front ? 0.0 : 1.0) : _c.value) * math.pi;
            final back = angle > math.pi / 2;
            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0012)
                ..rotateY(angle),
              child: back
                  ? Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()..rotateY(math.pi),
                      child: _Shell(member: widget.member, width: widget.width, height: widget.height, child: _Back(member: widget.member, ar: ar, onLink: _open)),
                    )
                  : _Shell(member: widget.member, width: widget.width, height: widget.height, child: _Front(member: widget.member, ar: ar)),
            );
          },
        ),
      ),
    );
  }
}

class _Shell extends StatelessWidget {
  const _Shell({required this.member, required this.width, required this.height, required this.child});

  final DevMember member;
  final double width, height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = AppColors.team(member.color);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: t.cardTheme.color ?? t.colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: t.colorScheme.outlineVariant.withValues(alpha: 0.7)),
        boxShadow: [BoxShadow(color: t.colorScheme.shadow.withValues(alpha: 0.08), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(children: [
        Positioned(top: 0, left: 0, right: 0, child: Container(height: 4, color: c)),
        Positioned.fill(child: child),
      ]),
    );
  }
}

class _Front extends StatelessWidget {
  const _Front({required this.member, required this.ar});

  final DevMember member;
  final bool ar;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final c = AppColors.team(member.color);
    final role = member.role(ar).isNotEmpty ? member.role(ar) : devGroupLabel(l, member.group);
    final idLine = [member.dept, member.studentId].where((e) => e.isNotEmpty).join(' · ');
    final bio = member.bio(ar);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 18),
      child: Column(children: [
        DevAvatar(member: member, size: 104),
        const SizedBox(height: 14),
        Text(member.name(ar), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: c.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: c.withValues(alpha: 0.35), width: 0.8),
          ),
          child: Text(role, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: t.textTheme.labelMedium?.copyWith(color: t.colorScheme.onSurface, fontWeight: FontWeight.w600)),
        ),
        if (idLine.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(idLine, textDirection: TextDirection.ltr, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
        ],
        const SizedBox(height: 12),
        Expanded(
          child: Text(bio, textAlign: TextAlign.center, maxLines: 5, overflow: TextOverflow.ellipsis,
              style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant, height: 1.5)),
        ),
        if (member.links.isNotEmpty)
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.touch_app_outlined, size: 16, color: t.colorScheme.primary),
            const SizedBox(width: 6),
            Text(l.tapForContacts, style: t.textTheme.labelMedium?.copyWith(color: t.colorScheme.primary, fontWeight: FontWeight.w700)),
          ]),
      ]),
    );
  }
}

class _Back extends StatelessWidget {
  const _Back({required this.member, required this.ar, required this.onLink});

  final DevMember member;
  final bool ar;
  final void Function(DevLink) onLink;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final links = member.links.where((x) => x.value.trim().isNotEmpty).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 24, 18, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(member.name(ar), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(l.contactDirectly, textAlign: TextAlign.center, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 14),
        Expanded(
          child: links.isEmpty
              ? Center(child: Text(l.noContactsYet, textAlign: TextAlign.center, style: t.textTheme.bodySmall))
              : ListView(padding: EdgeInsets.zero, children: [
                  for (final x in links)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: t.colorScheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => onLink(x),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 48),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              child: Row(children: [
                                Icon(devLinkIcon(x.type), size: 20, color: AppColors.team(member.color)),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    x.label.isNotEmpty ? x.label : x.value,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textDirection: const {'whatsapp', 'phone', 'email'}.contains(x.type) ? TextDirection.ltr : null,
                                    textAlign: TextAlign.start,
                                    style: t.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                                  ),
                                ),
                                Icon(Icons.open_in_new, size: 16, color: t.colorScheme.onSurfaceVariant),
                              ]),
                            ),
                          ),
                        ),
                      ),
                    ),
                ]),
        ),
        Text(l.tapToFlipBack, textAlign: TextAlign.center, style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
      ]),
    );
  }
}

/// The member's photo (loaded once and cached by version) or their initials on the card colour.
class DevAvatar extends StatefulWidget {
  const DevAvatar({super.key, required this.member, this.size = 56, this.preview});

  final DevMember member;
  final double size;

  /// A photo picked in the editor but not uploaded yet.
  final Uint8List? preview;

  @override
  State<DevAvatar> createState() => _DevAvatarState();
}

class _DevAvatarState extends State<DevAvatar> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant DevAvatar old) {
    super.didUpdateWidget(old);
    if (old.member.id != widget.member.id || old.member.photoVersion != widget.member.photoVersion) _load();
  }

  Future<void> _load() async {
    final b = await sl<DevTeamRepository>().photo(widget.member);
    if (mounted) setState(() => _bytes = b);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.team(widget.member.color);
    final img = widget.preview ?? _bytes;
    final name = widget.member.nameEn.isNotEmpty ? widget.member.nameEn : widget.member.nameAr;
    final words = name.replaceAll(RegExp(r'^(Dr|Eng)\.\s*'), '').trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final initials = words.take(2).map((w) => w.characters.first.toUpperCase()).join();
    return Container(
      width: widget.size,
      height: widget.size,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: c, width: 2)),
      child: CircleAvatar(
        backgroundColor: c.withValues(alpha: 0.18),
        foregroundImage: img == null ? null : MemoryImage(img),
        child: Text(initials.isEmpty ? '?' : initials,
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: widget.size * 0.26, color: Theme.of(context).colorScheme.onSurface)),
      ),
    );
  }
}

String devGroupLabel(AppLocalizations l, String group) => switch (group) {
      'supervisor' => l.supervisor,
      'co_supervisor' => l.coSupervisor,
      'student' => l.teamMemberRole,
      _ => l.devGroupOther,
    };

IconData devLinkIcon(String type) => switch (type) {
      'whatsapp' => Icons.chat_outlined,
      'phone' => Icons.call_outlined,
      'email' => Icons.mail_outline,
      'linkedin' => Icons.work_outline,
      'github' => Icons.code,
      'facebook' => Icons.people_outline,
      _ => Icons.language,
    };

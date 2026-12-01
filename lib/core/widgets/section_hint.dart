import 'package:flutter/material.dart';
import 'package:get_storage/get_storage.dart';

import '../di/locator.dart';
import '../utils/l10n_ext.dart';
import '../../l10n/app_localizations.dart';

/// Ported from the ERP (lib/features/guide/tab_hint.dart): whether the one-line section tips are shown,
/// remembered on the device and switchable from the profile page.
class SectionHints {
  SectionHints._();

  static const _key = 'section_hints_off';
  static final off = ValueNotifier<bool>(_read());

  static bool _read() {
    try {
      return sl<GetStorage>().read<bool>(_key) ?? false;
    } catch (_) {
      return false;
    }
  }

  static void set({required bool hidden}) {
    off.value = hidden;
    sl<GetStorage>().write(_key, hidden);
  }
}

/// What a section is for and one practical tip, in the reader's language.
(String, String)? sectionHintText(AppLocalizations l, String section) => switch (section) {
      'dashboard' => (l.hintDashboardWhat, l.hintDashboardTip),
      'children' => (l.hintChildrenWhat, l.hintChildrenTip),
      'schedule' => (l.hintScheduleWhat, l.hintScheduleTip),
      'staff' => (l.hintStaffWhat, l.hintStaffTip),
      'activities' => (l.hintActivitiesWhat, l.hintActivitiesTip),
      'home' => (l.hintHomeWhat, l.hintHomeTip),
      _ => null,
    };

/// One line at the top of a section (as the ERP shows under its tabs). The close button hides every tip;
/// they come back from the profile page.
class SectionHint extends StatelessWidget {
  const SectionHint({super.key, required this.section, this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 0)});

  final String section;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    return ValueListenableBuilder<bool>(
      valueListenable: SectionHints.off,
      builder: (context, off, _) {
        final h = off ? null : sectionHintText(l, section);
        return AnimatedSize(
          duration: const Duration(milliseconds: 200),
          alignment: AlignmentDirectional.topStart,
          child: h == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: padding,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 4, 8),
                    decoration: BoxDecoration(
                      color: t.colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(10),
                      border: BorderDirectional(start: BorderSide(color: t.colorScheme.secondary, width: 3)),
                    ),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Padding(padding: const EdgeInsets.only(top: 2), child: Icon(Icons.tips_and_updates_outlined, size: 18, color: t.colorScheme.secondary)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(h.$1, style: t.textTheme.bodyMedium),
                          Text(h.$2, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                        ]),
                      ),
                      IconButton(tooltip: l.hideTips, onPressed: () => SectionHints.set(hidden: true), icon: const Icon(Icons.close, size: 18)),
                    ]),
                  ),
                ),
        );
      },
    );
  }
}

/// The switch on the profile page that brings the tips back (or hides them).
class SectionHintsSwitch extends StatelessWidget {
  const SectionHintsSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: SectionHints.off,
      builder: (context, off, _) => SwitchListTile(
        secondary: const Icon(Icons.tips_and_updates_outlined),
        title: Text(context.l.showTips),
        subtitle: Text(context.l.showTipsHint),
        value: !off,
        onChanged: (v) => SectionHints.set(hidden: !v),
      ),
    );
  }
}

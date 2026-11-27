import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../session/session_cubit.dart';
import '../utils/l10n_ext.dart';

/// EN / ع toggle. Its own labels stay in each language's own script, so anyone can find their way back.
class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SessionCubit>();
    final ar = context.watch<SessionCubit>().state.locale.languageCode == 'ar';
    return TextButton(
      onPressed: () => cubit.setLocale(Locale(ar ? 'en' : 'ar')),
      child: Text(ar ? 'English' : 'العربية'),
    );
  }
}

class ThemeButton extends StatelessWidget {
  const ThemeButton({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final cubit = context.read<SessionCubit>();
    final mode = context.watch<SessionCubit>().state.themeMode;
    return PopupMenuButton<ThemeMode>(
      tooltip: l.theme,
      icon: Icon(switch (mode) {
        ThemeMode.light => Icons.light_mode_outlined,
        ThemeMode.dark => Icons.dark_mode_outlined,
        ThemeMode.system => Icons.brightness_auto_outlined,
      }),
      onSelected: cubit.setThemeMode,
      itemBuilder: (_) => [
        CheckedPopupMenuItem(value: ThemeMode.system, checked: mode == ThemeMode.system, child: Text(l.themeSystem)),
        CheckedPopupMenuItem(value: ThemeMode.light, checked: mode == ThemeMode.light, child: Text(l.themeLight)),
        CheckedPopupMenuItem(value: ThemeMode.dark, checked: mode == ThemeMode.dark, child: Text(l.themeDark)),
      ],
    );
  }
}

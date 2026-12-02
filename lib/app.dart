import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/di/locator.dart';
import 'core/session/session_cubit.dart';
import 'core/shell/app_shell.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/focus_keeper.dart';
import 'core/widgets/keyboard_scope.dart';
import 'features/auth/presentation/login_page.dart';
import 'features/auth/presentation/splash_page.dart';
import 'l10n/app_localizations.dart';

class PortageApp extends StatefulWidget {
  const PortageApp({super.key});

  @override
  State<PortageApp> createState() => _PortageAppState();
}

class _PortageAppState extends State<PortageApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();

  /// Phase 8: the animated splash stays at least this long, so it is seen even when the session restores fast.
  bool _splashShown = false;

  @override
  void initState() {
    super.initState();
    sl<SessionCubit>().restore();
    Future<void>.delayed(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => _splashShown = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: sl<SessionCubit>(),
      child: BlocConsumer<SessionCubit, SessionState>(
        listenWhen: (a, b) => a.status != b.status,
        // Signing in or out replaces the whole stack (no "back" into a signed-out screen).
        listener: (_, __) => _navigatorKey.currentState?.popUntil((r) => r.isFirst),
        buildWhen: (a, b) => a.status != b.status || a.locale != b.locale || a.themeMode != b.themeMode,
        builder: (context, state) => MaterialApp(
          navigatorKey: _navigatorKey,
          debugShowCheckedModeBanner: false,
          onGenerateTitle: (ctx) => AppLocalizations.of(ctx).appName,
          locale: state.locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: AppTheme.light(state.locale),
          darkTheme: AppTheme.dark(state.locale),
          themeMode: state.themeMode,
          // Enter / Esc everywhere (from CS Gawda), above the Navigator.
          builder: (context, child) => KeyboardScope(navigatorKey: _navigatorKey, child: FocusKeeper(child: child ?? const SizedBox.shrink())),
          // Splash → sign-in → app cross-fade with a slight zoom.
          home: AnimatedSwitcher(
            duration: const Duration(milliseconds: 600),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: ScaleTransition(scale: Tween<double>(begin: 0.96, end: 1).animate(a), child: child),
            ),
            child: switch (_splashShown ? state.status : SessionStatus.unknown) {
              SessionStatus.unknown => const SplashPage(key: ValueKey('splash')),
              SessionStatus.signedOut => const LoginPage(key: ValueKey('login')),
              SessionStatus.signedIn => const AppShell(key: ValueKey('app')),
            },
          ),
        ),
      ),
    );
  }
}

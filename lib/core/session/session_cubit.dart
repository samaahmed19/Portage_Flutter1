import 'package:dartz/dartz.dart' show Either, Left, Right;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../errors/failure.dart';
import '../network/api_client.dart';
import '../storage/session_store.dart';
import 'me.dart';

enum SessionStatus { unknown, signedOut, signedIn }

class SessionState {
  const SessionState({required this.status, this.me, this.locale = const Locale('ar'), this.themeMode = ThemeMode.system, this.expired = false});

  final SessionStatus status;
  final Me? me;
  final Locale locale;
  final ThemeMode themeMode;

  /// True when the server ended the session (another device, password reset): the sign-in screen says so.
  final bool expired;

  SessionState copyWith({SessionStatus? status, Me? me, bool clearMe = false, Locale? locale, ThemeMode? themeMode, bool? expired}) =>
      SessionState(
        status: status ?? this.status,
        me: clearMe ? null : (me ?? this.me),
        locale: locale ?? this.locale,
        themeMode: themeMode ?? this.themeMode,
        expired: expired ?? this.expired,
      );
}

ThemeMode themeFrom(String? v) => switch (v) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

String themeName(ThemeMode m) => switch (m) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };

/// App-wide session: who is signed in, the language and the theme.
class SessionCubit extends Cubit<SessionState> {
  SessionCubit(this._api, this._store)
      : super(SessionState(
          status: SessionStatus.unknown,
          locale: Locale(_store.locale ?? 'ar'),
          themeMode: themeFrom(_store.themeMode),
        )) {
    _api.onSessionExpired = () {
      if (state.status == SessionStatus.signedIn) _signOutLocally(expired: true);
    };
  }

  final ApiClient _api;
  final SessionStore _store;

  /// On start: restore the cached account at once (fast first paint), then confirm with the server.
  Future<void> restore() async {
    final token = await _store.readToken();
    if (token == null) {
      emit(state.copyWith(status: SessionStatus.signedOut));
      return;
    }
    final cached = _store.readMe();
    if (cached != null) emit(state.copyWith(status: SessionStatus.signedIn, me: Me.fromJson(cached)));
    await refreshMe();
    if (state.me == null) emit(state.copyWith(status: SessionStatus.signedOut));
  }

  Future<Either<Failure, Me>> login(String identifier, String password) async {
    final res = await _api.post('/auth/login', {
      'identifier': identifier.trim(),
      'password': password,
      'deviceId': _store.deviceId(),
      'deviceName': _deviceName(),
      'platform': _platform(),
    });
    return _signedIn(res, rememberIdentifier: identifier.trim());
  }

  /// "Explore as guest": a read-only session on the showcase center (no account needed).
  Future<Either<Failure, Me>> guest() async {
    final res = await _api.post('/auth/guest', {'deviceId': _store.deviceId(), 'deviceName': _deviceName(), 'platform': _platform()});
    return _signedIn(res);
  }

  Future<Either<Failure, Me>> _signedIn(Either<Failure, dynamic> res, {String? rememberIdentifier}) async {
    return res.fold((f) async => Left<Failure, Me>(f), (data) async {
      final map = data as Map<String, dynamic>;
      await _store.saveToken(map['token'] as String);
      if (rememberIdentifier != null) await _store.setLastIdentifier(rememberIdentifier);
      final me = Me.fromJson(map['user'] as Map<String, dynamic>);
      await _store.saveMe(me.raw);
      if (me.isGuest) {
        emit(state.copyWith(status: SessionStatus.signedIn, me: me, expired: false));
      } else {
        emit(state.copyWith(status: SessionStatus.signedIn, me: me, expired: false, locale: Locale(me.locale), themeMode: themeFrom(me.theme)));
        await _store.setLocale(me.locale);
        await _store.setThemeMode(me.theme);
      }
      return Right<Failure, Me>(me);
    });
  }

  /// Reloads the account (after a profile or photo change, so every avatar refreshes at once).
  Future<void> refreshMe() async {
    final res = await _api.get('/auth/me');
    await res.fold((f) async {
      if (f.isUnauthorized) await _signOutLocally(expired: state.status == SessionStatus.signedIn);
    }, (data) async {
      final me = Me.fromJson(data as Map<String, dynamic>);
      await _store.saveMe(me.raw);
      emit(state.copyWith(status: SessionStatus.signedIn, me: me));
    });
  }

  Future<void> logout() async {
    await _api.post('/auth/logout');
    await _signOutLocally();
  }

  Future<void> _signOutLocally({bool expired = false}) async {
    await _store.clearSession();
    emit(state.copyWith(status: SessionStatus.signedOut, clearMe: true, expired: expired));
  }

  /// Language: saved on the device at once, and on the account when signed in.
  Future<void> setLocale(Locale locale) async {
    emit(state.copyWith(locale: locale));
    await _store.setLocale(locale.languageCode);
    if (state.status == SessionStatus.signedIn && !(state.me?.isGuest ?? false)) await _api.patch('/profile', {'locale': locale.languageCode});
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    emit(state.copyWith(themeMode: mode));
    await _store.setThemeMode(themeName(mode));
    if (state.status == SessionStatus.signedIn && !(state.me?.isGuest ?? false)) await _api.patch('/profile', {'theme': themeName(mode)});
  }

  String? get lastIdentifier => _store.lastIdentifier;

  static String _platform() {
    if (kIsWeb) return 'web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      TargetPlatform.windows => 'windows',
      TargetPlatform.macOS => 'macos',
      TargetPlatform.linux => 'linux',
      _ => 'other',
    };
  }

  static String _deviceName() => kIsWeb ? 'Browser' : _platform();
}

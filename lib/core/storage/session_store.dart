import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_storage/get_storage.dart';

/// Where the session lives on the device:
/// - the token in the OS secure storage (Keychain / Keystore / encrypted browser storage),
/// - preferences (language, theme) and a cached copy of the account in plain local storage,
/// - a random device id that identifies this installation in "connected devices".
class SessionStore {
  SessionStore(this._secure, this._box);

  final FlutterSecureStorage _secure;
  final GetStorage _box;
  String? _tokenCache;

  static const _tokenKey = 'auth_token';
  static const _meKey = 'me_cache';
  static const _deviceKey = 'device_id';
  static const _localeKey = 'locale';
  static const _themeKey = 'theme_mode';
  static const _lastIdKey = 'last_identifier';

  Future<String?> readToken() async => _tokenCache ??= await _secure.read(key: _tokenKey);

  Future<void> saveToken(String token) async {
    _tokenCache = token;
    await _secure.write(key: _tokenKey, value: token);
  }

  Future<void> clearSession() async {
    _tokenCache = null;
    await _secure.delete(key: _tokenKey);
    await _box.remove(_meKey);
  }

  Map<String, dynamic>? readMe() {
    final raw = _box.read<String>(_meKey);
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveMe(Map<String, dynamic> me) => _box.write(_meKey, jsonEncode(me));

  String deviceId() {
    var id = _box.read<String>(_deviceKey);
    if (id == null) {
      final r = Random.secure();
      id = List.generate(24, (_) => r.nextInt(36).toRadixString(36)).join();
      _box.write(_deviceKey, id);
    }
    return id;
  }

  String? get locale => _box.read<String>(_localeKey);
  Future<void> setLocale(String code) => _box.write(_localeKey, code);

  String? get themeMode => _box.read<String>(_themeKey);
  Future<void> setThemeMode(String mode) => _box.write(_themeKey, mode);

  /// Pre-fills the sign-in box with the last username used on this device (not the password).
  String? get lastIdentifier => _box.read<String>(_lastIdKey);
  Future<void> setLastIdentifier(String v) => _box.write(_lastIdKey, v);
}

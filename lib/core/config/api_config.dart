import 'package:flutter/foundation.dart';
import 'package:get_storage/get_storage.dart';

/// Where the API lives. Resolution order:
/// 1. `--dart-define=API_BASE_URL=...` (builds for hosting / APK),
/// 2. a server address saved from the "Server address" screen (testing on real devices),
/// 3. on the web, the same origin as the page (`/api`),
/// 4. `http://localhost:5000/api` for local development.
class ApiConfig {
  ApiConfig(this._box);

  static const _defined = String.fromEnvironment('API_BASE_URL');
  static const _key = 'server_base_url';
  final GetStorage _box;

  String get baseUrl {
    if (_defined.isNotEmpty) return _trim(_defined);
    final saved = _box.read<String>(_key);
    if (saved != null && saved.isNotEmpty) return _trim(saved);
    if (kIsWeb) return '${Uri.base.origin}/api';
    return 'http://localhost:5000/api';
  }

  bool get isLockedByBuild => _defined.isNotEmpty;

  Future<void> save(String url) => _box.write(_key, _trim(url));

  Future<void> reset() => _box.remove(_key);

  static String _trim(String v) => v.trim().replaceAll(RegExp(r'/+$'), '');
}

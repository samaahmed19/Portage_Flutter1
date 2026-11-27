import 'dart:typed_data';

import 'package:dartz/dartz.dart' show Either, Left, Right;
import 'package:dio/dio.dart';

import '../config/api_config.dart';
import '../errors/failure.dart';

typedef TokenReader = Future<String?> Function();
typedef LocaleReader = String Function();

/// One HTTP client for the whole app. Adds the Bearer token and the UI language to every
/// request, turns every error into a [Failure], and reports an expired/revoked session once
/// (so the app can return to the sign-in screen).
class ApiClient {
  ApiClient({required ApiConfig config, required TokenReader token, required LocaleReader locale})
      : _config = config,
        _dio = Dio(BaseOptions(
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 30),
          sendTimeout: const Duration(seconds: 60),
          headers: const {'Accept': 'application/json'},
        )) {
    _dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) async {
      // The base URL is read on every request, so changing the server address needs no restart.
      options.baseUrl = _config.baseUrl;
      final t = await token();
      if (t != null && t.isNotEmpty) options.headers['Authorization'] = 'Bearer $t';
      options.headers['Accept-Language'] = locale();
      handler.next(options);
    }));
  }

  final ApiConfig _config;
  final Dio _dio;

  /// Called when the server says the session is no longer valid (401 on an authenticated call).
  void Function()? onSessionExpired;

  Future<Either<Failure, dynamic>> get(String path, {Map<String, dynamic>? query}) =>
      _send(() => _dio.get(path, queryParameters: _clean(query)));

  Future<Either<Failure, dynamic>> post(String path, [Object? body]) => _send(() => _dio.post(path, data: body ?? const {}));

  Future<Either<Failure, dynamic>> put(String path, [Object? body]) => _send(() => _dio.put(path, data: body ?? const {}));

  Future<Either<Failure, dynamic>> patch(String path, [Object? body]) => _send(() => _dio.patch(path, data: body ?? const {}));

  Future<Either<Failure, dynamic>> delete(String path, [Object? body]) => _send(() => _dio.delete(path, data: body));

  /// Multipart upload of one file field.
  Future<Either<Failure, dynamic>> upload(String path, String field, Uint8List bytes, String filename) {
    final form = FormData.fromMap({field: MultipartFile.fromBytes(bytes, filename: filename)});
    return _send(() => _dio.post(path, data: form));
  }

  /// Raw bytes (authenticated images such as profile photos).
  Future<Either<Failure, Uint8List>> bytes(String path) async {
    final res = await _send(() => _dio.get<List<int>>(path, options: Options(responseType: ResponseType.bytes)));
    return res.map((data) => Uint8List.fromList((data as List).cast<int>()));
  }

  Map<String, dynamic>? _clean(Map<String, dynamic>? q) {
    if (q == null) return null;
    final out = <String, dynamic>{};
    q.forEach((k, v) {
      if (v != null && v.toString().isNotEmpty) out[k] = v;
    });
    return out;
  }

  Future<Either<Failure, dynamic>> _send(Future<Response<dynamic>> Function() call) async {
    try {
      final res = await call();
      return Right(res.data);
    } on DioException catch (e) {
      final failure = _toFailure(e);
      if (failure.isUnauthorized && e.requestOptions.headers.containsKey('Authorization')) {
        onSessionExpired?.call();
      }
      return Left(failure);
    } catch (_) {
      return const Left(Failure.unknown);
    }
  }

  Failure _toFailure(DioException e) {
    final res = e.response;
    if (res == null) return Failure.network;
    final data = res.data;
    if (data is Map) {
      final fields = <String, String>{};
      final raw = data['fields'];
      if (raw is Map) raw.forEach((k, v) => fields['$k'] = '$v');
      return Failure(
        code: (data['code'] ?? 'INTERNAL_ERROR').toString(),
        message: (data['message'] ?? '').toString(),
        status: res.statusCode,
        fields: fields,
      );
    }
    return Failure(code: res.statusCode == 429 ? 'TOO_MANY_REQUESTS' : 'INTERNAL_ERROR', status: res.statusCode);
  }
}

import 'package:equatable/equatable.dart';

/// Every error the UI sees. `code` is the API's stable error code (see backend app-error.ts);
/// the text shown to people comes from `errorText()`, never from `message`.
class Failure extends Equatable {
  const Failure({required this.code, this.message = '', this.status, this.fields = const {}});

  final String code;
  final String message;
  final int? status;
  final Map<String, String> fields;

  static const network = Failure(code: 'NETWORK');
  static const unknown = Failure(code: 'INTERNAL_ERROR');

  bool get isUnauthorized => status == 401 && code != 'INVALID_CREDENTIALS';

  @override
  List<Object?> get props => [code, status, fields];
}

/// Small helpers for reading API JSON safely.
String str(Object? v) => v?.toString() ?? '';
String? strOrNull(Object? v) => v?.toString();
int intOf(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
bool boolOf(Object? v) => v == true;
DateTime? dateOf(Object? v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();
List<Map<String, dynamic>> listOf(Object? v) => (v as List? ?? const []).cast<Map<String, dynamic>>();

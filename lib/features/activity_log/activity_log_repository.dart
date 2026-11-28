import 'package:dartz/dartz.dart' show Either;

import '../../core/errors/failure.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/json.dart';

class LogEntry {
  const LogEntry({required this.id, required this.at, required this.action, required this.entity, required this.actorName, required this.actorRole, required this.meta, this.ip});

  final String id;
  final DateTime? at;
  final String action;
  final String entity;
  final String actorName;
  final String actorRole;
  final Map<String, dynamic> meta;
  final String? ip;

  /// The raw timestamp for paging (the server's `before`).
  String get cursor => at?.toUtc().toIso8601String() ?? '';

  factory LogEntry.fromJson(Map<String, dynamic> j) => LogEntry(
        id: str(j['id']),
        at: dateOf(j['at']),
        action: str(j['action']),
        entity: str(j['entity']),
        actorName: str(j['actorName']),
        actorRole: str(j['actorRole']),
        meta: (j['meta'] as Map<String, dynamic>?) ?? const {},
        ip: strOrNull(j['ip']),
      );
}

typedef LogPage = ({List<LogEntry> items, String? next});

class ActivityLogRepository {
  ActivityLogRepository(this._api);

  final ApiClient _api;

  LogPage _page(dynamic d) {
    final m = d as Map<String, dynamic>;
    return (items: listOf(m['items']).map(LogEntry.fromJson).toList(), next: strOrNull(m['next']));
  }

  /// The center's log (center admins) or every center's (platform owner). [action] is a prefix, e.g. "assessment.".
  Future<Either<Failure, LogPage>> center({String? action, String? before}) async {
    final q = <String>[
      if (action != null) 'action=${Uri.encodeQueryComponent(action)}',
      if (before != null) 'before=${Uri.encodeQueryComponent(before)}',
    ];
    return (await _api.get('/activity-log${q.isEmpty ? '' : '?${q.join('&')}'}')).map(_page);
  }

  /// Everything recorded about one child.
  Future<Either<Failure, LogPage>> child(String childId, {String? before}) async =>
      (await _api.get('/children/$childId/history${before == null ? '' : '?before=${Uri.encodeQueryComponent(before)}'}')).map(_page);
}

import 'dart:async';

import 'package:dartz/dartz.dart' show Either;
import 'package:flutter/foundation.dart';

import '../../../core/errors/failure.dart';
import '../../../core/network/api_client.dart';
import '../../../core/sound/sound_fx.dart';
import '../../../core/utils/json.dart';

/// One in-app notification. The words are made here from [kind] + [data], in the reader's language.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.entity,
    required this.entityId,
    required this.data,
    required this.count,
    required this.read,
    this.childId,
    this.updatedAt,
  });

  final String id;

  /// plan_created · home_marked · item_mastered · session_moved · session_cancelled
  final String kind;
  final String entity;
  final String entityId;
  final String? childId;
  final Map<String, dynamic> data;
  final int count;
  final bool read;
  final DateTime? updatedAt;

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: str(j['id']),
        kind: str(j['kind']),
        entity: str(j['entity']),
        entityId: str(j['entityId']),
        childId: strOrNull(j['childId']),
        data: (j['data'] as Map<String, dynamic>?) ?? const {},
        count: intOf(j['count']),
        read: boolOf(j['read']),
        updatedAt: dateOf(j['updatedAt']),
      );
}

class NotificationsRepository {
  NotificationsRepository(this._api);

  final ApiClient _api;

  /// The bell's badge: the unread count, refreshed by [start] every minute while signed in
  /// (as CS Gawda's notification watcher does; a push service is not part of this).
  final ValueNotifier<int> unread = ValueNotifier<int>(0);
  Timer? _timer;

  Future<Either<Failure, ({int unread, List<AppNotification> items})>> list({bool onlyUnread = false}) async =>
      (await _api.get('/notifications${onlyUnread ? '?unread=true' : ''}')).map((d) {
        final m = d as Map<String, dynamic>;
        final n = intOf(m['unread']);
        unread.value = n;
        return (unread: n, items: listOf(m['items']).map(AppNotification.fromJson).toList());
      });

  Future<Either<Failure, void>> markRead({List<String>? ids}) async {
    final res = await _api.post('/notifications/read', {if (ids != null) 'ids': ids});
    return res.map((_) {
      if (ids == null) unread.value = 0;
    });
  }

  int _users = 0;

  /// Each bell starts the check and stops it when it goes away; the timer runs while at least one bell is shown
  /// (a bell rebuilt for another screen width starts before the old one stops).
  void start() {
    _users++;
    refresh();
    _timer ??= Timer.periodic(const Duration(seconds: 60), (_) => refresh());
  }

  void stop() {
    if (_users > 0) _users--;
    if (_users > 0) return;
    _timer?.cancel();
    _timer = null;
    _checked = false;
    unread.value = 0;
  }

  Future<void> refresh() async {
    final res = await _api.get('/notifications?unread=true');
    res.fold((_) {}, (d) {
      final n = intOf((d as Map<String, dynamic>)['unread']);
      // Phase 7: a soft tone when new notifications arrived since the last check (not on the first check).
      if (_checked && n > unread.value) SoundFx.play(Fx.notify);
      _checked = true;
      unread.value = n;
    });
  }

  bool _checked = false;
}

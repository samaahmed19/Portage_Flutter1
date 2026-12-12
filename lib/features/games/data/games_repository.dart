import 'package:dartz/dartz.dart';

import '../../../core/errors/failure.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';

/// Phase 9: an AI-written language game on one activity of a weekly plan. [content] keeps the server's JSON as
/// it is (the shape depends on [gameType]); the player and the editor read it.
class LanguageGame {
  const LanguageGame({
    required this.id,
    required this.planId,
    required this.planItemId,
    required this.itemNo,
    required this.gameType,
    required this.status,
    required this.content,
    required this.plays,
    this.lastPlayedAt,
    this.bestCorrect,
    this.bestTotal,
    this.sourceModel,
    this.edited = false,
    this.approvedByName,
  });

  final String id;
  final String planId;
  final String planItemId;
  final int itemNo;

  /// picture_choice · story_questions · sequence · follow_steps · say_it · yes_no
  final String gameType;

  /// draft · approved · archived
  final String status;
  final Map<String, dynamic> content;
  final int plays;
  final DateTime? lastPlayedAt;
  final int? bestCorrect;
  final int? bestTotal;

  /// Staff only: which model wrote it, and whether a person edited it since.
  final String? sourceModel;
  final bool edited;
  final String? approvedByName;

  bool get approved => status == 'approved';
  String get title => str(content['title']);

  factory LanguageGame.fromJson(Map<String, dynamic> j) {
    final best = j['best'] as Map<String, dynamic>?;
    return LanguageGame(
      id: str(j['id']),
      planId: str(j['planId']),
      planItemId: str(j['planItemId']),
      itemNo: intOf(j['itemNo']),
      gameType: str(j['gameType']),
      status: str(j['status']),
      content: (j['content'] as Map?)?.cast<String, dynamic>() ?? const {},
      plays: intOf(j['plays']),
      lastPlayedAt: dateOf(j['lastPlayedAt']),
      bestCorrect: best == null ? null : intOf(best['correct']),
      bestTotal: best == null ? null : intOf(best['total']),
      sourceModel: strOrNull(j['sourceModel']),
      edited: boolOf(j['edited']),
      approvedByName: strOrNull(j['approvedByName']),
    );
  }
}

typedef EligibleItem = ({String planItemId, int itemNo, List<String> gameTypes});

class PlanGames {
  const PlanGames({required this.aiEnabled, required this.eligible, required this.games});

  final bool aiEnabled;
  final List<EligibleItem> eligible;
  final List<LanguageGame> games;

  /// The newest game of an activity that is not archived (approved first).
  LanguageGame? forItem(String planItemId) {
    final mine = games.where((g) => g.planItemId == planItemId).toList();
    return mine.where((g) => g.approved).firstOrNull ?? mine.firstOrNull;
  }

  factory PlanGames.fromJson(Map<String, dynamic> j) => PlanGames(
        aiEnabled: boolOf(j['aiEnabled']),
        eligible: listOf(j['eligible'])
            .map((e) => (planItemId: str(e['planItemId']), itemNo: intOf(e['itemNo']), gameTypes: (e['gameTypes'] as List? ?? const []).map(str).toList()))
            .toList(),
        games: listOf(j['games']).map(LanguageGame.fromJson).toList(),
      );
}

class GamesRepository {
  GamesRepository(this._api);

  final ApiClient _api;

  Future<Either<Failure, PlanGames>> forPlan(String planId) async =>
      (await _api.get('/weekly-plans/$planId/games')).map((d) => PlanGames.fromJson(d as Map<String, dynamic>));

  /// Asks the AI for a draft (the specialist reviews it before the child sees it).
  Future<Either<Failure, LanguageGame>> generate(String planId, String planItemId, {String? gameType, String? note}) async =>
      (await _api.post('/weekly-plans/$planId/items/$planItemId/games', {
        if (gameType != null) 'gameType': gameType,
        if ((note ?? '').trim().isNotEmpty) 'note': note!.trim(),
      }))
          .map((d) => LanguageGame.fromJson(d as Map<String, dynamic>));

  Future<Either<Failure, LanguageGame>> update(String id, Map<String, dynamic> content) async =>
      (await _api.put('/language-games/$id', {'content': content})).map((d) => LanguageGame.fromJson(d as Map<String, dynamic>));

  Future<Either<Failure, LanguageGame>> approve(String id) async =>
      (await _api.post('/language-games/$id/approve')).map((d) => LanguageGame.fromJson(d as Map<String, dynamic>));

  Future<Either<Failure, void>> archive(String id) async => (await _api.delete('/language-games/$id')).map((_) {});

  Future<Either<Failure, LanguageGame>> attempt(String id, {required int total, required int correct, required int durationSec}) async =>
      (await _api.post('/language-games/$id/attempts', {'total': total, 'correct': correct, 'durationSec': durationSec}))
          .map((d) => LanguageGame.fromJson(d as Map<String, dynamic>));
}

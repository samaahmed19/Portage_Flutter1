import 'package:dartz/dartz.dart';

import '../../../core/errors/failure.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';

/// Phase 9b: a "how to practise" guide for one Portage activity (birth to three years).
class GuideContent {
  const GuideContent({
    required this.goal,
    required this.materials,
    required this.steps,
    required this.easier,
    required this.harder,
    required this.successSign,
    required this.safety,
    required this.summary,
  });

  final String goal;
  final List<String> materials;
  final List<String> steps;
  final String easier;
  final String harder;
  final String successSign;
  final String safety;
  final String summary;

  static GuideContent? fromJsonOrNull(Object? v) => v is Map ? GuideContent.fromJson(v.cast<String, dynamic>()) : null;

  factory GuideContent.fromJson(Map<String, dynamic> j) => GuideContent(
        goal: str(j['goal']),
        materials: (j['materials'] as List? ?? const []).map(str).toList(),
        steps: (j['steps'] as List? ?? const []).map(str).toList(),
        easier: str(j['easier']),
        harder: str(j['harder']),
        successSign: str(j['successSign']),
        safety: str(j['safety']),
        summary: str(j['summary']),
      );

  Map<String, dynamic> toJson() => {
        'goal': goal,
        'materials': materials,
        'steps': steps,
        'easier': easier,
        'harder': harder,
        'successSign': successSign,
        'safety': safety,
        'summary': summary,
      };
}

class ActivityGuide {
  const ActivityGuide({
    required this.id,
    required this.approved,
    required this.newerDraft,
    required this.content,
    required this.draft,
    required this.edited,
    this.sourceModel,
    this.approvedByName,
    this.approvedAt,
  });

  final String id;

  /// Approved by this center (families see [content]).
  final bool approved;

  /// The AI wrote a newer draft after this center approved its copy.
  final bool newerDraft;
  final GuideContent content;
  final GuideContent draft;
  final bool edited;
  final String? sourceModel;
  final String? approvedByName;
  final DateTime? approvedAt;

  factory ActivityGuide.fromJson(Map<String, dynamic> j) => ActivityGuide(
        id: str(j['id']),
        approved: boolOf(j['approved']),
        newerDraft: boolOf(j['newerDraft']),
        content: GuideContent.fromJson((j['content'] as Map).cast<String, dynamic>()),
        draft: GuideContent.fromJson((j['draft'] as Map).cast<String, dynamic>()),
        edited: boolOf(j['edited']),
        sourceModel: strOrNull(j['sourceModel']),
        approvedByName: strOrNull(j['approvedByName']),
        approvedAt: dateOf(j['approvedAt']),
      );
}

class GuideItem {
  const GuideItem({required this.activityId, required this.domainId, required this.itemNo, required this.textAr, this.ageLabel, this.guide});

  final String activityId;
  final String domainId;
  final int itemNo;
  final String textAr;
  final String? ageLabel;
  final ActivityGuide? guide;

  factory GuideItem.fromJson(Map<String, dynamic> j) => GuideItem(
        activityId: str(j['activityId']),
        domainId: str(j['domainId']),
        itemNo: intOf(j['itemNo']),
        textAr: str(j['textAr']),
        ageLabel: strOrNull(j['ageLabel']),
        guide: j['guide'] is Map ? ActivityGuide.fromJson((j['guide'] as Map).cast<String, dynamic>()) : null,
      );
}

class GuideJob {
  const GuideJob({required this.status, required this.total, required this.done, required this.failed, this.lastError});

  /// running · done · stopped · failed
  final String status;
  final int total;
  final int done;
  final int failed;
  final String? lastError;

  bool get running => status == 'running';

  static GuideJob? fromJsonOrNull(Object? v) {
    if (v is! Map) return null;
    final j = v.cast<String, dynamic>();
    return GuideJob(status: str(j['status']), total: intOf(j['total']), done: intOf(j['done']), failed: intOf(j['failed']), lastError: strOrNull(j['lastError']));
  }
}

class GuidesOverview {
  const GuidesOverview({
    required this.aiEnabled,
    required this.canGenerate,
    required this.total,
    required this.withGuide,
    required this.approved,
    required this.items,
    this.job,
  });

  final bool aiEnabled;
  final bool canGenerate;
  final int total;
  final int withGuide;
  final int approved;
  final List<GuideItem> items;
  final GuideJob? job;

  factory GuidesOverview.fromJson(Map<String, dynamic> j) => GuidesOverview(
        aiEnabled: boolOf(j['aiEnabled']),
        canGenerate: boolOf(j['canGenerate']),
        total: intOf(j['total']),
        withGuide: intOf(j['withGuide']),
        approved: intOf(j['approved']),
        items: listOf(j['items']).map(GuideItem.fromJson).toList(),
        job: GuideJob.fromJsonOrNull(j['job']),
      );
}

class GuidesRepository {
  GuidesRepository(this._api);

  final ApiClient _api;

  Future<Either<Failure, GuidesOverview>> list({String? domainId}) async =>
      (await _api.get('/activity-guides', query: {if (domainId != null) 'domainId': domainId})).map((d) => GuidesOverview.fromJson(d as Map<String, dynamic>));

  Future<Either<Failure, GuideJob?>> job() async =>
      (await _api.get('/activity-guides/job')).map((d) => GuideJob.fromJsonOrNull((d as Map<String, dynamic>)['job']));

  Future<Either<Failure, GuideJob?>> generate({String? domainId, bool all = false}) async =>
      (await _api.post('/activity-guides/generate', {if (domainId != null) 'domainId': domainId, if (all) 'all': true})).map(GuideJob.fromJsonOrNull);

  Future<Either<Failure, void>> stop() async => (await _api.post('/activity-guides/job/stop')).map((_) {});

  Future<Either<Failure, void>> regenerate(String activityId) async => (await _api.post('/activity-guides/activities/$activityId/regenerate')).map((_) {});

  /// Approves for this center; [content] = the edited copy, or null for the AI's draft as it is.
  Future<Either<Failure, void>> approve(String guideId, {GuideContent? content}) async =>
      (await _api.put('/activity-guides/$guideId/approval', {if (content != null) 'content': content.toJson()})).map((_) {});

  Future<Either<Failure, void>> withdraw(String guideId) async => (await _api.delete('/activity-guides/$guideId/approval')).map((_) {});
}

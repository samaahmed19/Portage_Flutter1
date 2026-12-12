import 'package:dartz/dartz.dart' show Either;

import '../../../core/errors/failure.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';
import '../../guides/data/guides_repository.dart';

/// One activity of a weekly plan (a copy of the failed assessment item), with its follow-up.
class PlanItem {
  const PlanItem({
    required this.id,
    required this.assessmentItemId,
    required this.itemNo,
    required this.textAr,
    this.textEn,
    this.ageLabel,
    this.homeStatus,
    this.checkResult,
    this.checkedByName,
    this.mastered = false,
    this.explanation,
    this.guide,
  });

  final String id;
  final String assessmentItemId;
  final int itemNo;
  final String textAr;
  final String? textEn;
  final String? ageLabel;

  /// The guardian's mark this week: 'done' · 'not_done' · null.
  final String? homeStatus;

  /// The specialist's re-test in the next session: 'mastered' · 'not_yet' · null.
  final String? checkResult;
  final String? checkedByName;

  /// Confirmed as mastered (also shown with a check on the assessment).
  final bool mastered;

  /// Phase 8: how the family practises this at home (the specialist's words or the book's note).
  final String? explanation;

  /// Phase 9b: the center's approved step-by-step guide for this activity (null when none is approved).
  final GuideContent? guide;

  /// Done at home, not re-tested yet: what the specialist checks first.
  bool get toCheck => homeStatus == 'done' && checkResult == null;

  factory PlanItem.fromJson(Map<String, dynamic> j) => PlanItem(
        id: str(j['id']),
        assessmentItemId: str(j['assessmentItemId']),
        itemNo: intOf(j['itemNo']),
        textAr: str(j['textAr']),
        textEn: strOrNull(j['textEn']),
        ageLabel: strOrNull(j['ageLabel']),
        homeStatus: strOrNull(j['homeStatus']),
        checkResult: strOrNull(j['checkResult']),
        checkedByName: strOrNull(j['checkedByName']),
        mastered: boolOf(j['mastered']),
        explanation: strOrNull(j['explanation']),
        guide: GuideContent.fromJsonOrNull(j['guide']),
      );
}

/// Counts for the plan header (computed on the server).
class PlanProgress {
  const PlanProgress({this.total = 0, this.homeDone = 0, this.homeNotDone = 0, this.homeOpen = 0, this.mastered = 0, this.notYet = 0, this.toCheck = 0});

  final int total;
  final int homeDone;
  final int homeNotDone;
  final int homeOpen;
  final int mastered;
  final int notYet;
  final int toCheck;

  factory PlanProgress.fromJson(Map<String, dynamic>? j) => j == null
      ? const PlanProgress()
      : PlanProgress(
          total: intOf(j['total']),
          homeDone: intOf(j['homeDone']),
          homeNotDone: intOf(j['homeNotDone']),
          homeOpen: intOf(j['homeOpen']),
          mastered: intOf(j['mastered']),
          notYet: intOf(j['notYet']),
          toCheck: intOf(j['toCheck']),
        );
}

class PlanDomain {
  const PlanDomain({required this.domainId, required this.nameAr, required this.nameEn, required this.items});

  final String domainId;
  final String nameAr;
  final String nameEn;
  final List<PlanItem> items;

  String name(String locale) => locale == 'ar' || nameEn.isEmpty ? nameAr : nameEn;

  factory PlanDomain.fromJson(Map<String, dynamic> j) => PlanDomain(
        domainId: str(j['domainId']),
        nameAr: str(j['nameAr']),
        nameEn: str(j['nameEn']),
        items: listOf(j['items']).map(PlanItem.fromJson).toList(),
      );
}

/// The child's weekly home plan: activities chosen by the specialist from the errors report.
class WeeklyPlan {
  const WeeklyPlan({
    required this.id,
    required this.childId,
    required this.childName,
    required this.assessmentId,
    required this.createdByName,
    required this.weekStart,
    required this.notes,
    required this.status,
    required this.createdAt,
    required this.total,
    required this.domains,
    this.progress = const PlanProgress(),
  });

  final String id;
  final String childId;
  final String childName;
  final String assessmentId;
  final String createdByName;
  final DateTime? weekStart;
  final String? notes;
  final String status;
  final DateTime? createdAt;
  final int total;
  final List<PlanDomain> domains;
  final PlanProgress progress;

  bool get active => status == 'active';

  factory WeeklyPlan.fromJson(Map<String, dynamic> j) => WeeklyPlan(
        id: str(j['id']),
        childId: str(j['childId']),
        childName: str(j['childName']),
        assessmentId: str(j['assessmentId']),
        createdByName: str(j['createdByName']),
        weekStart: DateTime.tryParse(str(j['weekStart'])),
        notes: strOrNull(j['notes']),
        status: str(j['status']),
        createdAt: dateOf(j['createdAt']),
        total: intOf(j['total']),
        domains: listOf(j['domains']).map(PlanDomain.fromJson).toList(),
        progress: PlanProgress.fromJson(j['progress'] as Map<String, dynamic>?),
      );
}

class WeeklyPlanRepository {
  WeeklyPlanRepository(this._api);

  final ApiClient _api;

  /// From the errors report: the chosen failed activities become the child's plan (the previous one is archived).
  /// Phase 8: [explanations] (item id → text for the family) overrides the book's note for those items.
  Future<Either<Failure, WeeklyPlan>> create(String assessmentId, List<String> itemIds, {String? notes, Map<String, String> explanations = const {}}) async =>
      (await _api.post('/assessments/$assessmentId/weekly-plans', {
        'itemIds': itemIds,
        if ((notes ?? '').trim().isNotEmpty) 'notes': notes!.trim(),
        if (explanations.isNotEmpty) 'explanations': explanations,
      }))
          .map((d) => WeeklyPlan.fromJson(d as Map<String, dynamic>));

  Future<Either<Failure, List<WeeklyPlan>>> forChild(String childId) async =>
      (await _api.get('/children/$childId/weekly-plans')).map((d) => listOf(d).map(WeeklyPlan.fromJson).toList());

  Future<Either<Failure, WeeklyPlan>> get(String id) async =>
      (await _api.get('/weekly-plans/$id')).map((d) => WeeklyPlan.fromJson(d as Map<String, dynamic>));

  /// The guardian marks an activity as done or not done at home this week (null clears it).
  Future<Either<Failure, WeeklyPlan>> markHome(String planId, String itemId, String? status) async =>
      (await _api.put('/weekly-plans/$planId/items/$itemId/home', {'status': status})).map((d) => WeeklyPlan.fromJson(d as Map<String, dynamic>));

  /// The specialist re-tests an activity: 'mastered' moves it out of the errors, 'not_yet' keeps it (null clears).
  Future<Either<Failure, WeeklyPlan>> check(String planId, String itemId, String? result) async =>
      (await _api.put('/weekly-plans/$planId/items/$itemId/check', {'result': result})).map((d) => WeeklyPlan.fromJson(d as Map<String, dynamic>));
}

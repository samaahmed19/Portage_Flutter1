import 'package:dartz/dartz.dart' show Either;

import '../../../core/errors/failure.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';

/// One activity of a weekly plan (a copy of the failed assessment item).
class PlanItem {
  const PlanItem({required this.id, required this.itemNo, required this.textAr, this.textEn, this.ageLabel});

  final String id;
  final int itemNo;
  final String textAr;
  final String? textEn;
  final String? ageLabel;

  factory PlanItem.fromJson(Map<String, dynamic> j) =>
      PlanItem(id: str(j['id']), itemNo: intOf(j['itemNo']), textAr: str(j['textAr']), textEn: strOrNull(j['textEn']), ageLabel: strOrNull(j['ageLabel']));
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
      );
}

class WeeklyPlanRepository {
  WeeklyPlanRepository(this._api);

  final ApiClient _api;

  /// From the errors report: the chosen failed activities become the child's plan (the previous one is archived).
  Future<Either<Failure, WeeklyPlan>> create(String assessmentId, List<String> itemIds, {String? notes}) async =>
      (await _api.post('/assessments/$assessmentId/weekly-plans', {'itemIds': itemIds, if ((notes ?? '').trim().isNotEmpty) 'notes': notes!.trim()}))
          .map((d) => WeeklyPlan.fromJson(d as Map<String, dynamic>));

  Future<Either<Failure, List<WeeklyPlan>>> forChild(String childId) async =>
      (await _api.get('/children/$childId/weekly-plans')).map((d) => listOf(d).map(WeeklyPlan.fromJson).toList());

  Future<Either<Failure, WeeklyPlan>> get(String id) async =>
      (await _api.get('/weekly-plans/$id')).map((d) => WeeklyPlan.fromJson(d as Map<String, dynamic>));
}

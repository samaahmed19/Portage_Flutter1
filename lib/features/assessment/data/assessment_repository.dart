import 'package:dartz/dartz.dart' show Either;

import '../../../core/errors/failure.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';

class DomainProgress {
  const DomainProgress({
    required this.domainId,
    required this.nameAr,
    required this.nameEn,
    required this.status,
    required this.totalItems,
    required this.answered,
    required this.passed,
    required this.failed,
    required this.consecutiveFails,
    required this.stopAfter,
    this.mastered = 0,
    this.stoppedAtPosition,
    this.nextPosition,
  });

  final String domainId;
  final String nameAr;
  final String nameEn;

  /// pending · in_progress · stopped (10 failures in a row) · completed (every activity answered)
  final String status;
  final int totalItems;
  final int answered;
  final int passed;
  final int failed;
  final int consecutiveFails;
  final int stopAfter;

  /// Failed here, later confirmed as mastered after a weekly plan.
  final int mastered;
  final int? stoppedAtPosition;
  final int? nextPosition;

  bool get finished => status == 'stopped' || status == 'completed';
  String name(String locale) => locale == 'ar' ? nameAr : nameEn;

  factory DomainProgress.fromJson(Map<String, dynamic> j) => DomainProgress(
        domainId: str(j['domainId']),
        nameAr: str(j['nameAr']),
        nameEn: str(j['nameEn']),
        status: str(j['status']),
        totalItems: intOf(j['totalItems']),
        answered: intOf(j['answered']),
        passed: intOf(j['passed']),
        failed: intOf(j['failed']),
        consecutiveFails: intOf(j['consecutiveFails']),
        stopAfter: intOf(j['stopAfter']),
        mastered: intOf(j['mastered']),
        stoppedAtPosition: j['stoppedAtPosition'] == null ? null : intOf(j['stoppedAtPosition']),
        nextPosition: j['nextPosition'] == null ? null : intOf(j['nextPosition']),
      );
}

class Assessment {
  const Assessment({
    required this.id,
    required this.childId,
    required this.childName,
    required this.status,
    required this.childAgeMonths,
    required this.maxAgeMonths,
    required this.stopAfter,
    required this.startedAt,
    required this.startedByName,
    required this.readyToFinish,
    required this.items,
    required this.answered,
    required this.passed,
    required this.failed,
    required this.domains,
    this.mastered = 0,
    this.completedAt,
  });

  final String id;
  final String childId;
  final String childName;

  /// in_progress · completed · cancelled
  final String status;
  final int childAgeMonths;
  final int maxAgeMonths;
  final int stopAfter;
  final DateTime? startedAt;
  final String startedByName;
  final DateTime? completedAt;
  final bool readyToFinish;
  final int items;
  final int answered;
  final int passed;
  final int failed;
  final int mastered;
  final List<DomainProgress> domains;

  bool get open => status == 'in_progress';

  factory Assessment.fromJson(Map<String, dynamic> j) {
    final totals = j['totals'] as Map<String, dynamic>? ?? const {};
    final by = j['startedBy'] as Map<String, dynamic>? ?? const {};
    return Assessment(
      id: str(j['id']),
      childId: str(j['childId']),
      childName: str(j['childName']),
      status: str(j['status']),
      childAgeMonths: intOf(j['childAgeMonths']),
      maxAgeMonths: intOf(j['maxAgeMonths']),
      stopAfter: intOf(j['stopAfter']),
      startedAt: dateOf(j['startedAt']),
      startedByName: str(by['name']),
      completedAt: dateOf(j['completedAt']),
      readyToFinish: boolOf(j['readyToFinish']),
      items: intOf(totals['items']),
      answered: intOf(totals['answered']),
      passed: intOf(totals['passed']),
      failed: intOf(totals['failed']),
      mastered: intOf(totals['mastered']),
      domains: listOf(j['domains']).map(DomainProgress.fromJson).toList(),
    );
  }
}

class AssessmentItem {
  const AssessmentItem({
    required this.id,
    required this.position,
    required this.itemNo,
    required this.ageLabel,
    required this.ageFromMonths,
    required this.ageToMonths,
    required this.textAr,
    required this.result,
    required this.isNext,
    required this.locked,
    this.masteredAt,
  });

  final String id;
  final int position;
  final int itemNo;
  final String? ageLabel;
  final int ageFromMonths;
  final int ageToMonths;
  final String textAr;

  /// 'pass' · 'fail' · null (not tested)
  final String? result;
  final bool isNext;
  final bool locked;

  /// Failed in the session, then confirmed as mastered by the specialist after the weekly plan.
  final DateTime? masteredAt;
  bool get mastered => masteredAt != null;

  factory AssessmentItem.fromJson(Map<String, dynamic> j) => AssessmentItem(
        id: str(j['id']),
        position: intOf(j['position']),
        itemNo: intOf(j['itemNo']),
        ageLabel: strOrNull(j['ageLabel']),
        ageFromMonths: intOf(j['ageFromMonths']),
        ageToMonths: intOf(j['ageToMonths']),
        textAr: str(j['textAr']),
        result: strOrNull(j['result']),
        isNext: boolOf(j['isNext']),
        locked: boolOf(j['locked']),
        masteredAt: dateOf(j['masteredAt']),
      );
}

class AnswerOutcome {
  const AnswerOutcome({required this.domain, required this.justStopped, required this.justCompleted, required this.readyToFinish});

  final DomainProgress domain;
  final bool justStopped;
  final bool justCompleted;
  final bool readyToFinish;
}

/// One activity of the errors report.
typedef ErrorItem = ({String id, int itemNo, String text, String? ageLabel, bool mastered});

class ErrorsGroup {
  const ErrorsGroup(this.domainId, this.nameAr, this.nameEn, this.items);

  final String domainId;
  final String nameAr;
  final String nameEn;
  final List<ErrorItem> items;

  String name(String locale) => locale == 'ar' || nameEn.isEmpty ? nameAr : nameEn;
}

class AssessmentRepository {
  AssessmentRepository(this._api);

  final ApiClient _api;

  Future<Either<Failure, List<Assessment>>> forChild(String childId) async =>
      (await _api.get('/children/$childId/assessments')).map((d) => listOf(d).map(Assessment.fromJson).toList());

  /// Starts one; a running one comes back as a Failure with code ASSESSMENT_IN_PROGRESS and fields.assessmentId.
  /// [reason] (center admins only) starts the next assessment before it is due; it is audited.
  Future<Either<Failure, Assessment>> start(String childId, {String? reason}) async =>
      (await _api.post('/children/$childId/assessments', {if (reason != null) 'override': true, if (reason != null) 'reason': reason}))
          .map((d) => Assessment.fromJson(d as Map<String, dynamic>));

  Future<Either<Failure, Assessment>> get(String id) async =>
      (await _api.get('/assessments/$id')).map((d) => Assessment.fromJson(d as Map<String, dynamic>));

  Future<Either<Failure, List<AssessmentItem>>> items(String id, String domainId) async =>
      (await _api.get('/assessments/$id/domains/$domainId/items')).map((d) => listOf(d).map(AssessmentItem.fromJson).toList());

  Future<Either<Failure, AnswerOutcome>> answer(String id, String itemId, String? result) async =>
      (await _api.put('/assessments/$id/items/$itemId', {'result': result})).map((d) {
        final m = d as Map<String, dynamic>;
        return AnswerOutcome(
          domain: DomainProgress.fromJson(m['domain'] as Map<String, dynamic>),
          justStopped: boolOf(m['justStopped']),
          justCompleted: boolOf(m['justCompleted']),
          readyToFinish: boolOf(m['readyToFinish']),
        );
      });

  Future<Either<Failure, Assessment>> finish(String id) async =>
      (await _api.post('/assessments/$id/finish')).map((d) => Assessment.fromJson(d as Map<String, dynamic>));

  Future<Either<Failure, void>> cancel(String id) async => (await _api.post('/assessments/$id/cancel')).map((_) {});

  Future<Either<Failure, List<ErrorsGroup>>> errors(String id) async => (await _api.get('/assessments/$id/errors')).map((d) {
        final m = d as Map<String, dynamic>;
        return listOf(m['domains']).map((g) {
          final items = listOf(g['items'])
              .map((i) => (id: str(i['id']), itemNo: intOf(i['itemNo']), text: str(i['textAr']), ageLabel: strOrNull(i['ageLabel']), mastered: boolOf(i['mastered'])))
              .toList();
          return ErrorsGroup(str(g['domainId']), str(g['nameAr']), str(g['nameEn']), items);
        }).toList();
      });
}

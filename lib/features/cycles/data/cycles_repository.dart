import 'package:dartz/dartz.dart' show Either;

import '../../../core/errors/failure.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';

/// One weekly session of a cycle (8 per cycle; the 8th is the day the next assessment is due).
class TherapySession {
  const TherapySession({
    required this.id,
    required this.childId,
    required this.childName,
    required this.assessmentId,
    required this.specialistName,
    required this.sessionNo,
    required this.isAssessmentDay,
    required this.scheduledAt,
    required this.durationMin,
    required this.status,
    this.notes,
  });

  final String id;
  final String childId;
  final String childName;
  final String assessmentId;
  final String specialistName;
  final int sessionNo;
  final bool isAssessmentDay;
  final DateTime? scheduledAt;
  final int durationMin;

  /// scheduled · done · missed · cancelled
  final String status;
  final String? notes;

  bool get scheduled => status == 'scheduled';

  /// Past its time and still not recorded as done or missed.
  bool get toRecord => scheduled && scheduledAt != null && scheduledAt!.isBefore(DateTime.now().subtract(const Duration(hours: 1)));

  factory TherapySession.fromJson(Map<String, dynamic> j) => TherapySession(
        id: str(j['id']),
        childId: str(j['childId']),
        childName: str(j['childName']),
        assessmentId: str(j['assessmentId']),
        specialistName: str(j['specialistName']),
        sessionNo: intOf(j['sessionNo']),
        isAssessmentDay: boolOf(j['isAssessmentDay']),
        scheduledAt: dateOf(j['scheduledAt']),
        durationMin: intOf(j['durationMin']),
        status: str(j['status']),
        notes: strOrNull(j['notes']),
      );
}

/// The running cycle: week n of 8, the day the next assessment is due, the sessions and attendance.
class CurrentCycle {
  const CurrentCycle({
    required this.assessmentId,
    required this.cycleNo,
    required this.week,
    required this.weeks,
    required this.startedOn,
    required this.dueOn,
    required this.daysLeft,
    required this.status,
    required this.sessions,
    required this.done,
    required this.missed,
    this.attendance,
    this.next,
  });

  final String assessmentId;
  final int cycleNo;
  final int week;
  final int weeks;
  final DateTime? startedOn;
  final DateTime? dueOn;
  final int daysLeft;

  /// running · due (the last week) · overdue
  final String status;
  final List<TherapySession> sessions;
  final int done;
  final int missed;
  final int? attendance;
  final TherapySession? next;

  factory CurrentCycle.fromJson(Map<String, dynamic> j) => CurrentCycle(
        assessmentId: str(j['assessmentId']),
        cycleNo: intOf(j['cycleNo']),
        week: intOf(j['week']),
        weeks: intOf(j['weeks']),
        startedOn: DateTime.tryParse(str(j['startedOn'])),
        dueOn: DateTime.tryParse(str(j['dueOn'])),
        daysLeft: intOf(j['daysLeft']),
        status: str(j['status']),
        sessions: listOf(j['sessions']).map(TherapySession.fromJson).toList(),
        done: intOf(j['done']),
        missed: intOf(j['missed']),
        attendance: j['attendance'] == null ? null : intOf(j['attendance']),
        next: j['next'] == null ? null : TherapySession.fromJson(j['next'] as Map<String, dynamic>),
      );
}

/// Can a new assessment start now? (age 2-36 months, and the two-month cycle)
class StartLock {
  const StartLock({required this.canStart, this.code, this.dueOn, this.daysLeft, this.canOverride = false});

  final bool canStart;
  final String? code;
  final DateTime? dueOn;
  final int? daysLeft;
  final bool canOverride;

  factory StartLock.fromJson(Map<String, dynamic> j) => StartLock(
        canStart: boolOf(j['canStart']),
        code: strOrNull(j['code']),
        dueOn: DateTime.tryParse(str(j['dueOn'])),
        daysLeft: j['daysLeft'] == null ? null : intOf(j['daysLeft']),
        canOverride: boolOf(j['canOverride']),
      );
}

class DomainScore {
  const DomainScore({required this.domainId, required this.nameAr, required this.nameEn, required this.passed, required this.total, required this.mastered});

  final String domainId;
  final String nameAr;
  final String nameEn;
  final int passed;
  final int total;
  final int mastered;

  String name(String locale) => locale == 'ar' || nameEn.isEmpty ? nameAr : nameEn;

  /// Share of the domain's activities the child can do (passed, plus failed ones mastered since).
  double get share => total == 0 ? 0 : ((passed + mastered) / total).clamp(0, 1).toDouble();

  factory DomainScore.fromJson(Map<String, dynamic> j) => DomainScore(
        domainId: str(j['domainId']),
        nameAr: str(j['nameAr']),
        nameEn: str(j['nameEn']),
        passed: intOf(j['passed']),
        total: intOf(j['total'] ?? j['totalItems']),
        mastered: intOf(j['mastered']),
      );
}

/// One finished assessment in the child's history (a point of the progress chart).
class CycleHistory {
  const CycleHistory({required this.assessmentId, required this.cycleNo, required this.completedAt, required this.early, required this.passed, required this.failed, required this.mastered, required this.domains});

  final String assessmentId;
  final int cycleNo;
  final DateTime? completedAt;
  final bool early;
  final int passed;
  final int failed;
  final int mastered;
  final List<DomainScore> domains;

  factory CycleHistory.fromJson(Map<String, dynamic> j) => CycleHistory(
        assessmentId: str(j['assessmentId']),
        cycleNo: intOf(j['cycleNo']),
        completedAt: dateOf(j['completedAt']),
        early: boolOf(j['early']),
        passed: intOf(j['passed']),
        failed: intOf(j['failed']),
        mastered: intOf(j['mastered']),
        domains: listOf(j['domains']).map(DomainScore.fromJson).toList(),
      );
}

class ChildCycle {
  const ChildCycle({required this.ageMonths, required this.minMonths, required this.maxMonths, required this.cycleWeeks, required this.history, this.inProgressId, this.lock, this.current});

  final int ageMonths;
  final int minMonths;
  final int maxMonths;
  final int cycleWeeks;
  final String? inProgressId;

  /// Null for the child account (the guardian does not start assessments).
  final StartLock? lock;
  final CurrentCycle? current;
  final List<CycleHistory> history;

  factory ChildCycle.fromJson(Map<String, dynamic> j) => ChildCycle(
        ageMonths: intOf(j['ageMonths']),
        minMonths: intOf(j['minMonths']),
        maxMonths: intOf(j['maxMonths']),
        cycleWeeks: intOf(j['cycleWeeks']),
        inProgressId: strOrNull(j['inProgressId']),
        lock: j['lock'] == null ? null : StartLock.fromJson(j['lock'] as Map<String, dynamic>),
        current: j['current'] == null ? null : CurrentCycle.fromJson(j['current'] as Map<String, dynamic>),
        history: listOf(j['history']).map(CycleHistory.fromJson).toList(),
      );
}

/// A child due (or overdue) for the next assessment.
class DueChild {
  const DueChild({required this.childId, required this.childName, required this.specialistName, required this.dueOn, required this.daysLeft, required this.status, this.inProgressId});

  final String childId;
  final String childName;
  final String specialistName;
  final DateTime? dueOn;
  final int daysLeft;
  final String status;
  final String? inProgressId;

  factory DueChild.fromJson(Map<String, dynamic> j) => DueChild(
        childId: str(j['childId']),
        childName: str(j['childName']),
        specialistName: str(j['specialistName']),
        dueOn: DateTime.tryParse(str(j['dueOn'])),
        daysLeft: intOf(j['daysLeft']),
        status: str(j['status']),
        inProgressId: strOrNull(j['inProgressId']),
      );
}

class DashboardLayout {
  const DashboardLayout({required this.order, required this.hidden});

  final List<String> order;
  final Set<String> hidden;

  static const cards = ['kpis', 'today', 'week', 'due', 'retest', 'attention', 'sessionsTrend', 'masteredTrend', 'domains'];

  factory DashboardLayout.fromJson(Map<String, dynamic>? j) {
    List<String> strings(Object? v) => (v as List? ?? const []).map((e) => e.toString()).toList();
    final order = strings(j?['order']).where(cards.contains).toSet().toList();
    return DashboardLayout(
      order: [...order, ...cards.where((c) => !order.contains(c))],
      hidden: strings(j?['hidden']).where(cards.contains).toSet(),
    );
  }
}

class Dashboard {
  const Dashboard({
    required this.layout,
    required this.kpis,
    required this.today,
    required this.week,
    required this.due,
    required this.retest,
    required this.attention,
    required this.sessionsTrend,
    required this.masteredTrend,
    required this.domains,
    required this.mine,
  });

  final DashboardLayout layout;
  final Map<String, int?> kpis;
  final List<TherapySession> today;
  final List<TherapySession> week;
  final List<DueChild> due;
  final List<({String planId, String childId, String childName, int toCheck})> retest;
  final List<({String childId, String childName, String reason, int count})> attention;
  final List<({DateTime week, int done, int missed})> sessionsTrend;
  final List<({DateTime week, int mastered})> masteredTrend;
  final List<DomainScore> domains;

  /// A specialist's own children (not the whole center).
  final bool mine;

  int kpi(String k) => kpis[k] ?? 0;

  factory Dashboard.fromJson(Map<String, dynamic> j) {
    final k = (j['kpis'] as Map<String, dynamic>? ?? const {}).map((key, v) => MapEntry(key, v == null ? null : intOf(v)));
    final scope = j['scope'] as Map<String, dynamic>? ?? const {};
    return Dashboard(
      layout: DashboardLayout.fromJson(j['layout'] as Map<String, dynamic>?),
      kpis: k,
      today: listOf(j['today']).map(TherapySession.fromJson).toList(),
      week: listOf(j['week']).map(TherapySession.fromJson).toList(),
      due: listOf(j['due']).map(DueChild.fromJson).toList(),
      retest: listOf(j['retest'])
          .map((r) => (planId: str(r['planId']), childId: str(r['childId']), childName: str(r['childName']), toCheck: intOf(r['toCheck'])))
          .toList(),
      attention: listOf(j['attention'])
          .map((r) => (childId: str(r['childId']), childName: str(r['childName']), reason: str(r['reason']), count: intOf(r['count'])))
          .toList(),
      sessionsTrend: listOf(j['sessionsTrend'])
          .map((r) => (week: DateTime.tryParse(str(r['week'])) ?? DateTime(2000), done: intOf(r['done']), missed: intOf(r['missed'])))
          .toList(),
      masteredTrend: listOf(j['masteredTrend']).map((r) => (week: DateTime.tryParse(str(r['week'])) ?? DateTime(2000), mastered: intOf(r['mastered']))).toList(),
      domains: listOf(j['domains']).map(DomainScore.fromJson).toList(),
      mine: boolOf(scope['mine']),
    );
  }
}

String _day(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class CyclesRepository {
  CyclesRepository(this._api);

  final ApiClient _api;

  Future<Either<Failure, ChildCycle>> childCycle(String childId) async =>
      (await _api.get('/children/$childId/cycle')).map((d) => ChildCycle.fromJson(d as Map<String, dynamic>));

  Future<Either<Failure, Dashboard>> dashboard({String? specialistId}) async =>
      (await _api.get('/dashboard${specialistId == null ? '' : '?specialistId=$specialistId'}')).map((d) => Dashboard.fromJson(d as Map<String, dynamic>));

  Future<Either<Failure, DashboardLayout>> saveLayout(DashboardLayout layout) async =>
      (await _api.put('/dashboard/layout', {'order': layout.order, 'hidden': layout.hidden.toList()})).map((d) => DashboardLayout.fromJson(d as Map<String, dynamic>));

  Future<Either<Failure, List<TherapySession>>> sessions(DateTime from, DateTime to, {String? specialistId}) async =>
      (await _api.get('/sessions?from=${_day(from)}&to=${_day(to)}${specialistId == null ? '' : '&specialistId=$specialistId'}'))
          .map((d) => listOf(d).map(TherapySession.fromJson).toList());

  /// Marks / moves / annotates a session; [shiftFollowing] moves the later scheduled sessions of the cycle too.
  Future<Either<Failure, TherapySession>> updateSession(String id, {String? status, DateTime? scheduledAt, bool shiftFollowing = false, String? notes}) async =>
      (await _api.patch('/sessions/$id', {
        if (status != null) 'status': status,
        if (scheduledAt != null) 'scheduledAt': scheduledAt.toUtc().toIso8601String(),
        if (scheduledAt != null) 'shiftFollowing': shiftFollowing,
        if (notes != null) 'notes': notes,
      }))
          .map((d) => TherapySession.fromJson(d as Map<String, dynamic>));

  /// For an assessment finished before the cycles existed: creates its 8 sessions.
  Future<Either<Failure, List<TherapySession>>> generate(String assessmentId, {DateTime? firstAt}) async =>
      (await _api.post('/assessments/$assessmentId/sessions', {if (firstAt != null) 'firstAt': firstAt.toUtc().toIso8601String()}))
          .map((d) => listOf(d).map(TherapySession.fromJson).toList());
}

import 'package:dartz/dartz.dart' show Either;

import '../../../core/errors/failure.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';
import '../../profile/data/profile_models.dart';

class ChildSummary {
  const ChildSummary({
    required this.id,
    required this.username,
    required this.fullName,
    required this.ageMonthsAtEntry,
    required this.specialistId,
    required this.specialistName,
    required this.hasPhoto,
    required this.photoVersion,
    required this.profileComplete,
    required this.usesDefaultPassword,
    this.lastLoginAt,
    this.createdAt,
  });

  final String id;
  final String username;
  final String fullName;
  final int ageMonthsAtEntry;
  final String specialistId;
  final String specialistName;
  final bool hasPhoto;
  final int photoVersion;
  final bool profileComplete;
  final bool usesDefaultPassword;
  final DateTime? lastLoginAt;
  final DateTime? createdAt;

  factory ChildSummary.fromJson(Map<String, dynamic> j) {
    final sp = j['specialist'] as Map<String, dynamic>? ?? const {};
    return ChildSummary(
      id: str(j['id']),
      username: str(j['username']),
      fullName: str(j['fullName']),
      ageMonthsAtEntry: intOf(j['ageMonthsAtEntry']),
      specialistId: str(sp['id']),
      specialistName: str(sp['name']),
      hasPhoto: boolOf(j['hasPhoto']),
      photoVersion: intOf(j['photoVersion']),
      profileComplete: boolOf(j['profileComplete']),
      usesDefaultPassword: boolOf(j['usesDefaultPassword']),
      lastLoginAt: dateOf(j['lastLoginAt']),
      createdAt: dateOf(j['createdAt']),
    );
  }
}

class CreatedChild {
  const CreatedChild({required this.child, required this.credentials});

  final Profile child;
  final Credentials credentials;
}

class ChildrenRepository {
  ChildrenRepository(this._api);

  final ApiClient _api;

  Future<Either<Failure, List<ChildSummary>>> list({String? q, String? specialistId, String? centerId}) async =>
      (await _api.get('/children', query: {'q': q, 'specialistId': specialistId, 'centerId': centerId}))
          .map((d) => (d as List).cast<Map<String, dynamic>>().map(ChildSummary.fromJson).toList());

  Future<Either<Failure, CreatedChild>> create({
    required String fullName,
    String? nameEn,
    String? phone,
    required int ageYears,
    int ageMonths = 0,
    String? specialistId,
    String? centerId,
  }) async {
    final res = await _api.post('/children', {
      'fullName': fullName.trim(),
      if (nameEn != null && nameEn.trim().isNotEmpty) 'nameEn': nameEn.trim(),
      if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      'ageYears': ageYears,
      'ageMonths': ageMonths,
      if (specialistId != null) 'specialistId': specialistId,
      if (centerId != null) 'centerId': centerId,
    });
    return res.map((d) {
      final m = d as Map<String, dynamic>;
      return CreatedChild(
        child: Profile.fromJson(m['child'] as Map<String, dynamic>),
        credentials: Credentials.fromJson(m['credentials'] as Map<String, dynamic>),
      );
    });
  }

  Future<Either<Failure, Credentials>> resetPassword(String id, {String? newPassword}) async =>
      (await _api.post('/children/$id/reset-password', {if (newPassword != null && newPassword.isNotEmpty) 'newPassword': newPassword}))
          .map((d) => Credentials.fromJson((d as Map<String, dynamic>)['credentials'] as Map<String, dynamic>));

  Future<Either<Failure, Profile>> assignSpecialist(String id, String specialistId) async =>
      (await _api.patch('/children/$id/specialist', {'specialistId': specialistId})).map((d) => Profile.fromJson(d as Map<String, dynamic>));
}

import 'package:dartz/dartz.dart' show Either;

import '../../../core/errors/failure.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';
import '../../profile/data/profile_models.dart';

class StaffMember {
  const StaffMember({
    required this.id,
    required this.role,
    required this.username,
    required this.displayName,
    required this.isAdmin,
    required this.isMainAdmin,
    required this.isHidden,
    required this.hasPhoto,
    required this.photoVersion,
    required this.childrenCount,
    this.lastLoginAt,
  });

  final String id;
  final String role;
  final String username;
  final String displayName;
  final bool isAdmin;
  final bool isMainAdmin;
  final bool isHidden;
  final bool hasPhoto;
  final int photoVersion;
  final int childrenCount;
  final DateTime? lastLoginAt;

  factory StaffMember.fromJson(Map<String, dynamic> j) => StaffMember(
        id: str(j['id']),
        role: str(j['role']),
        username: str(j['username']),
        displayName: str(j['displayName']),
        isAdmin: boolOf(j['isAdmin']),
        isMainAdmin: boolOf(j['isMainAdmin']),
        isHidden: boolOf(j['isHidden']),
        hasPhoto: boolOf(j['hasPhoto']),
        photoVersion: intOf(j['photoVersion']),
        childrenCount: intOf(j['childrenCount']),
        lastLoginAt: dateOf(j['lastLoginAt']),
      );
}

class CreatedStaff {
  const CreatedStaff(this.staff, this.credentials, this.loginConflicts);

  final StaffMember staff;
  final Credentials credentials;
  final List<String> loginConflicts;
}

class StaffRepository {
  StaffRepository(this._api);

  final ApiClient _api;

  Future<Either<Failure, List<StaffMember>>> list({String? centerId}) async =>
      (await _api.get('/staff', query: {'centerId': centerId}))
          .map((d) => (d as List).cast<Map<String, dynamic>>().map(StaffMember.fromJson).toList());

  Future<Either<Failure, CreatedStaff>> create({
    required String displayName,
    String? username,
    String? password,
    String? phone,
    String? email,
    bool isAdmin = false,
    String? centerId,
  }) async {
    final res = await _api.post('/staff', {
      'displayName': displayName.trim(),
      if (username != null && username.trim().isNotEmpty) 'username': username.trim().toLowerCase(),
      if (password != null && password.isNotEmpty) 'password': password,
      if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
      'isAdmin': isAdmin,
      if (centerId != null) 'centerId': centerId,
    });
    return res.map((d) {
      final m = d as Map<String, dynamic>;
      return CreatedStaff(
        StaffMember.fromJson(m['staff'] as Map<String, dynamic>),
        Credentials.fromJson(m['credentials'] as Map<String, dynamic>),
        (m['loginConflicts'] as List? ?? const []).map((e) => '$e').toList(),
      );
    });
  }

  Future<Either<Failure, void>> remove(String id, {String? reassignToId}) async =>
      (await _api.delete('/staff/$id', {if (reassignToId != null) 'reassignToId': reassignToId})).map((_) {});

  Future<Either<Failure, StaffMember>> setAdmin(String id, bool isAdmin) async =>
      (await (isAdmin ? _api.post('/staff/$id/admin') : _api.delete('/staff/$id/admin')))
          .map((d) => StaffMember.fromJson(d as Map<String, dynamic>));

  Future<Either<Failure, Credentials>> resetPassword(String id, {String? newPassword}) async =>
      (await _api.post('/staff/$id/reset-password', {if (newPassword != null && newPassword.isNotEmpty) 'newPassword': newPassword}))
          .map((d) => Credentials.fromJson((d as Map<String, dynamic>)['credentials'] as Map<String, dynamic>));
}

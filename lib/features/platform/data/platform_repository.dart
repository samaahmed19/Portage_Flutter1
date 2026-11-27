import 'package:dartz/dartz.dart' show Either;

import '../../../core/errors/failure.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';
import '../../profile/data/profile_models.dart';

class CenterInfo {
  const CenterInfo({
    required this.id,
    required this.name,
    required this.code,
    required this.status,
    required this.staffCount,
    required this.childrenCount,
    this.mainAdminUsername,
    this.phone,
    this.address,
  });

  final String id;
  final String name;
  final String code;
  final String status;
  final int staffCount;
  final int childrenCount;
  final String? mainAdminUsername;
  final String? phone;
  final String? address;

  bool get active => status == 'active';

  factory CenterInfo.fromJson(Map<String, dynamic> j) => CenterInfo(
        id: str(j['id']),
        name: str(j['name']),
        code: str(j['code']),
        status: str(j['status']),
        staffCount: intOf(j['staffCount']),
        childrenCount: intOf(j['childrenCount']),
        mainAdminUsername: strOrNull(j['mainAdminUsername']),
        phone: strOrNull(j['phone']),
        address: strOrNull(j['address']),
      );
}

class CreatedCenter {
  const CreatedCenter(this.center, this.mainAdmin, this.backupAdmin);

  final CenterInfo center;
  final Credentials mainAdmin;
  final Credentials backupAdmin;
}

class PlatformAccount {
  const PlatformAccount({
    required this.id,
    required this.username,
    required this.displayName,
    required this.role,
    required this.isHidden,
    required this.isMainAdmin,
    required this.status,
    this.centerId,
    this.centerName,
  });

  final String id;
  final String username;
  final String displayName;
  final String role;
  final bool isHidden;
  final bool isMainAdmin;
  final String status;
  final String? centerId;
  final String? centerName;

  factory PlatformAccount.fromJson(Map<String, dynamic> j) {
    final c = j['center'] as Map<String, dynamic>?;
    return PlatformAccount(
      id: str(j['id']),
      username: str(j['username']),
      displayName: str(j['displayName']),
      role: str(j['role']),
      isHidden: boolOf(j['isHidden']),
      isMainAdmin: boolOf(j['isMainAdmin']),
      status: str(j['status']),
      centerId: strOrNull(c?['id']),
      centerName: strOrNull(c?['name']),
    );
  }
}

class PlatformRepository {
  PlatformRepository(this._api);

  final ApiClient _api;

  Future<Either<Failure, List<CenterInfo>>> centers() async =>
      (await _api.get('/platform/centers')).map((d) => (d as List).cast<Map<String, dynamic>>().map(CenterInfo.fromJson).toList());

  Future<Either<Failure, CreatedCenter>> createCenter({
    required String name,
    required String code,
    String? phone,
    String? address,
    required String adminName,
    String? adminUsername,
    String? adminPassword,
  }) async {
    final res = await _api.post('/platform/centers', {
      'name': name.trim(),
      'code': code.trim().toLowerCase(),
      if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      if (address != null && address.trim().isNotEmpty) 'address': address.trim(),
      'adminName': adminName.trim(),
      if (adminUsername != null && adminUsername.trim().isNotEmpty) 'adminUsername': adminUsername.trim().toLowerCase(),
      if (adminPassword != null && adminPassword.isNotEmpty) 'adminPassword': adminPassword,
    });
    return res.map((d) {
      final m = d as Map<String, dynamic>;
      return CreatedCenter(
        CenterInfo.fromJson(m['center'] as Map<String, dynamic>),
        Credentials.fromJson(m['mainAdmin'] as Map<String, dynamic>),
        Credentials.fromJson(m['backupAdmin'] as Map<String, dynamic>),
      );
    });
  }

  Future<Either<Failure, CenterInfo>> setCenterStatus(String id, bool active) async =>
      (await _api.patch('/platform/centers/$id', {'status': active ? 'active' : 'suspended'}))
          .map((d) => CenterInfo.fromJson(d as Map<String, dynamic>));

  Future<Either<Failure, Credentials>> resetBackupAdmin(String centerId) async =>
      (await _api.post('/platform/centers/$centerId/backup-admin/reset')).map((d) => Credentials.fromJson(d as Map<String, dynamic>));

  Future<Either<Failure, List<PlatformAccount>>> accounts({String? centerId, String? role, String? q}) async =>
      (await _api.get('/platform/accounts', query: {'centerId': centerId, 'role': role, 'q': q}))
          .map((d) => (d as List).cast<Map<String, dynamic>>().map(PlatformAccount.fromJson).toList());

  Future<Either<Failure, void>> move(String id, {required String centerId, String? specialistId}) async =>
      (await _api.patch('/platform/accounts/$id/move', {'centerId': centerId, if (specialistId != null) 'specialistId': specialistId}))
          .map((_) {});

  Future<Either<Failure, void>> setStatus(String id, bool active) async =>
      (await _api.patch('/platform/accounts/$id/status', {'status': active ? 'active' : 'disabled'})).map((_) {});

  Future<Either<Failure, Credentials>> resetPassword(String id) async =>
      (await _api.post('/platform/accounts/$id/reset-password'))
          .map((d) => Credentials.fromJson((d as Map<String, dynamic>)['credentials'] as Map<String, dynamic>));
}

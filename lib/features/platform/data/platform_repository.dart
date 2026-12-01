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

/// Phase 8: the owner's overview: platform totals and one row per center. No child names or records.
class PlatformOverview {
  const PlatformOverview({required this.totals, required this.centers});

  final Map<String, int> totals;
  final List<CenterActivity> centers;

  int total(String k) => totals[k] ?? 0;

  factory PlatformOverview.fromJson(Map<String, dynamic> j) => PlatformOverview(
        totals: (j['totals'] as Map<String, dynamic>? ?? const {}).map((k, v) => MapEntry(k, intOf(v))),
        centers: listOf(j['centers']).map(CenterActivity.fromJson).toList(),
      );
}

class CenterActivity {
  const CenterActivity({
    required this.id,
    required this.name,
    required this.code,
    required this.status,
    required this.staffCount,
    required this.childrenCount,
    required this.active30d,
    this.lastSignInAt,
  });

  final String id;
  final String name;
  final String code;
  final String status;
  final int staffCount;
  final int childrenCount;
  final int active30d;
  final DateTime? lastSignInAt;

  bool get active => status == 'active';

  factory CenterActivity.fromJson(Map<String, dynamic> j) => CenterActivity(
        id: str(j['id']),
        name: str(j['name']),
        code: str(j['code']),
        status: str(j['status']),
        staffCount: intOf(j['staffCount']),
        childrenCount: intOf(j['childrenCount']),
        active30d: intOf(j['active30d']),
        lastSignInAt: dateOf(j['lastSignInAt']),
      );
}

class PlatformRepository {
  PlatformRepository(this._api);

  final ApiClient _api;

  Future<Either<Failure, PlatformOverview>> overview() async =>
      (await _api.get('/platform/overview')).map((d) => PlatformOverview.fromJson(d as Map<String, dynamic>));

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

  Future<Either<Failure, void>> setStatus(String id, bool active) async =>
      (await _api.patch('/platform/accounts/$id/status', {'status': active ? 'active' : 'disabled'})).map((_) {});

  Future<Either<Failure, Credentials>> resetPassword(String id) async =>
      (await _api.post('/platform/accounts/$id/reset-password'))
          .map((d) => Credentials.fromJson((d as Map<String, dynamic>)['credentials'] as Map<String, dynamic>));
}

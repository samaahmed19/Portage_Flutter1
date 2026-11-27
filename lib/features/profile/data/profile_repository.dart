import 'dart:typed_data';

import 'package:dartz/dartz.dart' show Either;

import '../../../core/errors/failure.dart';
import '../../../core/network/api_client.dart';
import 'account_target.dart';
import 'profile_models.dart';

class ProfileRepository {
  ProfileRepository(this._api);

  final ApiClient _api;

  Future<Either<Failure, Profile>> load(AccountTarget t) async {
    final res = await _api.get(t.profilePath);
    return res.map((d) {
      final map = d as Map<String, dynamic>;
      // GET /staff/:id wraps the profile.
      return Profile.fromJson(t.kind == TargetKind.staff ? map['profile'] as Map<String, dynamic> : map);
    });
  }

  Future<Either<Failure, Profile>> update(AccountTarget t, Map<String, dynamic> body) async =>
      (await _api.patch(t.updatePath, body)).map((d) => Profile.fromJson(d as Map<String, dynamic>));

  Future<Either<Failure, Profile>> replaceContacts(AccountTarget t, List<Contact> contacts) async =>
      (await _api.put(t.contactsPath, {'contacts': contacts.map((c) => c.toJson()).toList()}))
          .map((d) => Profile.fromJson(d as Map<String, dynamic>));

  Future<Either<Failure, Profile>> uploadPhoto(AccountTarget t, Uint8List bytes, String name) async =>
      (await _api.upload(t.photoPath!, 'photo', bytes, name)).map((d) => Profile.fromJson(d as Map<String, dynamic>));

  Future<Either<Failure, Profile>> removePhoto() async =>
      (await _api.delete('/profile/photo')).map((d) => Profile.fromJson(d as Map<String, dynamic>));

  Future<Either<Failure, void>> changePassword(String current, String next) async =>
      (await _api.post('/auth/change-password', {'currentPassword': current, 'newPassword': next})).map((_) {});

  Future<Either<Failure, List<SessionInfo>>> sessions(AccountTarget t) async =>
      (await _api.get(t.sessionsPath)).map((d) => (d as List).cast<Map<String, dynamic>>().map(SessionInfo.fromJson).toList());

  Future<Either<Failure, void>> revokeSession(AccountTarget t, String sid) async => (await _api.delete(t.sessionPath(sid)!)).map((_) {});

  Future<Either<Failure, void>> revokeAll(AccountTarget t) async => (await _api.post(t.revokeAllPath)).map((_) {});
}

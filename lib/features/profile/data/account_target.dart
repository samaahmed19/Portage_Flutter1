/// Whose profile/devices a screen works on: the signed-in account, a child, or a staff member.
class AccountTarget {
  const AccountTarget._(this.kind, this.id);

  const AccountTarget.me() : this._(TargetKind.me, null);
  const AccountTarget.child(String id) : this._(TargetKind.child, id);
  const AccountTarget.staff(String id) : this._(TargetKind.staff, id);

  final TargetKind kind;
  final String? id;

  bool get isMe => kind == TargetKind.me;

  String get profilePath => switch (kind) {
        TargetKind.me => '/profile',
        TargetKind.child => '/children/$id',
        TargetKind.staff => '/staff/$id',
      };

  String get updatePath => isMe ? '/profile' : '$profilePath/profile';
  String get contactsPath => isMe ? '/profile/contacts' : '$profilePath/contacts';

  /// Staff photos are changed by the person themselves only.
  String? get photoPath => switch (kind) {
        TargetKind.me => '/profile/photo',
        TargetKind.child => '/children/$id/photo',
        TargetKind.staff => null,
      };

  String get sessionsPath => isMe ? '/auth/sessions' : '$profilePath/sessions';

  /// Revoking a single device is offered for yourself and for children.
  String? sessionPath(String sid) => switch (kind) {
        TargetKind.me => '/auth/sessions/$sid',
        TargetKind.child => '/children/$id/sessions/$sid',
        TargetKind.staff => null,
      };

  String get revokeAllPath => isMe ? '/auth/sessions/revoke-others' : '$profilePath/sessions/revoke-all';
}

enum TargetKind { me, child, staff }

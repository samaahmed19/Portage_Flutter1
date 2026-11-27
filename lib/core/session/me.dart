import 'package:equatable/equatable.dart';

enum AppRole { platformOwner, centerAdmin, specialist, child }

AppRole roleFrom(String v) => switch (v) {
      'platform_owner' => AppRole.platformOwner,
      'center_admin' => AppRole.centerAdmin,
      'specialist' => AppRole.specialist,
      _ => AppRole.child,
    };

/// The signed-in account (GET /auth/me).
class Me extends Equatable {
  const Me({
    required this.id,
    required this.username,
    required this.displayName,
    required this.role,
    required this.isAdmin,
    required this.isMainAdmin,
    this.isGuest = false,
    required this.locale,
    required this.theme,
    required this.photoVersion,
    required this.hasPhoto,
    required this.usesDefaultPassword,
    this.centerName,
    this.specialistName,
    this.profileComplete = true,
    required this.raw,
  });

  final String id;
  final String username;
  final String displayName;
  final AppRole role;
  final bool isAdmin;
  final bool isMainAdmin;

  /// Exploring read-only without an account (showcase center).
  final bool isGuest;
  final String locale;
  final String theme;
  final int photoVersion;
  final bool hasPhoto;
  final bool usesDefaultPassword;
  final String? centerName;
  final String? specialistName;
  final bool profileComplete;
  final Map<String, dynamic> raw;

  bool get isPlatform => role == AppRole.platformOwner;
  bool get isChild => role == AppRole.child;
  bool get isStaff => role == AppRole.centerAdmin || role == AppRole.specialist;

  /// Center admin rights: the center_admin role, or a specialist granted admin.
  bool get canManageCenter => !isGuest && (role == AppRole.centerAdmin || (role == AppRole.specialist && isAdmin));

  /// May change data (guests only look around).
  bool get canEdit => !isGuest;

  factory Me.fromJson(Map<String, dynamic> j) {
    final center = j['center'] as Map<String, dynamic>?;
    final child = j['child'] as Map<String, dynamic>?;
    return Me(
      id: j['id'] as String,
      username: j['username'] as String,
      displayName: j['displayName'] as String? ?? '',
      role: roleFrom(j['role'] as String),
      isAdmin: j['isAdmin'] as bool? ?? false,
      isMainAdmin: j['isMainAdmin'] as bool? ?? false,
      isGuest: j['isGuest'] as bool? ?? false,
      locale: j['locale'] as String? ?? 'ar',
      theme: j['theme'] as String? ?? 'system',
      photoVersion: (j['photoVersion'] as num?)?.toInt() ?? 0,
      hasPhoto: j['hasPhoto'] as bool? ?? false,
      usesDefaultPassword: j['usesDefaultPassword'] as bool? ?? false,
      centerName: center?['name'] as String?,
      specialistName: child?['specialistName'] as String?,
      profileComplete: child == null ? true : (child['profileComplete'] as bool? ?? false),
      raw: j,
    );
  }

  @override
  List<Object?> get props => [id, username, displayName, role, isAdmin, isGuest, locale, theme, photoVersion, usesDefaultPassword, profileComplete];
}

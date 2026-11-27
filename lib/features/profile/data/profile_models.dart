import '../../../core/utils/json.dart';

class Contact {
  const Contact({this.id, required this.kind, required this.value, this.label, this.isPrimary = false, this.loginEnabled = false});

  final String? id;
  final String kind;
  final String value;
  final String? label;
  final bool isPrimary;
  final bool loginEnabled;

  factory Contact.fromJson(Map<String, dynamic> j) => Contact(
        id: strOrNull(j['id']),
        kind: str(j['kind']),
        value: str(j['value']),
        label: strOrNull(j['label']),
        isPrimary: boolOf(j['isPrimary']),
        loginEnabled: boolOf(j['loginEnabled']),
      );

  Map<String, dynamic> toJson() => {'kind': kind, 'value': value, if (label != null && label!.isNotEmpty) 'label': label, 'isPrimary': isPrimary};
}

class ChildInfo {
  const ChildInfo({
    required this.fullName,
    this.nameEn,
    this.birthDate,
    required this.ageMonthsAtEntry,
    required this.ageMonthsNow,
    this.gender,
    this.guardianName,
    this.guardianRelation,
    this.address,
    this.notes,
    this.specialistId,
    this.specialistName,
    required this.profileComplete,
    required this.missing,
  });

  final String fullName;
  final String? nameEn;
  final String? birthDate;
  final int ageMonthsAtEntry;
  final int ageMonthsNow;
  final String? gender;
  final String? guardianName;
  final String? guardianRelation;
  final String? address;
  final String? notes;
  final String? specialistId;
  final String? specialistName;
  final bool profileComplete;
  final List<String> missing;

  factory ChildInfo.fromJson(Map<String, dynamic> j) {
    final sp = j['specialist'] as Map<String, dynamic>?;
    return ChildInfo(
      fullName: str(j['fullName']),
      nameEn: strOrNull(j['nameEn']),
      birthDate: strOrNull(j['birthDate']),
      ageMonthsAtEntry: intOf(j['ageMonthsAtEntry']),
      ageMonthsNow: intOf(j['ageMonthsNow']),
      gender: strOrNull(j['gender']),
      guardianName: strOrNull(j['guardianName']),
      guardianRelation: strOrNull(j['guardianRelation']),
      address: strOrNull(j['address']),
      notes: strOrNull(j['notes']),
      specialistId: strOrNull(sp?['id']),
      specialistName: strOrNull(sp?['name']),
      profileComplete: boolOf(j['profileComplete']),
      missing: (j['missing'] as List? ?? const []).map((e) => '$e').toList(),
    );
  }
}

/// GET /profile, GET /children/:id, GET /staff/:id → profile.
class Profile {
  const Profile({
    required this.id,
    required this.role,
    required this.username,
    required this.displayName,
    required this.isAdmin,
    required this.isMainAdmin,
    required this.hasPhoto,
    required this.photoVersion,
    required this.usesDefaultPassword,
    required this.contacts,
    this.lastLoginAt,
    this.createdAt,
    this.child,
    this.loginConflicts = const [],
  });

  final String id;
  final String role;
  final String username;
  final String displayName;
  final bool isAdmin;
  final bool isMainAdmin;
  final bool hasPhoto;
  final int photoVersion;
  final bool usesDefaultPassword;
  final List<Contact> contacts;
  final DateTime? lastLoginAt;
  final DateTime? createdAt;
  final ChildInfo? child;
  final List<String> loginConflicts;

  bool get isChild => role == 'child';

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: str(j['id']),
        role: str(j['role']),
        username: str(j['username']),
        displayName: str(j['displayName']),
        isAdmin: boolOf(j['isAdmin']),
        isMainAdmin: boolOf(j['isMainAdmin']),
        hasPhoto: boolOf(j['hasPhoto']),
        photoVersion: intOf(j['photoVersion']),
        usesDefaultPassword: boolOf(j['usesDefaultPassword']),
        contacts: listOf(j['contacts']).map(Contact.fromJson).toList(),
        lastLoginAt: dateOf(j['lastLoginAt']),
        createdAt: dateOf(j['createdAt']),
        child: j['child'] == null ? null : ChildInfo.fromJson(j['child'] as Map<String, dynamic>),
        loginConflicts: (j['loginConflicts'] as List? ?? const []).map((e) => '$e').toList(),
      );
}

class SessionInfo {
  const SessionInfo({required this.id, required this.deviceName, required this.platform, required this.ip, required this.lastSeenAt, required this.createdAt, required this.current});

  final String id;
  final String? deviceName;
  final String? platform;
  final String? ip;
  final DateTime? lastSeenAt;
  final DateTime? createdAt;
  final bool current;

  factory SessionInfo.fromJson(Map<String, dynamic> j) => SessionInfo(
        id: str(j['id']),
        deviceName: strOrNull(j['deviceName']),
        platform: strOrNull(j['platform']),
        ip: strOrNull(j['ip']),
        lastSeenAt: dateOf(j['lastSeenAt']),
        createdAt: dateOf(j['createdAt']),
        current: boolOf(j['current']),
      );
}

class Credentials {
  const Credentials({required this.username, required this.password});

  final String username;
  final String password;

  factory Credentials.fromJson(Map<String, dynamic> j) => Credentials(username: str(j['username']), password: str(j['password']));
}

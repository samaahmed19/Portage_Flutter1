import 'dart:typed_data';

import 'package:dartz/dartz.dart' show Either;

import '../../../core/errors/failure.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';

/// Where a member's card sits.
const devGroups = ['supervisor', 'co_supervisor', 'student', 'other'];

/// Card colours are names of theme tokens (mapped in the page), never raw colour values.
const devColors = ['teal', 'sea', 'sun', 'sage', 'sand'];

/// Contact link types, in the order they are offered.
const devLinkTypes = ['whatsapp', 'phone', 'email', 'linkedin', 'github', 'facebook', 'website'];

class DevLink {
  const DevLink({required this.type, required this.value, this.label = ''});

  final String type;
  final String value;
  final String label;

  factory DevLink.fromJson(Map<String, dynamic> j) => DevLink(type: str(j['type']), value: str(j['value']), label: str(j['label']));

  Map<String, dynamic> toJson() => {'type': type, 'value': value, if (label.isNotEmpty) 'label': label};

  /// The address to open (ported from CS Gawda's DevLinks.resolve). WhatsApp opens with a greeting.
  Uri? resolve({String greeting = ''}) {
    final v = value.trim();
    if (v.isEmpty) return null;
    String digits(String s) => s.replaceAll(RegExp(r'[^0-9]'), '');
    switch (type) {
      case 'whatsapp':
        var d = digits(v);
        if (d.startsWith('00')) d = d.substring(2);
        if (d.startsWith('0')) d = '20${d.substring(1)}'; // Egyptian national number
        return Uri.https('wa.me', '/$d', greeting.isEmpty ? null : {'text': greeting});
      case 'phone':
        return Uri(scheme: 'tel', path: v.replaceAll(RegExp(r'[^0-9+]'), ''));
      case 'email':
        return Uri(scheme: 'mailto', path: v);
      default:
        final u = Uri.tryParse(v.contains('://') ? v : 'https://$v');
        return (u != null && (u.scheme == 'https' || u.scheme == 'http') && u.host.isNotEmpty) ? u : null;
    }
  }
}

class DevMember {
  const DevMember({
    required this.id,
    required this.group,
    required this.nameAr,
    required this.nameEn,
    this.roleAr = '',
    this.roleEn = '',
    this.bioAr = '',
    this.bioEn = '',
    this.studentId = '',
    this.dept = '',
    this.color = 'teal',
    this.links = const [],
    this.photoVersion,
  });

  final String id;
  final String group;
  final String nameAr, nameEn, roleAr, roleEn, bioAr, bioEn, studentId, dept, color;
  final List<DevLink> links;

  /// null = no photo.
  final int? photoVersion;

  String name(bool ar) => ar ? (nameAr.isEmpty ? nameEn : nameAr) : (nameEn.isEmpty ? nameAr : nameEn);
  String role(bool ar) => ar ? (roleAr.isEmpty ? roleEn : roleAr) : (roleEn.isEmpty ? roleAr : roleEn);
  String bio(bool ar) => ar ? (bioAr.isEmpty ? bioEn : bioAr) : (bioEn.isEmpty ? bioAr : bioEn);

  factory DevMember.fromJson(Map<String, dynamic> j) => DevMember(
        id: str(j['id']),
        group: devGroups.contains(j['group']) ? str(j['group']) : 'other',
        nameAr: str(j['nameAr']),
        nameEn: str(j['nameEn']),
        roleAr: str(j['roleAr']),
        roleEn: str(j['roleEn']),
        bioAr: str(j['bioAr']),
        bioEn: str(j['bioEn']),
        studentId: str(j['studentId']),
        dept: str(j['dept']),
        color: devColors.contains(j['color']) ? str(j['color']) : 'teal',
        links: listOf(j['links']).map(DevLink.fromJson).toList(),
        photoVersion: j['photoVersion'] == null ? null : intOf(j['photoVersion']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'group': group,
        'nameAr': nameAr,
        'nameEn': nameEn,
        'roleAr': roleAr,
        'roleEn': roleEn,
        'bioAr': bioAr,
        'bioEn': bioEn,
        'studentId': studentId,
        'dept': dept,
        'color': color,
        'links': [for (final x in links) x.toJson()],
      };
}

/// A new member id: lower-case letters / digits / dash, unique in [taken].
String newMemberId(String name, Iterable<String> taken) {
  final base = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
  final stem = base.isEmpty ? 'member' : (base.length > 30 ? base.substring(0, 30) : base);
  final used = taken.toSet();
  var id = stem;
  for (var i = 2; used.contains(id); i++) {
    id = '$stem-$i';
  }
  return id;
}

/// Phase 7: the development team, from the server (public read; the platform owner edits).
class DevTeamRepository {
  DevTeamRepository(this._api);

  final ApiClient _api;
  static final Map<String, Uint8List> _photos = {};

  List<DevMember> _members(dynamic d) => listOf((d as Map<String, dynamic>)['members']).map(DevMember.fromJson).toList();

  Future<Either<Failure, List<DevMember>>> load() async => (await _api.get('/dev-team')).map(_members);

  Future<Either<Failure, List<DevMember>>> save(List<DevMember> members) async =>
      (await _api.put('/dev-team', {'members': [for (final m in members) m.toJson()]})).map(_members);

  Future<Either<Failure, List<DevMember>>> setPhoto(String memberId, Uint8List bytes, String name) async =>
      (await _api.upload('/dev-team/members/$memberId/photo', 'photo', bytes, name)).map(_members);

  Future<Either<Failure, List<DevMember>>> removePhoto(String memberId) async =>
      (await _api.delete('/dev-team/members/$memberId/photo')).map(_members);

  /// The photo bytes, cached by id and version (a new photo has a new version).
  Future<Uint8List?> photo(DevMember m) async {
    if (m.photoVersion == null) return null;
    final key = '${m.id}:${m.photoVersion}';
    final hit = _photos[key];
    if (hit != null) return hit;
    final res = await _api.bytes('/dev-team/members/${m.id}/photo?v=${m.photoVersion}');
    return res.fold((_) => null, (b) => _photos[key] = b);
  }
}

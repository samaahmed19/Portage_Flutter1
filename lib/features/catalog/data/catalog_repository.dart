import 'dart:typed_data';

import 'package:dartz/dartz.dart' show Either;

import '../../../core/errors/failure.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';

class PortageDomain {
  const PortageDomain({required this.id, required this.nameAr, required this.nameEn, required this.inAssessment, required this.activities});

  final String id;
  final String nameAr;
  final String nameEn;
  final bool inAssessment;
  final int activities;

  String name(String locale) => locale == 'ar' ? nameAr : nameEn;

  factory PortageDomain.fromJson(Map<String, dynamic> j) => PortageDomain(
        id: str(j['id']),
        nameAr: str(j['nameAr']),
        nameEn: str(j['nameEn']),
        inAssessment: boolOf(j['inAssessment']),
        activities: intOf(j['activities']),
      );
}

class Activity {
  const Activity({
    this.id,
    required this.domainId,
    required this.itemNo,
    this.ageLabel,
    required this.ageFromMonths,
    required this.ageToMonths,
    required this.textAr,
    this.textEn,
    this.notes,
    this.warnings = const [],
    this.errors = const [],
    this.line,
  });

  final String? id;
  final String domainId;
  final int itemNo;
  final String? ageLabel;
  final int ageFromMonths;
  final int ageToMonths;
  final String textAr;
  final String? textEn;
  final String? notes;

  /// Import preview only.
  final List<String> warnings;
  final List<String> errors;
  final int? line;

  factory Activity.fromJson(Map<String, dynamic> j) => Activity(
        id: strOrNull(j['id']),
        domainId: str(j['domainId']),
        itemNo: intOf(j['itemNo']),
        ageLabel: strOrNull(j['ageLabel']),
        ageFromMonths: intOf(j['ageFromMonths']),
        ageToMonths: intOf(j['ageToMonths']),
        textAr: str(j['textAr']),
        textEn: strOrNull(j['textEn']),
        notes: strOrNull(j['notes']),
        warnings: (j['warnings'] as List? ?? const []).map((e) => '$e').toList(),
        errors: (j['errors'] as List? ?? const []).map((e) => '$e').toList(),
        line: j['line'] == null ? null : intOf(j['line']),
      );

  Activity copyWith({String? domainId, int? itemNo, String? ageLabel, int? ageFromMonths, int? ageToMonths, String? textAr, String? notes, List<String>? errors}) =>
      Activity(
        id: id,
        domainId: domainId ?? this.domainId,
        itemNo: itemNo ?? this.itemNo,
        ageLabel: ageLabel ?? this.ageLabel,
        ageFromMonths: ageFromMonths ?? this.ageFromMonths,
        ageToMonths: ageToMonths ?? this.ageToMonths,
        textAr: textAr ?? this.textAr,
        textEn: textEn,
        notes: notes ?? this.notes,
        warnings: warnings,
        errors: errors ?? this.errors,
        line: line,
      );

  Map<String, dynamic> toJson() => {
        'domainId': domainId,
        'itemNo': itemNo,
        if (ageLabel != null && ageLabel!.isNotEmpty) 'ageLabel': ageLabel,
        'ageFromMonths': ageFromMonths,
        'ageToMonths': ageToMonths,
        'textAr': textAr,
        if (textEn != null && textEn!.isNotEmpty) 'textEn': textEn,
        if (notes != null && notes!.isNotEmpty) 'notes': notes,
      };

  bool get valid => errors.isEmpty && domainId.isNotEmpty && textAr.trim().isNotEmpty && itemNo > 0 && ageToMonths >= ageFromMonths;
}

class ImportPreview {
  const ImportPreview({required this.format, required this.fileName, required this.headerErrors, required this.rows});

  final String format;
  final String? fileName;
  final List<String> headerErrors;
  final List<Activity> rows;

  factory ImportPreview.fromJson(Map<String, dynamic> j) {
    final rows = listOf(j['rows']).map((r) {
      // Preview rows may miss the domain/number/age when they have errors.
      final fixed = Map<String, dynamic>.from(r)
        ..putIfAbsent('domainId', () => '')
        ..update('domainId', (v) => v ?? '')
        ..update('itemNo', (v) => v ?? 0, ifAbsent: () => 0)
        ..update('ageFromMonths', (v) => v ?? 0, ifAbsent: () => 0)
        ..update('ageToMonths', (v) => v ?? 0, ifAbsent: () => 0);
      return Activity.fromJson(fixed);
    }).toList();
    return ImportPreview(
      format: str(j['format']),
      fileName: strOrNull(j['fileName']),
      headerErrors: (j['headerErrors'] as List? ?? const []).map((e) => '$e').toList(),
      rows: rows,
    );
  }
}

class CatalogRepository {
  CatalogRepository(this._api);

  final ApiClient _api;

  Future<Either<Failure, List<PortageDomain>>> domains() async =>
      (await _api.get('/catalog/domains')).map((d) => (d as List).cast<Map<String, dynamic>>().map(PortageDomain.fromJson).toList());

  Future<Either<Failure, PortageDomain>> setInAssessment(String id, bool value) async =>
      (await _api.patch('/catalog/domains/$id', {'inAssessment': value})).map((d) => PortageDomain.fromJson(d as Map<String, dynamic>));

  Future<Either<Failure, List<Activity>>> activities({String? domainId, String? q}) async =>
      (await _api.get('/catalog/activities', query: {'domainId': domainId, 'q': q}))
          .map((d) => (d as List).cast<Map<String, dynamic>>().map(Activity.fromJson).toList());

  Future<Either<Failure, Activity>> create(Activity a) async =>
      (await _api.post('/catalog/activities', a.toJson())).map((d) => Activity.fromJson(d as Map<String, dynamic>));

  Future<Either<Failure, Activity>> update(Activity a) async {
    final body = a.toJson()..remove('domainId');
    return (await _api.patch('/catalog/activities/${a.id}', body)).map((d) => Activity.fromJson(d as Map<String, dynamic>));
  }

  Future<Either<Failure, void>> remove(String id) async => (await _api.delete('/catalog/activities/$id')).map((_) {});

  Future<Either<Failure, ImportPreview>> preview(Uint8List bytes, String name) async =>
      (await _api.upload('/catalog/import/preview', 'file', bytes, name)).map((d) => ImportPreview.fromJson(d as Map<String, dynamic>));

  Future<Either<Failure, Map<String, dynamic>>> commit(String mode, List<Activity> rows) async =>
      (await _api.post('/catalog/import/commit', {'mode': mode, 'rows': rows.map((r) => r.toJson()).toList()}))
          .map((d) => d as Map<String, dynamic>);

  Future<Either<Failure, Uint8List>> exportFile(String format, {bool template = false}) =>
      _api.bytes('/catalog/${template ? 'template' : 'export'}?format=$format');
}

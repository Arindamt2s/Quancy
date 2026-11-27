import 'package:quincy/Inspections/BodyArt/Model/BodyArtItemModel.dart';

/// Shared parsing helpers for the Body Art Building models.
int _i(dynamic v, [int def = 0]) =>
    v is int ? v : int.tryParse(v?.toString() ?? '') ?? def;

int? _iOrNull(dynamic v) =>
    v is int ? v : int.tryParse(v?.toString() ?? '');

String? _s(dynamic v) {
  if (v == null) return null;
  final t = v.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  return t.isEmpty ? null : t;
}

/// First non-empty value of [keys] in [j].
String? _pick(Map<String, dynamic> j, List<String> keys) {
  for (final k in keys) {
    final v = _s(j[k]);
    if (v != null) return v;
  }
  return null;
}

// ---------------------------------------------------------------------------
// /body-art/sections-list
// ---------------------------------------------------------------------------

/// One section of the Building checklist (items are grouped by section).
class BuildingBodyArtSectionModel {
  final int id;
  final String name;
  final int sortOrder;
  final int status;
  final Map<String, dynamic> raw;

  const BuildingBodyArtSectionModel({
    required this.id,
    required this.name,
    required this.raw,
    this.sortOrder = 0,
    this.status = 1,
  });

  bool get isActive => status == 1;

  factory BuildingBodyArtSectionModel.fromJson(Map<String, dynamic> j,
      {int sort = 0}) {
    return BuildingBodyArtSectionModel(
      id: _i(j['id']),
      name: _pick(j, ['name', 'section_name', 'title']) ?? '',
      sortOrder: _i(j['sort_order'] ?? j['order'], sort),
      status: _i(j['status'], 1),
      raw: Map<String, dynamic>.from(j),
    );
  }

  Map<String, Object?> toDb() => {
        'id': id,
        'name': name,
        'sort_order': sortOrder,
        'status': status,
      };

  factory BuildingBodyArtSectionModel.fromDb(Map<String, Object?> row) =>
      BuildingBodyArtSectionModel.fromJson(Map<String, dynamic>.from(row));
}

// ---------------------------------------------------------------------------
// /body-art/items-list
// ---------------------------------------------------------------------------

/// A Building checklist item = the normal [BodyArtItemModel]
/// (answer_type → YES/NO and/or comment) + the section it belongs to.
class BuildingBodyArtItemModel {
  final BodyArtItemModel item;
  final int? sectionId;

  const BuildingBodyArtItemModel({required this.item, this.sectionId});

  int get id => item.id;
  String get name => item.name;
  String? get code => item.code;
  String get answerType => item.answerType;
  int get sortOrder => item.sortOrder;
  bool get hasYesNo => item.hasYesNo;
  bool get hasText => item.hasText;
  bool get isActive => item.isActive;

  factory BuildingBodyArtItemModel.fromJson(Map<String, dynamic> j,
      {int sort = 0}) {
    return BuildingBodyArtItemModel(
      item: BodyArtItemModel.fromJson(j, sort: sort),
      sectionId: _iOrNull(j['section_id'] ?? j['sectionId'] ??
          (j['section'] is Map ? (j['section'] as Map)['id'] : null)),
    );
  }

  Map<String, Object?> toDb() => {
        ...item.toDb(),
        'section_id': sectionId,
      };

  factory BuildingBodyArtItemModel.fromDb(Map<String, Object?> row) =>
      BuildingBodyArtItemModel.fromJson(Map<String, dynamic>.from(row));
}

// ---------------------------------------------------------------------------
// /body-art/get-inspection-shedules-by-pagination
// ---------------------------------------------------------------------------

/// One scheduled Building inspection. The full API object is kept in [raw].
class BuildingBodyArtScheduleModel {
  final int id;
  final String? jobCode;
  final int? permitId;
  final String? permitNumber;
  final String? facilityName;
  final String? facilityAddress;
  final String? scheduleDate;
  final String? scheduleTime;
  final int? inspectorId;
  final String? inspectorName;
  final String? inspectionPurpose;
  final String? status;
  final Map<String, dynamic> raw;

  const BuildingBodyArtScheduleModel({
    required this.id,
    required this.raw,
    this.jobCode,
    this.permitId,
    this.permitNumber,
    this.facilityName,
    this.facilityAddress,
    this.scheduleDate,
    this.scheduleTime,
    this.inspectorId,
    this.inspectorName,
    this.inspectionPurpose,
    this.status,
  });

  factory BuildingBodyArtScheduleModel.fromJson(Map<String, dynamic> j) {
    // Permit fields may be flat or nested under "permit".
    final permit = j['permit'] is Map
        ? Map<String, dynamic>.from(j['permit'] as Map)
        : const <String, dynamic>{};
    final inspector = j['inspector'] is Map
        ? Map<String, dynamic>.from(j['inspector'] as Map)
        : const <String, dynamic>{};

    final inspectorName = _pick(j, ['inspector_name']) ??
        [_s(inspector['first_name']), _s(inspector['last_name'])]
            .whereType<String>()
            .join(' ')
            .trim();

    return BuildingBodyArtScheduleModel(
      id: _i(j['id']),
      raw: Map<String, dynamic>.from(j),
      jobCode: _pick(j, ['job_code', 'jobCode']),
      permitId: _iOrNull(j['body_art_permit_id'] ?? j['permit_id'] ?? permit['id']),
      permitNumber: _pick(j, ['permit_number']) ?? _s(permit['permit_number']),
      facilityName: _pick(j, ['facility_name']) ?? _s(permit['facility_name']),
      facilityAddress:
          _pick(j, ['facility_address']) ?? _s(permit['facility_address']),
      scheduleDate: _pick(j, ['schedule_date', 'inspection_date', 'date']),
      scheduleTime: _pick(j, ['schedule_time', 'inspection_time', 'time']),
      inspectorId: _iOrNull(j['inspector_id'] ?? inspector['id']),
      inspectorName: inspectorName.isEmpty ? null : inspectorName,
      inspectionPurpose:
          _pick(j, ['inspection_purpose', 'purpose', 'inspection_type']),
      status: _pick(j, ['status']),
    );
  }

  Map<String, dynamic> toJson() => raw;

  /// Text used by the search box (lower-case).
  String get searchText => [
        jobCode,
        facilityName,
        permitNumber,
        facilityAddress,
        inspectorName,
        scheduleDate,
      ].whereType<String>().join(' ').toLowerCase();
}

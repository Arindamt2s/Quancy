import 'dart:convert';

/// One row of GET /rooming/get-inspection-shedules-by-pagination.
/// The nested "inspector" object is flattened into inspector_* columns and
/// the whole API object is kept in raw_json.
class RoomingInspectionScheduleModel {
  final int id;
  final int? permitId;
  final int? previousInspectionId;
  final int? inspectorId;
  final String? jobCode;
  final String? scheduleDate;
  final int? inspectionStatus;
  final int? status;
  final String? inspectorFirstName;
  final String? inspectorLastName;
  final String? createdAt;
  final String? updatedAt;
  final String? deletedAt;
  final Map<String, dynamic> raw;

  // From the LEFT JOIN with rooming_permits
  final String? permitNumber;
  final String? establishmentName;
  final String? businessAddress;
  final String? ownerName;

  const RoomingInspectionScheduleModel({
    required this.id,
    this.permitId,
    this.previousInspectionId,
    this.inspectorId,
    this.jobCode,
    this.scheduleDate,
    this.inspectionStatus,
    this.status,
    this.inspectorFirstName,
    this.inspectorLastName,
    this.createdAt,
    this.updatedAt,
    this.deletedAt,
    this.raw = const {},
    this.permitNumber,
    this.establishmentName,
    this.businessAddress,
    this.ownerName,
  });

  static int? _int(dynamic v) => v is int ? v : int.tryParse('${v ?? ''}');

  /// "Active" → 1, "Inactive" → 0, numbers as they are.
  static int? _status(dynamic v) {
    if (v == null) return null;
    final t = '$v'.trim().toLowerCase();
    if (t == 'active') return 1;
    if (t == 'inactive' || t == 'deleted') return 0;
    return _int(v);
  }

  static String? _text(dynamic v) {
    final s = v?.toString().trim();
    return (s == null || s.isEmpty) ? null : s;
  }

  factory RoomingInspectionScheduleModel.fromJson(Map<String, dynamic> j) {
    final inspector =
        j['inspector'] is Map ? j['inspector'] as Map : const {};
    return RoomingInspectionScheduleModel(
      id: _int(j['id']) ?? 0,
      permitId: _int(j['rooming_permit_id'] ?? j['permit_id']),
      previousInspectionId: _int(j['previous_inspection_id']),
      inspectorId: _int(j['inspector_id']),
      jobCode: _text(j['job_code']),
      scheduleDate: _text(j['schedule_date']),
      inspectionStatus: _int(j['inspection_status']),
      status: _status(j['status']),
      inspectorFirstName: _text(inspector['first_name']),
      inspectorLastName: _text(inspector['last_name']),
      createdAt: _text(j['created_at']),
      updatedAt: _text(j['updated_at']),
      deletedAt: _text(j['deleted_at']),
      raw: j,
    );
  }

  factory RoomingInspectionScheduleModel.fromDb(Map<String, dynamic> m) =>
      RoomingInspectionScheduleModel(
        id: _int(m['id']) ?? 0,
        permitId: _int(m['permit_id']),
        previousInspectionId: _int(m['previous_inspection_id']),
        inspectorId: _int(m['inspector_id']),
        jobCode: _text(m['job_code']),
        scheduleDate: _text(m['schedule_date']),
        inspectionStatus: _int(m['inspection_status']),
        status: _int(m['status']),
        inspectorFirstName: _text(m['inspector_first_name']),
        inspectorLastName: _text(m['inspector_last_name']),
        createdAt: _text(m['created_at']),
        updatedAt: _text(m['updated_at']),
        deletedAt: _text(m['deleted_at']),
        permitNumber: _text(m['p_permit_number']),
        establishmentName: _text(m['p_establishment_name']),
        businessAddress: _text(m['p_business_address']),
        ownerName: _text(m['p_owner_name']),
      );

  Map<String, dynamic> toDb() => {
        'id': id,
        'permit_id': permitId,
        'previous_inspection_id': previousInspectionId,
        'inspector_id': inspectorId,
        'job_code': jobCode,
        'schedule_date': scheduleDate,
        'inspection_status': inspectionStatus,
        'status': status,
        'inspector_first_name': inspectorFirstName,
        'inspector_last_name': inspectorLastName,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
        'raw_json': jsonEncode(raw),
      };

  String get inspectorName =>
      '${inspectorFirstName ?? ''} ${inspectorLastName ?? ''}'.trim();

  bool get isCompleted => (inspectionStatus ?? 0) != 0;
  bool get isReinspection => (previousInspectionId ?? 0) > 0;
  String get inspectionStatusLabel => isCompleted ? 'Completed' : 'Pending';

  /// Card title: establishment name, else address, else permit id.
  String get title =>
      establishmentName ??
      businessAddress ??
      (permitId != null ? 'Permit #$permitId' : 'Schedule #$id');

  /// yyyy-MM-dd part of the schedule date ('' when there is none).
  String get dateKey {
    final raw = scheduleDate ?? '';
    return raw.length >= 10 ? raw.substring(0, 10) : raw;
  }

  bool matches(String lowerQuery) {
    if (lowerQuery.isEmpty) return true;
    return [
      jobCode,
      establishmentName,
      businessAddress,
      ownerName,
      permitNumber,
      inspectorName,
    ].any((v) => (v ?? '').toLowerCase().contains(lowerQuery));
  }
}

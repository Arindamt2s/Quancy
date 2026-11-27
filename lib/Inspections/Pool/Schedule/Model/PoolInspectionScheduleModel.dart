/// One row of GET /pool/get-inspection-shedules-by-pagination.
/// The nested "inspector" object is flattened into inspector_* columns.
class PoolInspectionScheduleModel {
  final int id;
  final int? poolPermitId;
  final int? previousInspectionId;
  final int? inspectorId;
  final String? jobCode;
  final String? scheduleDate;
  final int? inspectionStatus;
  final int? status;
  final String? inspectorFirstName;
  final String? inspectorLastName;
  final String? inspectorNickName;
  final String? inspectorEmail;
  final String? inspectorPhone;
  final String? createdAt;
  final String? updatedAt;
  final String? deletedAt;

  // From the LEFT JOIN with pool_permits
  final String? businessName;
  final String? permitNumber;
  final String? businessAddress;

  const PoolInspectionScheduleModel({
    required this.id,
    this.poolPermitId,
    this.previousInspectionId,
    this.inspectorId,
    this.jobCode,
    this.scheduleDate,
    this.inspectionStatus,
    this.status,
    this.inspectorFirstName,
    this.inspectorLastName,
    this.inspectorNickName,
    this.inspectorEmail,
    this.inspectorPhone,
    this.createdAt,
    this.updatedAt,
    this.deletedAt,
    this.businessName,
    this.permitNumber,
    this.businessAddress,
  });

  static int? _int(dynamic v) => v is int ? v : int.tryParse('${v ?? ''}');

  static String? _text(dynamic v) {
    final s = v?.toString().trim();
    return (s == null || s.isEmpty) ? null : s;
  }

  factory PoolInspectionScheduleModel.fromJson(Map<String, dynamic> j) {
    final inspector =
        j['inspector'] is Map ? j['inspector'] as Map : const {};
    return PoolInspectionScheduleModel(
      id: _int(j['id']) ?? 0,
      poolPermitId: _int(j['pool_permit_id'] ?? j['permit_id']),
      previousInspectionId: _int(j['previous_inspection_id']),
      inspectorId: _int(j['inspector_id']),
      jobCode: _text(j['job_code']),
      scheduleDate: _text(j['schedule_date']),
      inspectionStatus: _int(j['inspection_status']),
      status: _int(j['status']),
      inspectorFirstName: _text(inspector['first_name']),
      inspectorLastName: _text(inspector['last_name']),
      inspectorNickName: _text(inspector['nick_name']),
      inspectorEmail: _text(inspector['email']),
      inspectorPhone: _text(inspector['phone']),
      createdAt: _text(j['created_at']),
      updatedAt: _text(j['updated_at']),
      deletedAt: _text(j['deleted_at']),
    );
  }

  factory PoolInspectionScheduleModel.fromDb(Map<String, dynamic> m) =>
      PoolInspectionScheduleModel(
        id: _int(m['id']) ?? 0,
        poolPermitId: _int(m['pool_permit_id']),
        previousInspectionId: _int(m['previous_inspection_id']),
        inspectorId: _int(m['inspector_id']),
        jobCode: _text(m['job_code']),
        scheduleDate: _text(m['schedule_date']),
        inspectionStatus: _int(m['inspection_status']),
        status: _int(m['status']),
        inspectorFirstName: _text(m['inspector_first_name']),
        inspectorLastName: _text(m['inspector_last_name']),
        inspectorNickName: _text(m['inspector_nick_name']),
        inspectorEmail: _text(m['inspector_email']),
        inspectorPhone: _text(m['inspector_phone']),
        createdAt: _text(m['created_at']),
        updatedAt: _text(m['updated_at']),
        deletedAt: _text(m['deleted_at']),
        businessName: _text(m['permit_business_name']),
        permitNumber: _text(m['permit_permit_number']),
        businessAddress: _text(m['permit_business_address']),
      );

  Map<String, dynamic> toDb() => {
        'id': id,
        'pool_permit_id': poolPermitId,
        'previous_inspection_id': previousInspectionId,
        'inspector_id': inspectorId,
        'job_code': jobCode,
        'schedule_date': scheduleDate,
        'inspection_status': inspectionStatus,
        'status': status,
        'inspector_first_name': inspectorFirstName,
        'inspector_last_name': inspectorLastName,
        'inspector_nick_name': inspectorNickName,
        'inspector_email': inspectorEmail,
        'inspector_phone': inspectorPhone,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
      };

  String get inspectorName =>
      '${inspectorFirstName ?? ''} ${inspectorLastName ?? ''}'.trim();

  bool get isCompleted => (inspectionStatus ?? 0) != 0;

  bool get isReinspection => (previousInspectionId ?? 0) > 0;

  String get inspectionStatusLabel => isCompleted ? 'Completed' : 'Pending';

  /// yyyy-MM-dd part of the schedule date ('' when there is none).
  String get dateKey {
    final raw = scheduleDate ?? '';
    return raw.length >= 10 ? raw.substring(0, 10) : raw;
  }

  bool matches(String lowerQuery) {
    if (lowerQuery.isEmpty) return true;
    return [jobCode, businessName, permitNumber, businessAddress, inspectorName]
        .any((v) => (v ?? '').toLowerCase().contains(lowerQuery));
  }
}

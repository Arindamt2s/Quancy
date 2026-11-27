import 'package:quincy/Inspections/Camp/Model/CampJson.dart';

/// Camp inspection schedule from
/// GET /camp/get-inspection-shedules-by-pagination
/// ({"status": true, "schedules": [{id, camp_permit_id, inspector_id,
///   job_code, schedule_date, schedule_time, inspection_status, status, …}]}).
///
/// Camp name / permit # / address come from the camp_permits JOIN.
/// If the API also sends a nested "inspector" object it is saved too.
class CampInspectionScheduleModel {
  /// ⚠️ inspection_status value that means "inspection done".
  /// Change it if your backend uses another code.
  static const int statusCompleted = 2;

  final int id;
  final int? campPermitId;
  final int? inspectorId;
  final String? jobCode;
  final String? scheduleDate; // yyyy-MM-dd
  final String? scheduleTime; // HH:mm:ss
  final int? inspectionStatus;
  final int? status;
  final String? inspectorFirstName;
  final String? inspectorLastName;
  final String? createdAt;
  final String? updatedAt;
  final String? deletedAt;

  // From the camp_permits JOIN
  final String? campName;
  final String? permitNumber;
  final String? campAddress;

  const CampInspectionScheduleModel({
    required this.id,
    this.campPermitId,
    this.inspectorId,
    this.jobCode,
    this.scheduleDate,
    this.scheduleTime,
    this.inspectionStatus,
    this.status,
    this.inspectorFirstName,
    this.inspectorLastName,
    this.createdAt,
    this.updatedAt,
    this.deletedAt,
    this.campName,
    this.permitNumber,
    this.campAddress,
  });

  String get inspectorName =>
      '${inspectorFirstName ?? ''} ${inspectorLastName ?? ''}'.trim();

  bool get isCompleted => inspectionStatus == statusCompleted;

  String get inspectionStatusLabel => isCompleted ? 'Completed' : 'Scheduled';

  /// Date part only (API may send "2026-07-31 10:00:00")
  String get dateKey {
    final d = scheduleDate ?? '';
    return d.length >= 10 ? d.substring(0, 10) : d;
  }

  /// "10:30 AM", or '' for no time / midnight placeholder "00:00:00".
  String get timeLabel {
    final t = scheduleTime ?? '';
    final parts = t.split(':');
    if (parts.length < 2) return '';
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || (h == 0 && m == 0)) return '';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '${h12.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')} '
        '${h < 12 ? 'AM' : 'PM'}';
  }

  bool matches(String lowerQuery) {
    if (lowerQuery.isEmpty) return true;
    return [
      jobCode,
      campName,
      permitNumber,
      campAddress,
      inspectorName,
      scheduleDate,
    ].any((v) => (v ?? '').toLowerCase().contains(lowerQuery));
  }

  factory CampInspectionScheduleModel.fromJson(Map<String, dynamic> j) {
    final insp = CampJson.map(j, ['inspector']) ?? const <String, dynamic>{};
    return CampInspectionScheduleModel(
      id: CampJson.integer(j, ['id']) ?? 0,
      campPermitId: CampJson.integer(j, ['camp_permit_id']),
      inspectorId: CampJson.integer(j, ['inspector_id']) ??
          CampJson.integer(insp, ['id']),
      jobCode: CampJson.str(j, ['job_code']),
      scheduleDate: CampJson.str(j, ['schedule_date']),
      scheduleTime: CampJson.str(j, ['schedule_time']),
      inspectionStatus: CampJson.integer(j, ['inspection_status']),
      status: CampJson.integer(j, ['status']),
      inspectorFirstName: CampJson.str(insp, ['first_name']),
      inspectorLastName: CampJson.str(insp, ['last_name']),
      createdAt: CampJson.str(j, ['created_at']),
      updatedAt: CampJson.str(j, ['updated_at']),
      deletedAt: CampJson.str(j, ['deleted_at']),
    );
  }

  Map<String, Object?> toDb() => {
        'id': id,
        'camp_permit_id': campPermitId,
        'inspector_id': inspectorId,
        'job_code': jobCode,
        'schedule_date': scheduleDate,
        'schedule_time': scheduleTime,
        'inspection_status': inspectionStatus,
        'status': status,
        'inspector_first_name': inspectorFirstName,
        'inspector_last_name': inspectorLastName,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
      };

  /// Row of camp_inspection_schedules LEFT JOIN camp_permits / inspectors.
  factory CampInspectionScheduleModel.fromDb(Map<String, Object?> r) {
    String? s(String k) => CampJson.mapToString(r[k]);
    int? i(String k) {
      final v = r[k];
      return v is int ? v : int.tryParse('${v ?? ''}');
    }

    final cityLine = [
      s('permit_camp_city'),
      [s('permit_camp_state'), s('permit_camp_zip')]
          .where((e) => e != null && e.isNotEmpty)
          .join(' '),
    ].where((e) => e != null && e.isNotEmpty).join(', ');
    final address = [s('permit_camp_location'), cityLine]
        .where((e) => e != null && e.isNotEmpty)
        .join(', ');

    return CampInspectionScheduleModel(
      id: i('id') ?? 0,
      campPermitId: i('camp_permit_id'),
      inspectorId: i('inspector_id'),
      jobCode: s('job_code'),
      scheduleDate: s('schedule_date'),
      scheduleTime: s('schedule_time'),
      inspectionStatus: i('inspection_status'),
      status: i('status'),
      // Saved from the API, else from the inspectors table
      inspectorFirstName:
          s('inspector_first_name') ?? s('insp_first_name'),
      inspectorLastName: s('inspector_last_name') ?? s('insp_last_name'),
      createdAt: s('created_at'),
      updatedAt: s('updated_at'),
      deletedAt: s('deleted_at'),
      campName: s('permit_camp_name'),
      permitNumber: s('permit_permit_number'),
      campAddress: address.isEmpty ? null : address,
    );
  }
}

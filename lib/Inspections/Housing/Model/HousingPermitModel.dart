import 'dart:convert';

/// One row of GET /housing/get-complaint-list-by-pagination.
///
/// {
///   "status": true,
///   "complaints": [
///     { "id": 2, "complaint_number": "CH-000002",
///       "manner_received": "…", "date_received": "2022-09-28",
///       "person_receiving": 12, "time_received": "08:55:00",
///       "location_of_complaint": "1234 Example Address St.",
///       "nature_of_complaint": "…",
///       "complainant": "Eileen", "complainant_email": "",
///       "complainant_address": "…", "complainant_tel": "…",
///       "owner": "Bill Paxton", "owner_email": "", "owner_address": "…",
///       "owner_tel": "…",
///       "tenant": "", "tenant_email": "", "tenant_address": "",
///       "tenant_tel": "",
///       "description": "", "time_for_correction": "13:39:00",
///       "date_of_reinspection": "2022-10-04", "investigated_by": "",
///       "status": "Active", "status2": "", "closed_status_desc": "",
///       "deleted_at": "", "created_at": "…", "updated_at": "…" }
///   ]
/// }
///
/// The class keeps its old name (the app calls these "permits" everywhere);
/// one row is one complaint, and [id] is the complaint id sent to
/// POST /housing/inspection as complaint_housing_id.
///
/// The full API object is kept in [raw] (saved as raw_json), so a field the
/// app does not use today is still there tomorrow.
class HousingPermitModel {
  final int id;
  final String? complaintNumber;
  final String? mannerReceived;
  final String? dateReceived; // yyyy-MM-dd
  final int? personReceiving; // user / inspector id
  final String? timeReceived; // HH:mm:ss
  final String? location; // location_of_complaint (the property)
  final String? natureOfComplaint;

  // ---- Complainant ----
  final String? complainant;
  final String? complainantEmail;
  final String? complainantAddress;
  final String? complainantTel;

  // ---- Owner ----
  final String? ownerName;
  final String? ownerEmail;
  final String? ownerAddress;
  final String? ownerPhone;

  // ---- Tenant ----
  final String? tenant;
  final String? tenantEmail;
  final String? tenantAddress;
  final String? tenantTel;

  final String? description;
  final String? timeForCorrection;
  final String? dateOfReinspection; // yyyy-MM-dd
  final String? investigatedBy;

  /// "Active", "Closed" …
  final String? status;
  final String? status2;
  final String? closedStatusDesc;

  // Old schedule-style fields, still read if the API sends them.
  final int? inspectorId;
  final String? jobCode;

  final int isDelete;
  final String? createdAt;
  final String? updatedAt;
  final String? deletedAt;

  final Map<String, dynamic> raw;

  const HousingPermitModel({
    required this.id,
    this.complaintNumber,
    this.mannerReceived,
    this.dateReceived,
    this.personReceiving,
    this.timeReceived,
    this.location,
    this.natureOfComplaint,
    this.complainant,
    this.complainantEmail,
    this.complainantAddress,
    this.complainantTel,
    this.ownerName,
    this.ownerEmail,
    this.ownerAddress,
    this.ownerPhone,
    this.tenant,
    this.tenantEmail,
    this.tenantAddress,
    this.tenantTel,
    this.description,
    this.timeForCorrection,
    this.dateOfReinspection,
    this.investigatedBy,
    this.status,
    this.status2,
    this.closedStatusDesc,
    this.inspectorId,
    this.jobCode,
    this.isDelete = 0,
    this.createdAt,
    this.updatedAt,
    this.deletedAt,
    this.raw = const {},
  });

  static String? _text(dynamic v) {
    final s = v?.toString().trim();
    return (s == null || s.isEmpty || s == 'N/A' || s == 'undefined')
        ? null
        : s;
  }

  static int? _int(dynamic v) => v is int ? v : int.tryParse('${v ?? ''}');

  factory HousingPermitModel.fromJson(Map<String, dynamic> j) =>
      HousingPermitModel(
        id: _int(j['id']) ?? 0,
        complaintNumber: _text(j['complaint_number'] ?? j['permit_number']),
        mannerReceived: _text(j['manner_received']),
        dateReceived: _text(j['date_received']),
        personReceiving: _int(j['person_receiving']),
        timeReceived: _text(j['time_received']),
        location: _text(j['location_of_complaint'] ??
            j['addressOfRentalProperty'] ??
            j['address_of_rental_property']),
        natureOfComplaint: _text(j['nature_of_complaint']),
        complainant: _text(j['complainant']),
        complainantEmail: _text(j['complainant_email']),
        complainantAddress: _text(j['complainant_address']),
        complainantTel: _text(j['complainant_tel']),
        ownerName: _text(j['owner'] ?? j['ownerName'] ?? j['owner_name']),
        ownerEmail: _text(j['owner_email'] ?? j['ownerEmail']),
        ownerAddress: _text(j['owner_address'] ?? j['ownerAddress']),
        ownerPhone:
            _text(j['owner_tel'] ?? j['owner_phone'] ?? j['ownerPhone']),
        tenant: _text(j['tenant']),
        tenantEmail: _text(j['tenant_email']),
        tenantAddress: _text(j['tenant_address']),
        tenantTel: _text(j['tenant_tel']),
        description: _text(j['description']),
        timeForCorrection: _text(j['time_for_correction']),
        dateOfReinspection: _text(j['date_of_reinspection']),
        investigatedBy: _text(j['investigated_by']),
        status: _text(j['status']),
        status2: _text(j['status2']),
        closedStatusDesc: _text(j['closed_status_desc']),
        inspectorId: _int(j['inspector_id']),
        jobCode: _text(j['job_code']),
        isDelete: _int(j['isDelete']) ?? 0,
        createdAt: _text(j['created_at']),
        updatedAt: _text(j['updated_at']),
        deletedAt: _text(j['deleted_at']),
        raw: j,
      );

  /// Rebuilt from raw_json, so it is exactly what the API sent.
  factory HousingPermitModel.fromDb(Map<String, dynamic> row) {
    Map<String, dynamic> raw = const {};
    try {
      final decoded = jsonDecode('${row['raw_json'] ?? '{}'}');
      if (decoded is Map) raw = Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return HousingPermitModel.fromJson({...raw, 'id': row['id']});
  }

  /// Columns of housing_permits (no new columns needed: everything else is
  /// in raw_json). schedule_date holds date_received so the list keeps
  /// sorting newest complaint first.
  Map<String, dynamic> toDb() => {
        'id': id,
        'complaint_id': complaintId,
        'inspector_id': inspectorId,
        'job_code': jobCode,
        'schedule_date': dateReceived,
        'inspection_status': null,
        'permit_number': complaintNumber,
        'owner_name': ownerName,
        'owner_address': ownerAddress,
        'owner_phone': ownerPhone,
        'rental_address': location,
        'status': status,
        'isDelete': isDelete,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
        'raw_json': jsonEncode(raw),
      };

  // ---------------- Used by the rest of the app ----------------

  /// The complaint id (sent as complaint_housing_id). An old schedule-style
  /// row carries it as complaint_id; a complaint row is the complaint.
  int get complaintId => _int(raw['complaint_id']) ?? id;

  /// Shown as "Permit Number" on the Establishment tab.
  String? get permitNumber => complaintNumber;

  /// The inspected property.
  String? get rentalAddress => location;

  /// Old name of [dateReceived], kept for screens that still use it.
  String? get scheduleDate => dateReceived;

  String get complaintLabel =>
      complaintNumber ?? 'Complaint #$id';

  /// Card title: the property, else the complainant.
  String get title => location ?? complainant ?? complaintLabel;

  /// Chip under the title.
  String get reference => complaintNumber ?? 'Complaint #$id';

  bool get isClosed {
    final s = '${status ?? ''} ${status2 ?? ''}'.toLowerCase();
    return s.contains('close') || s.contains('complete');
  }

  /// Old name of [isClosed].
  bool get isCompleted => isClosed;

  String get statusLabel => status ?? (isClosed ? 'Closed' : 'Active');
  String get inspectionStatusLabel => statusLabel;

  /// yyyy-MM-dd part of the received date ('' when there is none).
  String get dateKey {
    final raw = dateReceived ?? '';
    return raw.length >= 10 ? raw.substring(0, 10) : raw;
  }

  bool matches(String lowerQuery) {
    if (lowerQuery.isEmpty) return true;
    return [
      complaintNumber,
      '$id',
      location,
      natureOfComplaint,
      complainant,
      complainantTel,
      complainantAddress,
      ownerName,
      ownerPhone,
      tenant,
      tenantTel,
      dateReceived,
      status,
    ].any((v) => (v ?? '').toLowerCase().contains(lowerQuery));
  }
}

/// One page of the Housing complaint list.
class HousingPermitPage {
  final int maxId;
  final List<HousingPermitModel> permits;

  const HousingPermitPage({required this.maxId, required this.permits});

  factory HousingPermitPage.fromJson(Map<String, dynamic> j) {
    final list =
        j['complaints'] ?? j['schedules'] ?? j['permits'] ?? j['data'];
    return HousingPermitPage(
      maxId: int.tryParse('${j['max_complaint_id'] ?? j['max_schedule_id'] ?? j['max_permit_id'] ?? ''}') ??
          0,
      permits: list is List
          ? list
              .whereType<Map>()
              .map((e) =>
                  HousingPermitModel.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
    );
  }
}
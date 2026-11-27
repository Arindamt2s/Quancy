import 'dart:convert';

// =====================================================================
// Shared helpers
// =====================================================================

int? _int(dynamic v) => v is int ? v : int.tryParse('${v ?? ''}'.trim());

String? _text(dynamic v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty || s == 'N/A' || s == 'undefined')
      ? null
      : s;
}

Map<String, dynamic> _decode(dynamic v) {
  try {
    final d = jsonDecode('${v ?? '{}'}');
    if (d is Map) return Map<String, dynamic>.from(d);
  } catch (_) {}
  return {};
}

/// Establishment type dropdown (Establishment tab).
const List<String> kRodentEstablishmentTypes = [
  'Private residence',
  'Multi-unit dwelling',
  'Commercial establishment',
];

/// Baiting dropdown (Final Submit tab). Change here if the web form uses
/// other values – the selected text is sent as "baiting".
const List<String> kRodentBaitingOptions = [
  'Ladybug',
  'Clancy Brothers',
  'No Evidence',
  "Others"
];

// =====================================================================
// GET /rodent/get-complaint-list-by-pagination → { "complaints": [ … ] }
// =====================================================================

class RodentComplaintModel {
  final int id;
  final String? complaintNumber;
  final String? dateReceived; // yyyy-MM-dd
  final String? timeReceived;
  final int? personReceiving;
  final String? addressNumber;
  final String? addressStreet;
  final String? addressState;
  final String? addressZip;
  final String? location;
  final String? natureOfComplaint;
  final String? complainant;
  final String? complainantAddress;
  final String? complainantTel;
  final String? complainantEmail;
  final String? owner;
  final String? ownerTel;
  final int? investigatedBy; // inspector id
  final int? status;
  final String? status2;
  final String? deletedAt;
  final Map<String, dynamic> raw;

  const RodentComplaintModel({
    required this.id,
    this.complaintNumber,
    this.dateReceived,
    this.timeReceived,
    this.personReceiving,
    this.addressNumber,
    this.addressStreet,
    this.addressState,
    this.addressZip,
    this.location,
    this.natureOfComplaint,
    this.complainant,
    this.complainantAddress,
    this.complainantTel,
    this.complainantEmail,
    this.owner,
    this.ownerTel,
    this.investigatedBy,
    this.status,
    this.status2,
    this.deletedAt,
    this.raw = const {},
  });

  factory RodentComplaintModel.fromJson(Map<String, dynamic> j) =>
      RodentComplaintModel(
        id: _int(j['id']) ?? 0,
        complaintNumber: _text(j['complaint_number']),
        dateReceived: _text(j['date_received']),
        timeReceived: _text(j['time_received']),
        personReceiving: _int(j['person_receiving']),
        addressNumber: _text(j['address_number']),
        addressStreet: _text(j['address_street']),
        addressState: _text(j['address_state']),
        addressZip: _text(j['address_zip']),
        location: _text(j['location_of_complaint']),
        natureOfComplaint: _text(j['nature_of_complaint']),
        complainant: _text(j['complainant']),
        complainantAddress: _text(j['complainant_address']),
        complainantTel: _text(j['complainant_tel']),
        complainantEmail: _text(j['complainant_email']),
        owner: _text(j['owner']),
        ownerTel: _text(j['owner_tel']),
        investigatedBy: _int(j['investigated_by']),
        status: _int(j['status']),
        status2: _text(j['status2']),
        deletedAt: _text(j['deleted_at']),
        raw: j,
      );

  factory RodentComplaintModel.fromDb(Map<String, dynamic> row) =>
      RodentComplaintModel.fromJson({..._decode(row['raw_json']), 'id': row['id']});

  Map<String, dynamic> toDb() => {
        'id': id,
        'complaint_number': complaintNumber,
        'date_received': dateReceived,
        'status': status,
        'deleted_at': deletedAt,
        'raw_json': jsonEncode(raw),
      };

  /// "0001 Test, Quincy, MA 02169" from the address_* fields.
  String? get streetAddress {
    final stateZip = [addressState, addressZip].whereType<String>().join(' ');
    final parts = [addressNumber, addressStreet, if (stateZip.isNotEmpty) stateZip]
        .whereType<String>()
        .where((e) => e.isNotEmpty)
        .toList();
    return parts.isEmpty ? null : parts.join(', ');
  }

  /// Establishment address shown on the form (same as the web form:
  /// complainant address first, then the address fields, then location).
  String? get establishmentAddress =>
      complainantAddress ?? streetAddress ?? location;

  String get label => complaintNumber ?? 'Complaint #$id';

  bool matches(String lowerQuery) {
    if (lowerQuery.isEmpty) return true;
    return [complaintNumber, complainant, establishmentAddress, '$id']
        .any((v) => (v ?? '').toLowerCase().contains(lowerQuery));
  }
}

// =====================================================================
// GET /rodent/schedule-list(-by-pagination) → { "schedule": [ … ] }
// =====================================================================

class RodentScheduleModel {
  final int id;
  final int? complaintId;
  final int? inspectorId;
  final String? jobCode;
  final String? scheduleDate; // yyyy-MM-dd or null
  final int? inspectionStatus;
  final int? status;
  final String? deletedAt;
  final Map<String, dynamic> raw;

  const RodentScheduleModel({
    required this.id,
    this.complaintId,
    this.inspectorId,
    this.jobCode,
    this.scheduleDate,
    this.inspectionStatus,
    this.status,
    this.deletedAt,
    this.raw = const {},
  });

  factory RodentScheduleModel.fromJson(Map<String, dynamic> j) =>
      RodentScheduleModel(
        id: _int(j['id']) ?? 0,
        complaintId: _int(j['complaint_id']),
        inspectorId: _int(j['inspector_id']),
        jobCode: _text(j['job_code']),
        scheduleDate: _text(j['schedule_date']),
        inspectionStatus: _int(j['inspection_status']),
        status: _int(j['status']),
        deletedAt: _text(j['deleted_at']),
        raw: j,
      );

  factory RodentScheduleModel.fromDb(Map<String, dynamic> row) =>
      RodentScheduleModel.fromJson({..._decode(row['raw_json']), 'id': row['id']});

  Map<String, dynamic> toDb() => {
        'id': id,
        'complaint_id': complaintId,
        'inspector_id': inspectorId,
        'schedule_date': scheduleDate,
        'status': status,
        'deleted_at': deletedAt,
        'raw_json': jsonEncode(raw),
      };

  /// inspection_status 1 → already inspected on the server.
  bool get isInspected => (inspectionStatus ?? 0) == 1;

  /// Complaint sent inside the schedule (when the API nests it), so a
  /// schedule can still be opened if the complaint list missed it.
  RodentComplaintModel? get embeddedComplaint {
    final c = raw['complaint'] ?? raw['complaints'];
    if (c is Map) {
      return RodentComplaintModel.fromJson(Map<String, dynamic>.from(c));
    }
    if (c is List && c.isNotEmpty && c.first is Map) {
      return RodentComplaintModel.fromJson(
          Map<String, dynamic>.from(c.first as Map));
    }
    return null;
  }

  /// Complaint for the Establishment tab: the downloaded one, else the
  /// nested one, else a stub carrying just the id / job code.
  RodentComplaintModel complaintOr(RodentComplaintModel? downloaded) =>
      downloaded ??
      embeddedComplaint ??
      RodentComplaintModel(
        id: complaintId ?? 0,
        complaintNumber: jobCode,
        raw: const {},
      );
}

// =====================================================================
// GET /rodent/sections-list + /rodent/items-list
// =====================================================================

class RodentSectionModel {
  final int id;
  final String name;
  final int status;
  final List<RodentItemModel> items;

  const RodentSectionModel({
    required this.id,
    required this.name,
    this.status = 1,
    this.items = const [],
  });

  factory RodentSectionModel.fromJson(Map<String, dynamic> j) =>
      RodentSectionModel(
        id: _int(j['id']) ?? 0,
        name: (j['name']?.toString() ?? '').trim(),
        status: _int(j['status']) ?? 1,
      );

  Map<String, dynamic> toDb({required int sortOrder}) => {
        'id': id,
        'name': name,
        'status': status,
        'sort_order': sortOrder,
      };

  RodentSectionModel withItems(List<RodentItemModel> list) =>
      RodentSectionModel(id: id, name: name, status: status, items: list);
}

class RodentItemModel {
  final int id;
  final int sectionId;
  final String code;
  final String name;
  final int status;

  const RodentItemModel({
    required this.id,
    required this.sectionId,
    this.code = '',
    this.name = '',
    this.status = 1,
  });

  String get displayName => name.replaceAll(RegExp(r'\s+'), ' ').trim();

  factory RodentItemModel.fromJson(Map<String, dynamic> j) => RodentItemModel(
        id: _int(j['id']) ?? 0,
        // DB row: section_id. API: parent_id ("1") = the section id.
        sectionId: _int(j['section_id']) ?? _int(j['parent_id']) ?? 0,
        code: (j['code']?.toString() ?? '').trim(),
        name: j['name']?.toString() ?? '',
        status: _int(j['status']) ?? 1,
      );

  Map<String, dynamic> toDb({required int sortOrder}) => {
        'id': id,
        'section_id': sectionId,
        'code': code,
        'name': name,
        'status': status,
        'sort_order': sortOrder,
      };
}

// =====================================================================
// RodentInspectionAnswer row: one answer per item
// =====================================================================

class RodentAnswerModel {
  static const String yes = 'Y'; // ✓ satisfactory
  static const String no = 'X'; // ✗ violation

  final String inspectionId;
  final int sectionId;
  final int itemId;
  final String? status; // 'Y', 'X' or null
  final String comment;
  final String? photo; // RELATIVE path
  final bool uploaded;

  const RodentAnswerModel({
    required this.inspectionId,
    required this.sectionId,
    required this.itemId,
    this.status,
    this.comment = '',
    this.photo,
    this.uploaded = false,
  });

  bool get isEmpty =>
      status == null &&
      comment.trim().isEmpty &&
      (photo == null || photo!.isEmpty);

  Map<String, dynamic> toDb() => {
        'inspection_id': inspectionId,
        'section_id': sectionId,
        'item_id': itemId,
        'status': status,
        'comment': comment,
        'photo': photo,
        'uploaded': uploaded ? 1 : 0,
      };

  factory RodentAnswerModel.fromDb(Map<String, dynamic> m) =>
      RodentAnswerModel(
        inspectionId: m['inspection_id']?.toString() ?? '',
        sectionId: _int(m['section_id']) ?? 0,
        itemId: _int(m['item_id']) ?? 0,
        status: _text(m['status']),
        comment: m['comment']?.toString() ?? '',
        photo: _text(m['photo']),
        uploaded: _int(m['uploaded']) == 1,
      );
}

// =====================================================================
// RodentInspection row: Establishment + Final Submit
// =====================================================================

class RodentInspectionModel {
  static const String statusIncomplete = 'incomplete';

  final String inspectionId;
  final int userId;
  final bool withComplaint;
  final int? complaintId;
  final int? scheduleId;
  final int? serverInspectionId;

  // ---- Establishment ----
  final String complaintNumber;
  final String establishmentType;
  final String establishmentAddress;
  final String dateOfComplaint; // yyyy-MM-dd or ''
  final String natureOfComplaint;
  final String dateOfInspection; // yyyy-MM-dd
  final int? inspectorId;
  final String inspectorName;
  final String complainantName;
  final String phone;

  // ---- Final Submit ----
  final String totalArsScore;
  final String notes;
  final String lat;
  final String long;
  final String baiting;
  final String? inspectorSignPath; // relative

  final String status;
  final int currentStep;
  final String? createdAt;
  final String? updatedAt;

  const RodentInspectionModel({
    required this.inspectionId,
    required this.userId,
    this.withComplaint = true,
    this.complaintId,
    this.scheduleId,
    this.serverInspectionId,
    this.complaintNumber = '',
    this.establishmentType = '',
    this.establishmentAddress = '',
    this.dateOfComplaint = '',
    this.natureOfComplaint = '',
    required this.dateOfInspection,
    this.inspectorId,
    this.inspectorName = '',
    this.complainantName = '',
    this.phone = '',
    this.totalArsScore = '',
    this.notes = '',
    this.lat = '',
    this.long = '',
    this.baiting = '',
    this.inspectorSignPath,
    this.status = statusIncomplete,
    this.currentStep = 0,
    this.createdAt,
    this.updatedAt,
  });

  static String generateId(int userId) =>
      'RI-$userId-${DateTime.now().millisecondsSinceEpoch}';

  /// Establishment columns only (server id and Final Submit values are
  /// saved by their own calls, so an Establishment save never clears them).
  Map<String, dynamic> toEstablishmentMap() => {
        'inspection_id': inspectionId,
        'user_id': userId,
        'with_complaint': withComplaint ? 1 : 0,
        'complaint_id': complaintId,
        'schedule_id': scheduleId,
        'complaint_number': complaintNumber,
        'establishment_type': establishmentType,
        'establishment_address': establishmentAddress,
        'date_of_complaint': dateOfComplaint,
        'nature_of_complaint': natureOfComplaint,
        'date_of_inspection': dateOfInspection,
        'inspector_id': inspectorId,
        'inspector_name': inspectorName,
        'complainant_name': complainantName,
        'phone': phone,
        'status': status,
        'current_step': currentStep,
      };

  factory RodentInspectionModel.fromMap(Map<String, dynamic> m) {
    String s(String k) => m[k]?.toString() ?? '';
    return RodentInspectionModel(
      inspectionId: s('inspection_id'),
      userId: _int(m['user_id']) ?? 0,
      withComplaint: _int(m['with_complaint']) != 0,
      complaintId: _int(m['complaint_id']),
      scheduleId: _int(m['schedule_id']),
      serverInspectionId: _int(m['server_inspection_id']),
      complaintNumber: s('complaint_number'),
      establishmentType: s('establishment_type'),
      establishmentAddress: s('establishment_address'),
      dateOfComplaint: s('date_of_complaint'),
      natureOfComplaint: s('nature_of_complaint'),
      dateOfInspection: s('date_of_inspection'),
      inspectorId: _int(m['inspector_id']),
      inspectorName: s('inspector_name'),
      complainantName: s('complainant_name'),
      phone: s('phone'),
      totalArsScore: s('total_ars_score'),
      notes: s('notes'),
      lat: s('lat'),
      long: s('long'),
      baiting: s('baiting'),
      inspectorSignPath: _text(m['inspector_sign_path']),
      status: s('status').isEmpty ? statusIncomplete : s('status'),
      currentStep: _int(m['current_step']) ?? 0,
      createdAt: _text(m['created_at']),
      updatedAt: _text(m['updated_at']),
    );
  }

  String get title => establishmentAddress.isNotEmpty
      ? establishmentAddress
      : (complainantName.isNotEmpty ? complainantName : 'Rodent inspection');

  bool matches(String lowerQuery) {
    if (lowerQuery.isEmpty) return true;
    return [
      complaintNumber,
      establishmentAddress,
      establishmentType,
      complainantName,
      inspectorName,
    ].any((v) => v.toLowerCase().contains(lowerQuery));
  }
}

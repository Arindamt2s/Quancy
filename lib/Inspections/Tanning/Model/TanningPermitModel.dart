import 'dart:convert';

/// One row of GET /tanning/get-permit-list-by-pagination.
///
/// { "status": true, "max_permit_id": 11, "permits": [ ... ] }
///
/// The full API object is kept in [raw] (saved as raw_json), so a field the
/// app does not use today is still there tomorrow.
class TanningPermitModel {
  final int id;
  final String? permitNumber;
  final String? permitEmail;
  final String? establishmentName;
  final String? businessAddress;
  final String? city;
  final String? state;
  final String? zip;
  final String? ownerName;
  final String? ownerPhoneWork;
  final String? ownerPhoneEmergency;
  final String? managerName;
  final String? managerPhoneWork;
  final String? managerPhoneEmergency;
  final int? totalTanningDevices;
  final String? date;
  final String? applicantSignature;
  final String? nameAndTitle;
  final String? approvedEffectiveDate;
  final String? license;
  final String? feePaid; // 0 or "150.00"
  final String? inspectionDate;
  final int? inspector;
  final String? status; // "Active" / "Inactive"
  final int isDelete;
  final String? finalComment;
  final String? createdAt;
  final String? updatedAt;
  final String? deletedAt;
  final Map<String, dynamic> raw;

  const TanningPermitModel({
    required this.id,
    this.permitNumber,
    this.permitEmail,
    this.establishmentName,
    this.businessAddress,
    this.city,
    this.state,
    this.zip,
    this.ownerName,
    this.ownerPhoneWork,
    this.ownerPhoneEmergency,
    this.managerName,
    this.managerPhoneWork,
    this.managerPhoneEmergency,
    this.totalTanningDevices,
    this.date,
    this.applicantSignature,
    this.nameAndTitle,
    this.approvedEffectiveDate,
    this.license,
    this.feePaid,
    this.inspectionDate,
    this.inspector,
    this.status,
    this.isDelete = 0,
    this.finalComment,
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

  static int? _intOrNull(dynamic v) =>
      v is int ? v : int.tryParse('${v ?? ''}');

  /// fee_paid comes as 0 (number) or "150.00" (text); 0 = not paid.
  static String? _fee(dynamic v) {
    final s = _text(v);
    if (s == null) return null;
    final n = double.tryParse(s);
    return (n == null || n == 0) ? null : s;
  }

  factory TanningPermitModel.fromJson(Map<String, dynamic> j) =>
      TanningPermitModel(
        id: _intOrNull(j['id']) ?? 0,
        permitNumber: _text(j['permit_number']),
        permitEmail: _text(j['permit_email']),
        establishmentName: _text(j['establishment_name']),
        businessAddress: _text(j['business_address']),
        city: _text(j['city']),
        state: _text(j['state']),
        zip: _text(j['zip']),
        ownerName: _text(j['owner_name']),
        ownerPhoneWork: _text(j['owner_phone_work']),
        ownerPhoneEmergency: _text(j['owner_phone_emergency']),
        managerName: _text(j['manager_name']),
        managerPhoneWork: _text(j['manager_phone_work']),
        managerPhoneEmergency: _text(j['manager_phone_emergency']),
        totalTanningDevices: _intOrNull(j['total_tanning_devices']),
        date: _text(j['date']),
        applicantSignature: _text(j['applicant_signature']),
        nameAndTitle: _text(j['name_and_title']),
        approvedEffectiveDate: _text(j['approved_effective_date']),
        license: _text(j['license']),
        feePaid: _fee(j['fee_paid']),
        inspectionDate: _text(j['inspection_date']),
        inspector: _intOrNull(j['inspector']),
        status: _text(j['status']),
        isDelete: _intOrNull(j['isDelete']) ?? 0,
        finalComment: _text(j['final_comment']),
        createdAt: _text(j['created_at']),
        updatedAt: _text(j['updated_at']),
        deletedAt: _text(j['deleted_at']),
        raw: j,
      );

  /// Rebuilt from raw_json, so it is exactly what the API sent.
  factory TanningPermitModel.fromDb(Map<String, dynamic> row) {
    Map<String, dynamic> raw = const {};
    try {
      final decoded = jsonDecode('${row['raw_json'] ?? '{}'}');
      if (decoded is Map) raw = Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return TanningPermitModel.fromJson({...raw, 'id': row['id']});
  }

  Map<String, dynamic> toDb() => {
        'id': id,
        'permit_number': permitNumber,
        'establishment_name': establishmentName,
        'business_address': businessAddress,
        'owner_name': ownerName,
        'manager_name': managerName,
        'total_tanning_devices': totalTanningDevices,
        'status': status,
        'isDelete': isDelete,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
        'raw_json': jsonEncode(raw),
      };

  static String _join(List<String?> parts) =>
      parts.whereType<String>().where((s) => s.isNotEmpty).join(', ');

  /// "50 Adams St., Quincy, MA 02171"
  String get fullAddress => _join([
        businessAddress,
        city,
        [state, zip].whereType<String>().join(' ').trim(),
      ]);

  /// Person in charge: the manager, else the owner.
  String? get personInCharge => managerName ?? ownerName;

  /// Phone of the person in charge (work, else emergency), else the owner's.
  String? get personInChargePhone => managerName != null
      ? (managerPhoneWork ?? managerPhoneEmergency ?? ownerPhoneWork)
      : (ownerPhoneWork ?? ownerPhoneEmergency);

  bool get isActive => (status ?? 'Active').toLowerCase() != 'inactive';

  /// Title on cards: the establishment name.
  String get title =>
      establishmentName ?? businessAddress ?? ownerName ?? 'Permit #$id';

  bool matches(String lowerQuery) {
    if (lowerQuery.isEmpty) return true;
    return [
      permitNumber,
      establishmentName,
      businessAddress,
      city,
      ownerName,
      managerName,
      ownerPhoneWork,
      managerPhoneWork,
      permitEmail,
    ].any((v) => (v ?? '').toLowerCase().contains(lowerQuery));
  }
}

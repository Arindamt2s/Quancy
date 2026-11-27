import 'dart:convert';

/// One row of GET /rooming/get-permit-list-by-pagination.
///
/// { "status": true, "max_permit_id": 1234, "permits": [ ... ] }
///
/// The full API object is kept in [raw] (saved as raw_json), so a field the
/// app does not use today is still there tomorrow.
class RoomingPermitModel {
  final int id;
  final String? permitNumber;
  final String? permitEmail;
  final String? establishmentName;
  final String? businessAddress;
  final String? city;
  final String? state;
  final String? zip;
  final String? telephone;
  final String? mailingAddress;
  final String? applicantName;
  final String? applicantAddress;
  final String? ownerName;
  final String? responsePersonName;
  final String? responsePersonPhone;
  final String? licenseType;
  final String? establishmentType;
  final int? numberOfRooms;
  final String? status;
  final int isDelete;
  final String? createdAt;
  final String? updatedAt;
  final String? deletedAt;
  final Map<String, dynamic> raw;

  const RoomingPermitModel({
    required this.id,
    this.permitNumber,
    this.permitEmail,
    this.establishmentName,
    this.businessAddress,
    this.city,
    this.state,
    this.zip,
    this.telephone,
    this.mailingAddress,
    this.applicantName,
    this.applicantAddress,
    this.ownerName,
    this.responsePersonName,
    this.responsePersonPhone,
    this.licenseType,
    this.establishmentType,
    this.numberOfRooms,
    this.status,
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

  factory RoomingPermitModel.fromJson(Map<String, dynamic> j) =>
      RoomingPermitModel(
        id: _int(j['id']) ?? 0,
        permitNumber: _text(j['permit_number']),
        permitEmail: _text(j['permit_email']),
        establishmentName: _text(j['establishment_name']),
        businessAddress: _text(j['business_address']),
        city: _text(j['city']),
        state: _text(j['state']),
        zip: _text(j['zip']),
        telephone: _text(j['telephone']),
        mailingAddress: _text(j['mailing_address']),
        applicantName: _text(j['applicant_name']),
        applicantAddress: _text(j['applicant_address']),
        ownerName: _text(j['owner_name']),
        responsePersonName: _text(j['response_person_name']),
        responsePersonPhone: _text(j['response_person_phone']),
        licenseType: _text(j['license_type']),
        establishmentType: _text(j['establishment_type']),
        numberOfRooms: _int(j['number_of_rooms']),
        status: _text(j['status']),
        isDelete: _int(j['isDelete']) ?? 0,
        createdAt: _text(j['created_at']),
        updatedAt: _text(j['updated_at']),
        deletedAt: _text(j['deleted_at']),
        raw: j,
      );

  /// Rebuilt from raw_json, so it is exactly what the API sent.
  factory RoomingPermitModel.fromDb(Map<String, dynamic> row) {
    Map<String, dynamic> raw = const {};
    try {
      final decoded = jsonDecode('${row['raw_json'] ?? '{}'}');
      if (decoded is Map) raw = Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return RoomingPermitModel.fromJson({...raw, 'id': row['id']});
  }

  Map<String, dynamic> toDb() => {
        'id': id,
        'permit_number': permitNumber,
        'establishment_name': establishmentName,
        'business_address': businessAddress,
        'owner_name': ownerName,
        'telephone': telephone,
        'status': status,
        'isDelete': isDelete,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
        'raw_json': jsonEncode(raw),
      };

  /// "26 Morton Street, Quincy, MA 02169" (parts that exist).
  String get fullAddress {
    final cityLine = [
      city,
      [state, zip].whereType<String>().join(' ').trim(),
    ].whereType<String>().where((s) => s.isNotEmpty).join(', ');
    return [businessAddress, cityLine]
        .whereType<String>()
        .where((s) => s.isNotEmpty)
        .join(', ');
  }

  /// Owner's address for the report: mailing address, else the business.
  String? get ownerAddress => mailingAddress ?? applicantAddress ?? businessAddress;

  /// Title on cards: the establishment name (else the address).
  String get title => establishmentName ?? businessAddress ?? 'Permit #$id';

  bool matches(String lowerQuery) {
    if (lowerQuery.isEmpty) return true;
    return [
      permitNumber,
      establishmentName,
      businessAddress,
      ownerName,
      telephone,
      applicantName,
      permitEmail,
    ].any((v) => (v ?? '').toLowerCase().contains(lowerQuery));
  }
}

import 'dart:convert';

/// One row of /body-art/get-permit-list-by-pagination → "permits".
///
/// The full API object is kept in [raw] (saved as JSON in the database),
/// so new API fields are never lost and can be shown in "More details".
class BodyArtPermitModel {
  final int id;
  final String? permitNumber;
  final String? permitEmail;
  final String? facilityName;
  final String? facilityAddress;
  final String? city;
  final String? state;
  final String? zip;
  final String? facilityTelephone;
  final String? mailingAddress;
  final String? facilityApplicant;
  final String? applicantPhone;
  final String? ownerName;
  final String? partnerName;
  final String? responsePersonName;
  final String? responsePersonPhone;

  final bool bodyPiercing;
  final bool scarification;
  final bool tattooing;
  final bool branding;

  final String? date;
  final String? facilityInspectionDate;
  final String? status;
  final bool isDeleted;
  final String? createdAt;
  final String? updatedAt;

  final Map<String, dynamic> raw;

  const BodyArtPermitModel({
    required this.id,
    required this.raw,
    this.permitNumber,
    this.permitEmail,
    this.facilityName,
    this.facilityAddress,
    this.city,
    this.state,
    this.zip,
    this.facilityTelephone,
    this.mailingAddress,
    this.facilityApplicant,
    this.applicantPhone,
    this.ownerName,
    this.partnerName,
    this.responsePersonName,
    this.responsePersonPhone,
    this.bodyPiercing = false,
    this.scarification = false,
    this.tattooing = false,
    this.branding = false,
    this.date,
    this.facilityInspectionDate,
    this.status,
    this.isDeleted = false,
    this.createdAt,
    this.updatedAt,
  });

  // ---------------- Parsing helpers ----------------

  static String? _s(dynamic v) {
    if (v == null) return null;
    final t = v.toString().trim();
    return t.isEmpty ? null : t;
  }

  static int _i(dynamic v) =>
      v is int ? v : int.tryParse(v?.toString() ?? '') ?? 0;

  static bool _b(dynamic v) {
    if (v is bool) return v;
    final t = v?.toString().trim().toLowerCase();
    return t == '1' || t == 'true' || t == 'yes';
  }

  factory BodyArtPermitModel.fromJson(Map<String, dynamic> j) {
    return BodyArtPermitModel(
      id: _i(j['id']),
      raw: Map<String, dynamic>.from(j),
      permitNumber: _s(j['permit_number']),
      permitEmail: _s(j['permit_email']),
      facilityName: _s(j['facility_name']),
      facilityAddress: _s(j['facility_address']),
      city: _s(j['city']),
      state: _s(j['state']),
      zip: _s(j['zip']),
      facilityTelephone: _s(j['facility_telephone']),
      mailingAddress: _s(j['mailing_address']),
      facilityApplicant: _s(j['facility_applicant']),
      applicantPhone: _s(j['phone']),
      ownerName: _s(j['owner_name']),
      partnerName: _s(j['partner_name']),
      responsePersonName: _s(j['response_person_name']),
      responsePersonPhone: _s(j['response_person_phone']),
      bodyPiercing: _b(j['license_type_body_piercing']),
      scarification: _b(j['license_type_scarification']),
      tattooing: _b(j['license_type_tattooing']),
      branding: _b(j['license_type_branding']),
      date: _s(j['date']),
      facilityInspectionDate: _s(j['facility_inspection_date']),
      status: _s(j['status']),
      isDeleted: _b(j['isDelete']),
      createdAt: _s(j['created_at']),
      updatedAt: _s(j['updated_at']),
    );
  }

  Map<String, dynamic> toJson() => raw;

  // ---------------- Database ----------------

  /// Searchable columns + the full API object as JSON.
  Map<String, Object?> toDb() => {
        'id': id,
        'date': date,
        'permit_number': permitNumber,
        'facility_name': facilityName,
        'facility_address': facilityAddress,
        'city': city,
        'state': state,
        'zip': zip,
        'status': status,
        'isDelete': isDeleted ? 1 : 0,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': _s(raw['deleted_at']),
        'raw_json': jsonEncode(raw),
      };

  factory BodyArtPermitModel.fromDb(Map<String, Object?> row) {
    try {
      final decoded = jsonDecode('${row['raw_json'] ?? '{}'}');
      if (decoded is Map) {
        return BodyArtPermitModel.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
    return BodyArtPermitModel.fromJson({
      'id': row['id'],
      'permit_number': row['permit_number'],
      'facility_name': row['facility_name'],
      'facility_address': row['facility_address'],
      'city': row['city'],
      'status': row['status'],
      'date': row['date'],
    });
  }

  // ---------------- Display helpers ----------------

  /// "Quincy, MA 02170"
  String get cityStateZip {
    final stateZip =
        [state, zip].where((e) => e != null && e.isNotEmpty).join(' ');
    return [city, stateZip].where((e) => e != null && e.isNotEmpty).join(', ');
  }

  /// "665 Hancock Street, Quincy, MA 02170"
  String get fullAddress => [facilityAddress, cityStateZip]
      .where((e) => e != null && e.isNotEmpty)
      .join(', ');

  /// Web form "Person in Charge" = the emergency response person.
  String get personInCharge =>
      responsePersonName ?? facilityApplicant ?? ownerName ?? '';

  /// ["Body Piercing", "Tattooing"]
  List<String> get bodyArtTypes => [
        if (bodyPiercing) 'Body Piercing',
        if (scarification) 'Scarification',
        if (tattooing) 'Tattooing',
        if (branding) 'Branding',
      ];

  bool get isActive => (status ?? 'Active').toLowerCase() == 'active';

  /// Text used by the search box (lower-case).
  String get searchText => [
        facilityName,
        permitNumber,
        facilityAddress,
        city,
        zip,
        facilityApplicant,
        ownerName,
        partnerName,
        responsePersonName,
        facilityTelephone,
      ].whereType<String>().join(' ').toLowerCase();
}

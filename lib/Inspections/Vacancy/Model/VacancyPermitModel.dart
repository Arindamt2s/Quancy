import 'dart:convert';

/// One row of GET /vacancy/get-permit-list-by-pagination.
///
/// { "status": true, "max_permit_id": 64, "permits": [ ... ] }
///
/// The full API object is kept in [raw] (saved as raw_json), so a field the
/// app does not use today is still there tomorrow.
class VacancyPermitModel {
  final int id;
  final String? permitNumber;
  final String? ownerName;
  final String? ownerAddress;
  final String? ownerEmail;
  final String? ownerPhone;
  final String? rentalAddress; // addressOfRentalProperty
  final String? feePaid;
  final int? assignedTo;
  final String? signatureName;
  final String? signatureDate;
  final String? status;
  final int isDelete;
  final String? createdAt;
  final String? updatedAt;
  final String? deletedAt;
  final Map<String, dynamic> raw;

  const VacancyPermitModel({
    required this.id,
    this.permitNumber,
    this.ownerName,
    this.ownerAddress,
    this.ownerEmail,
    this.ownerPhone,
    this.rentalAddress,
    this.feePaid,
    this.assignedTo,
    this.signatureName,
    this.signatureDate,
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

  static int? _intOrNull(dynamic v) =>
      v is int ? v : int.tryParse('${v ?? ''}');

  factory VacancyPermitModel.fromJson(Map<String, dynamic> j) =>
      VacancyPermitModel(
        id: _intOrNull(j['id']) ?? 0,
        permitNumber: _text(j['permit_number']),
        ownerName: _text(j['ownerName'] ?? j['owner_name']),
        ownerAddress: _text(j['ownerAddress'] ?? j['owner_address']),
        ownerEmail: _text(j['ownerEmail'] ?? j['owner_email']),
        ownerPhone: _text(j['ownerPhone'] ?? j['owner_phone']),
        rentalAddress: _text(
            j['addressOfRentalProperty'] ?? j['address_of_rental_property']),
        feePaid: _text(j['fee_paid']),
        assignedTo: _intOrNull(j['assigned_to']),
        signatureName: _text(j['signatureName']),
        signatureDate: _text(j['signatureDate']),
        status: _text(j['status']),
        isDelete: _intOrNull(j['isDelete']) ?? 0,
        createdAt: _text(j['created_at']),
        updatedAt: _text(j['updated_at']),
        deletedAt: _text(j['deleted_at']),
        raw: j,
      );

  /// Rebuilt from raw_json, so it is exactly what the API sent.
  factory VacancyPermitModel.fromDb(Map<String, dynamic> row) {
    Map<String, dynamic> raw = const {};
    try {
      final decoded = jsonDecode('${row['raw_json'] ?? '{}'}');
      if (decoded is Map) raw = Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return VacancyPermitModel.fromJson({...raw, 'id': row['id']});
  }

  Map<String, dynamic> toDb() => {
        'id': id,
        'permit_number': permitNumber,
        'owner_name': ownerName,
        'owner_address': ownerAddress,
        'owner_phone': ownerPhone,
        'rental_address': rentalAddress,
        'assigned_to': assignedTo,
        'status': status,
        'isDelete': isDelete,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
        'raw_json': jsonEncode(raw),
      };

  /// Title on cards: the rental address (what the inspector visits).
  String get title => rentalAddress ?? ownerName ?? 'Permit #$id';

  bool matches(String lowerQuery) {
    if (lowerQuery.isEmpty) return true;
    return [
      permitNumber,
      ownerName,
      ownerAddress,
      ownerPhone,
      ownerEmail,
      rentalAddress,
    ].any((v) => (v ?? '').toLowerCase().contains(lowerQuery));
  }
}

/// One page of the permit list.
class VacancyPermitPage {
  final int maxPermitId;
  final List<VacancyPermitModel> permits;

  const VacancyPermitPage({required this.maxPermitId, required this.permits});

  factory VacancyPermitPage.fromJson(Map<String, dynamic> j) {
    final list = j['permits'] ?? j['data'];
    return VacancyPermitPage(
      maxPermitId: int.tryParse(
              '${j['max_permit_id'] ?? j['last_permit_id'] ?? ''}') ??
          0,
      permits: list is List
          ? list
              .whereType<Map>()
              .map((e) =>
                  VacancyPermitModel.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
    );
  }
}

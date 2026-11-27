import 'dart:convert';

/// One row of GET /pool/get-permit-list-by-pagination.
///
/// Several API fields arrive as a number on some rows and a string on others,
/// so every value is read with [_text]. The full API object stays in [raw].
class PoolPermitModel {
  final int id;
  final String? permitNumber;
  final String? businessName; // establishment_name
  final String? businessAddress; // location
  final String? city;
  final String? state;
  final String? zip;
  final String? phone; // telephone
  final String? email; // permit_email
  final String? ownerName; // owner
  final String? establishmentType; // type_of_pool
  final String? maximumPoolCapacity;
  final String? disinfectionMethod;
  final String? sourceOfWater;
  final String? inspectionDate; // date_inspected
  final String? date;
  final String? status;
  final int isDelete;
  final String? createdAt;
  final String? updatedAt;
  final String? deletedAt;
  final Map<String, dynamic> raw;

  const PoolPermitModel({
    required this.id,
    this.permitNumber,
    this.businessName,
    this.businessAddress,
    this.city,
    this.state,
    this.zip,
    this.phone,
    this.email,
    this.ownerName,
    this.establishmentType,
    this.maximumPoolCapacity,
    this.disinfectionMethod,
    this.sourceOfWater,
    this.inspectionDate,
    this.date,
    this.status,
    this.isDelete = 0,
    this.createdAt,
    this.updatedAt,
    this.deletedAt,
    this.raw = const {},
  });

  static String? _text(dynamic v) {
    final s = v?.toString().trim();
    return (s == null || s.isEmpty) ? null : s;
  }

  static int _int(dynamic v) => v is int ? v : int.tryParse('${v ?? ''}') ?? 0;

  factory PoolPermitModel.fromJson(Map<String, dynamic> j) => PoolPermitModel(
        id: _int(j['id']),
        permitNumber: _text(j['permit_number']),
        businessName: _text(j['establishment_name']),
        businessAddress: _text(j['location']),
        city: _text(j['city']),
        state: _text(j['state']),
        zip: _text(j['zip']),
        phone: _text(j['telephone']),
        email: _text(j['permit_email']),
        ownerName: _text(j['owner']),
        establishmentType: _text(j['type_of_pool']),
        maximumPoolCapacity: _text(j['maximum_pool_capacity']),
        disinfectionMethod: _text(j['disinfection_method']),
        sourceOfWater: _text(j['source_of_water']),
        inspectionDate: _text(j['date_inspected']),
        date: _text(j['date']),
        status: _text(j['status']),
        isDelete: _int(j['isDelete']),
        createdAt: _text(j['created_at']),
        updatedAt: _text(j['updated_at']),
        deletedAt: _text(j['deleted_at']),
        raw: j,
      );

  /// The whole API object is rebuilt from raw_json.
  factory PoolPermitModel.fromDb(Map<String, dynamic> row) {
    Map<String, dynamic> raw = const {};
    try {
      final decoded = jsonDecode('${row['raw_json'] ?? '{}'}');
      if (decoded is Map) raw = Map<String, dynamic>.from(decoded);
    } catch (_) {
      raw = const {};
    }
    return PoolPermitModel.fromJson({...raw, 'id': row['id']});
  }

  Map<String, dynamic> toDb() => {
        'id': id,
        'permit_number': permitNumber,
        'establishment_name': businessName,
        'location': businessAddress,
        'owner': ownerName,
        'type_of_pool': establishmentType,
        'status': status,
        'isDelete': isDelete,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
        'raw_json': jsonEncode(raw),
      };

  /// Text shown on the card: the address line, else city / state / zip.
  String get displayLocation {
    final address = businessAddress ?? '';
    if (address.isNotEmpty) return address;
    final stateZip =
        [state, zip].where((e) => e != null && e.isNotEmpty).join(' ');
    return [city, stateZip].where((e) => e != null && e.isNotEmpty).join(', ');
  }

  bool matches(String lowerQuery) {
    if (lowerQuery.isEmpty) return true;
    return [
      businessName,
      permitNumber,
      businessAddress,
      city,
      ownerName,
      establishmentType,
    ].any((v) => (v ?? '').toLowerCase().contains(lowerQuery));
  }
}

/// { "status": true, "last_permit_id": 67, "permits": [ ... ] }
class PoolPermitPage {
  final int lastPermitId;
  final List<PoolPermitModel> permits;

  const PoolPermitPage({required this.lastPermitId, required this.permits});

  factory PoolPermitPage.fromJson(Map<String, dynamic> j) {
    final list = j['permits'];
    return PoolPermitPage(
      lastPermitId: int.tryParse('${j['last_permit_id'] ?? ''}') ?? 0,
      permits: list is List
          ? list
              .whereType<Map>()
              .map((e) =>
                  PoolPermitModel.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
    );
  }
}

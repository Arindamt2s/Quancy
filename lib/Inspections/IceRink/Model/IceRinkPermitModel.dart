import 'dart:convert';

/// One row of GET /ice-rink/get-permit-list-by-pagination.
///
/// { "status": true, "max_permit_id": 1, "permits": [ ... ] }
///
/// Only the fields the app uses are typed; the full API object is kept in
/// [raw] (saved as raw_json), so no field is lost.
class IceRinkPermitModel {
  final int id;
  final String? date;
  final String? permitNumber;
  final String? openingDate;
  final String? closingDate;
  final String? openYearlong;
  final String? nameOfRink;
  final String? street;
  final String? city;
  final String? state;
  final String? zip;
  final String? telephoneNumber;
  final String? nameOfOwner;
  final String? ownerContact;
  final String? ownerTelephoneNumber;
  final String? nameOfOperator;
  final String? operatorContact;
  final String? operatorTelephoneNumber;
  final String? nameOfContactPerson;
  final String? contactPersonTelephoneNumber;
  final String? iceResurfacer;
  final String? iceResurfacerFuel;
  final String? carbonMonoxide;
  final String? nitrogenDioxide;
  final String? expDate;
  final String? inspectionDate;
  final String? permitIssued;
  final int status; // 1 = active
  final int isDelete;
  final String? createdAt;
  final String? updatedAt;
  final String? deletedAt;
  final Map<String, dynamic> raw;

  const IceRinkPermitModel({
    required this.id,
    this.date,
    this.permitNumber,
    this.openingDate,
    this.closingDate,
    this.openYearlong,
    this.nameOfRink,
    this.street,
    this.city,
    this.state,
    this.zip,
    this.telephoneNumber,
    this.nameOfOwner,
    this.ownerContact,
    this.ownerTelephoneNumber,
    this.nameOfOperator,
    this.operatorContact,
    this.operatorTelephoneNumber,
    this.nameOfContactPerson,
    this.contactPersonTelephoneNumber,
    this.iceResurfacer,
    this.iceResurfacerFuel,
    this.carbonMonoxide,
    this.nitrogenDioxide,
    this.expDate,
    this.inspectionDate,
    this.permitIssued,
    this.status = 1,
    this.isDelete = 0,
    this.createdAt,
    this.updatedAt,
    this.deletedAt,
    this.raw = const {},
  });

  static String? _text(dynamic v) {
    final s = v?.toString().trim();
    return (s == null ||
            s.isEmpty ||
            s == 'N/A' ||
            s == 'null' ||
            s == 'undefined')
        ? null
        : s;
  }

  static int? _intOrNull(dynamic v) =>
      v is int ? v : int.tryParse('${v ?? ''}');

  /// status: 1 / "1" / "Active" → 1; 0 / "Inactive" → 0.
  static int _status(dynamic v) {
    final s = '${v ?? '1'}'.trim().toLowerCase();
    if (s == 'active' || s.isEmpty) return 1;
    if (s == 'inactive') return 0;
    return int.tryParse(s) ?? 1;
  }

  factory IceRinkPermitModel.fromJson(Map<String, dynamic> j) =>
      IceRinkPermitModel(
        id: _intOrNull(j['id']) ?? 0,
        date: _text(j['date']),
        permitNumber: _text(j['permit_number']),
        openingDate: _text(j['opening_date']),
        closingDate: _text(j['closing_date']),
        openYearlong: _text(j['open_yearlong']),
        nameOfRink: _text(j['name_of_rink']),
        street: _text(j['street']),
        city: _text(j['city']),
        state: _text(j['state']),
        zip: _text(j['zip']),
        telephoneNumber: _text(j['telephone_number']),
        nameOfOwner: _text(j['name_of_owner']),
        ownerContact: _text(j['owner_contact']),
        ownerTelephoneNumber: _text(j['owner_telephone_number']),
        nameOfOperator: _text(j['name_of_operator']),
        operatorContact: _text(j['operator_contact']),
        operatorTelephoneNumber: _text(j['operator_telephone_number']),
        nameOfContactPerson: _text(j['name_of_contact_person']),
        contactPersonTelephoneNumber:
            _text(j['contact_person_telephone_number']),
        iceResurfacer: _text(j['ice_resurfacer']),
        iceResurfacerFuel: _text(j['ice_resurfacer_fuel']),
        carbonMonoxide: _text(j['carbon_monoxide']),
        nitrogenDioxide: _text(j['nitrogen_dioxide']),
        expDate: _text(j['expDate']),
        inspectionDate: _text(j['inspection_date']),
        permitIssued: _text(j['permit_issued']),
        status: _status(j['status']),
        isDelete: _intOrNull(j['isDelete']) ?? 0,
        createdAt: _text(j['created_at']),
        updatedAt: _text(j['updated_at']),
        deletedAt: _text(j['deleted_at']),
        raw: j,
      );

  /// Rebuilt from raw_json, so it is exactly what the API sent.
  factory IceRinkPermitModel.fromDb(Map<String, dynamic> row) {
    Map<String, dynamic> raw = const {};
    try {
      final decoded = jsonDecode('${row['raw_json'] ?? '{}'}');
      if (decoded is Map) raw = Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return IceRinkPermitModel.fromJson({...raw, 'id': row['id']});
  }

  Map<String, dynamic> toDb() => {
        'id': id,
        'permit_number': permitNumber,
        'name_of_rink': nameOfRink,
        'street': street,
        'city': city,
        'name_of_owner': nameOfOwner,
        'status': status,
        'isDelete': isDelete,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
        'raw_json': jsonEncode(raw),
      };

  static String _join(List<String?> parts) =>
      parts.whereType<String>().where((s) => s.isNotEmpty).join(', ');

  /// "1 Example St., Quincy, MA 02169"
  String get fullAddress => _join([
        street,
        city,
        [state, zip].whereType<String>().join(' ').trim(),
      ]);

  /// Contact on the Establishment tab: the contact person, else the
  /// operator's / owner's contact.
  String? get contact => nameOfContactPerson ?? operatorContact ?? ownerContact;

  /// Rink telephone, else the contact person's / owner's.
  String? get phone =>
      telephoneNumber ?? contactPersonTelephoneNumber ?? ownerTelephoneNumber;

  bool get isActive => status != 0;

  /// Title on cards: the rink name.
  String get title => nameOfRink ?? street ?? nameOfOwner ?? 'Permit #$id';

  bool matches(String lowerQuery) {
    if (lowerQuery.isEmpty) return true;
    return [
      permitNumber,
      nameOfRink,
      street,
      city,
      nameOfOwner,
      nameOfOperator,
      nameOfContactPerson,
      telephoneNumber,
    ].any((v) => (v ?? '').toLowerCase().contains(lowerQuery));
  }
}

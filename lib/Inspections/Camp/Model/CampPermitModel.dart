import 'dart:convert';

import 'package:quincy/Inspections/Camp/Model/CampJson.dart';

/// One camp permit from GET /camp/get-permit-list-by-pagination
/// ({"status": true, "last_permit_id": 12, "permits": [ … ]}).
///
/// The fields used on the Establishment tab / list / search are columns;
/// the FULL API object (owner, director, health staff, aquatics, water …)
/// is kept in [raw] (raw_json column), so no field is lost.
class CampPermitModel {
  final int id;
  final String? permitNumber;
  final String? permitEmail;

  // ---- Camp ----
  final String? campName;
  final String? campLocation;
  final String? campCity;
  final String? campState;
  final String? campZip;
  final String? campPhone;
  final String? campEmail;

  // ---- Owner / Director ----
  final String? campOwner;
  final String? ownerMailingAddress;
  final String? directorName;

  /// day_or_residential (1 = Day, 2 = Residential)
  final int? dayOrResidential;

  /// campers (Camper Capacity on the form)
  final int? campers;
  final int? staff;

  final String? campOpeningDate;
  final String? campClosingDate;

  final int? status;
  final int isDelete;
  final String? createdAt;
  final String? updatedAt;
  final String? deletedAt;

  final Map<String, dynamic> raw;

  const CampPermitModel({
    required this.id,
    this.permitNumber,
    this.permitEmail,
    this.campName,
    this.campLocation,
    this.campCity,
    this.campState,
    this.campZip,
    this.campPhone,
    this.campEmail,
    this.campOwner,
    this.ownerMailingAddress,
    this.directorName,
    this.dayOrResidential,
    this.campers,
    this.staff,
    this.campOpeningDate,
    this.campClosingDate,
    this.status,
    this.isDelete = 0,
    this.createdAt,
    this.updatedAt,
    this.deletedAt,
    this.raw = const {},
  });

  // ------------------------------------------------------------ display

  /// ⚠️ Codes of day_or_residential – change if your backend differs.
  static const Map<int, String> campTypeLabels = {
    1: 'Day',
    2: 'Residential',
  };

  /// "Day" / "Residential" (or the raw number if unknown)
  String get campType {
    final v = dayOrResidential;
    if (v == null) return '';
    return campTypeLabels[v] ?? '$v';
  }

  /// "123 Lake Rd, Quincy, MA 02171"
  String get address {
    final stateZip = [campState, campZip]
        .where((e) => e != null && e.isNotEmpty)
        .join(' ');
    return [campLocation, campCity, stateZip]
        .where((e) => e != null && e.isNotEmpty)
        .join(', ');
  }

  /// "City, MA 02171" (permit card)
  String get cityStateZip {
    final stateZip = [campState, campZip]
        .where((e) => e != null && e.isNotEmpty)
        .join(' ');
    return [campCity, stateZip]
        .where((e) => e != null && e.isNotEmpty)
        .join(', ');
  }

  /// Water source built from the drinking_water_info_* flags.
  String get waterSource {
    bool on(String k) => (CampJson.integer(raw, [k]) ?? 0) == 1;
    return [
      if (on('drinking_water_info_pws')) 'Public Water Supply (PWS)',
      if (on('drinking_water_info_tws')) 'Transient Water Supply (TWS)',
      if (on('drinking_water_info_other')) 'Other',
    ].join(', ');
  }

  String get camperCapacity => campers?.toString() ?? '';

  // ------------------------------------------------------------ parsing

  factory CampPermitModel.fromJson(Map<String, dynamic> j) {
    String? s(String k) => CampJson.str(j, [k]);
    int? n(String k) => CampJson.integer(j, [k]);
    return CampPermitModel(
      id: n('id') ?? 0,
      permitNumber: s('permit_number'),
      permitEmail: s('permit_email'),
      campName: s('camp_name'),
      campLocation: s('camp_location'),
      campCity: s('camp_city'),
      campState: s('camp_state'),
      campZip: s('camp_zip'),
      campPhone: s('camp_phone'),
      campEmail: s('camp_email'),
      campOwner: s('camp_owner'),
      ownerMailingAddress: s('owner_mailing_address'),
      directorName: s('director_name'),
      dayOrResidential: n('day_or_residential'),
      campers: n('campers'),
      staff: n('staff'),
      campOpeningDate: s('camp_opening_date'),
      campClosingDate: s('camp_closing_date'),
      status: n('status'),
      isDelete: n('isDelete') ?? 0,
      createdAt: s('created_at'),
      updatedAt: s('updated_at'),
      deletedAt: s('deleted_at'),
      raw: j,
    );
  }

  /// Row from the camp_permits table (raw_json holds the API object).
  factory CampPermitModel.fromDb(Map<String, Object?> r) {
    final json = r['raw_json'];
    if (json is String && json.isNotEmpty) {
      try {
        final decoded = jsonDecode(json);
        if (decoded is Map) {
          return CampPermitModel.fromJson(Map<String, dynamic>.from(decoded));
        }
      } catch (_) {}
    }
    // No raw_json → rebuild from the columns
    return CampPermitModel.fromJson(
        {for (final e in r.entries) e.key: e.value});
  }

  Map<String, Object?> toDb() => {
        'id': id,
        'permit_number': permitNumber,
        'camp_name': campName,
        'camp_location': campLocation,
        'camp_city': campCity,
        'camp_state': campState,
        'camp_zip': campZip,
        'camp_phone': campPhone,
        'camp_owner': campOwner,
        'director_name': directorName,
        'day_or_residential': dayOrResidential,
        'campers': campers,
        'status': status,
        'isDelete': isDelete,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
        'raw_json': jsonEncode(raw),
      };

  /// Search on camp name, permit #, address, owner, director, phone.
  bool matches(String lowerQuery) {
    if (lowerQuery.isEmpty) return true;
    return [
      campName,
      permitNumber,
      address,
      campOwner,
      directorName,
      campPhone,
      campType,
    ].any((v) => (v ?? '').toLowerCase().contains(lowerQuery));
  }
}

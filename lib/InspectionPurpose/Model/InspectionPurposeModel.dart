import 'package:quincy/HTTPS/apiConstants.dart';

/// Every inspection type that has an "inspection-purposes" API
/// (Pool, Camp, Ice Rink, Housing and Rodent have none).
/// [key] is what the inspection_purposes table stores in its "module"
/// column; [endpoint] is the URLConstants path.
enum InspectionPurposeModule {
  food,
  mobileFood,
  tempFood,
  tobacco,
  bodyArtNursing,
  bodyArtBuilding,
  hotel,
  rooming,
  shortTermRental,
  tanning,
}

extension InspectionPurposeModuleX on InspectionPurposeModule {
  /// Stored in inspection_purposes.module (never change these).
  String get key => switch (this) {
        InspectionPurposeModule.food => 'food',
        InspectionPurposeModule.mobileFood => 'mobile_food',
        InspectionPurposeModule.tempFood => 'temp_food',
        InspectionPurposeModule.tobacco => 'tobacco',
        InspectionPurposeModule.bodyArtNursing => 'body_art_nursing',
        InspectionPurposeModule.bodyArtBuilding => 'body_art_building',
        InspectionPurposeModule.hotel => 'hotel',
        InspectionPurposeModule.rooming => 'rooming',
        InspectionPurposeModule.shortTermRental => 'short_term_rental',
        InspectionPurposeModule.tanning => 'tanning',
      };

  /// GET endpoint (URLConstants).
  String get endpoint => switch (this) {
        InspectionPurposeModule.food => URLConstants.foodInspectionPurpose,
        InspectionPurposeModule.mobileFood =>
          URLConstants.mobileFoodInspectionPurpose,
        InspectionPurposeModule.tempFood =>
          URLConstants.tempFoodInspectionPurpose,
        InspectionPurposeModule.tobacco =>
          URLConstants.tobaccoInspectionPurpose,
        InspectionPurposeModule.bodyArtNursing =>
          URLConstants.bodyArtNursingInspectionPurpose,
        InspectionPurposeModule.bodyArtBuilding =>
          URLConstants.bodyArtBuildingInspectionPurpose,
        InspectionPurposeModule.hotel => URLConstants.hotelInspectionPurpose,
        InspectionPurposeModule.rooming =>
          URLConstants.roomingInspectionPurpose,
        InspectionPurposeModule.shortTermRental =>
          URLConstants.shortTermRentalInspectionPurpose,
        InspectionPurposeModule.tanning =>
          URLConstants.tanningInspectionPurpose,
      };

  /// Name for logs / the sync screen.
  String get label => switch (this) {
        InspectionPurposeModule.food => 'Food',
        InspectionPurposeModule.mobileFood => 'Mobile Food',
        InspectionPurposeModule.tempFood => 'Temporary Food',
        InspectionPurposeModule.tobacco => 'Tobacco',
        InspectionPurposeModule.bodyArtNursing => 'Body Art (Nursing)',
        InspectionPurposeModule.bodyArtBuilding => 'Body Art (Building)',
        InspectionPurposeModule.hotel => 'Hotel',
        InspectionPurposeModule.rooming => 'Rooming',
        InspectionPurposeModule.shortTermRental => 'Short Term Rental',
        InspectionPurposeModule.tanning => 'Tanning',
      };
}

/// One row of GET /<type>/inspection-purposes:
///
/// { "status": true, "inspectionPurposes": [
///   { "id": 6, "name": "HACCP", "display_order": null, "status": 1,
///     "pivot": { "permission_type_id": 1, "inspection_purpose_id": 6 } } ] }
class InspectionPurposeModel {
  final int id;
  final String name;
  final int? displayOrder;
  final int status; // 1 = active

  const InspectionPurposeModel({
    required this.id,
    required this.name,
    this.displayOrder,
    this.status = 1,
  });

  static int? _int(dynamic v) => v is int ? v : int.tryParse('${v ?? ''}');

  bool get isActive => status != 0;

  factory InspectionPurposeModel.fromJson(Map<String, dynamic> j) {
    final pivot = j['pivot'];
    final id = _int(j['id']) ??
        (pivot is Map ? _int(pivot['inspection_purpose_id']) : null) ??
        0;
    final s = '${j['status'] ?? '1'}'.trim().toLowerCase();
    return InspectionPurposeModel(
      id: id,
      name: (j['name'] ?? '').toString().trim(),
      displayOrder: _int(j['display_order']),
      status: (s == '0' || s == 'inactive' || s == 'false') ? 0 : 1,
    );
  }

  /// Row of the inspection_purposes table.
  factory InspectionPurposeModel.fromDb(Map<String, dynamic> r) =>
      InspectionPurposeModel(
        id: _int(r['id']) ?? 0,
        name: (r['name'] ?? '').toString(),
        displayOrder: _int(r['display_order']),
        status: _int(r['status']) ?? 1,
      );

  Map<String, dynamic> toDb(InspectionPurposeModule module, int sortOrder) => {
        'module': module.key,
        'id': id,
        'name': name,
        'display_order': displayOrder,
        'status': status,
        'sort_order': sortOrder,
      };

  @override
  String toString() => name;
}

/// Finds a purpose by id, else by name (old inspections saved the name).
InspectionPurposeModel? findInspectionPurpose(
  List<InspectionPurposeModel> list, {
  int? id,
  String? name,
}) {
  if (id != null && id > 0) {
    for (final p in list) {
      if (p.id == id) return p;
    }
  }
  final n = (name ?? '').trim().toLowerCase();
  if (n.isEmpty) return null;
  for (final p in list) {
    if (p.name.trim().toLowerCase() == n) return p;
  }
  return null;
}
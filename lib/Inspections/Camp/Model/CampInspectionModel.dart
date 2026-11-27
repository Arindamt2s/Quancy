/// Establishment tab of a Camp inspection (CampInspection table).
class CampInspectionModel {
  static const String statusIncomplete = 'incomplete';

  final String inspectionId;
  final int userId;
  final int? permitId;
  final int scheduleId;
  final int? serverInspectionId;

  final String campName;
  final String permitNumber;
  final String address;
  final String ownerOperator;
  final String offSeasonAddress;
  final String campDirector;
  final String phone;
  final String campType;
  final String waterSource;
  final String camperCapacity;

  /// yyyy-MM-dd
  final String inspectionDate;

  /// Inspected By (name shown, id sent to the API)
  final String inspector;
  final int? inspectorId;

  final String status;
  final int currentStep;
  final String? createdAt;
  final String? updatedAt;

  const CampInspectionModel({
    required this.inspectionId,
    required this.userId,
    this.permitId,
    this.scheduleId = 0,
    this.serverInspectionId,
    required this.campName,
    this.permitNumber = '',
    this.address = '',
    this.ownerOperator = '',
    this.offSeasonAddress = '',
    this.campDirector = '',
    this.phone = '',
    this.campType = '',
    this.waterSource = '',
    this.camperCapacity = '',
    required this.inspectionDate,
    this.inspector = '',
    this.inspectorId,
    this.status = statusIncomplete,
    this.currentStep = 0,
    this.createdAt,
    this.updatedAt,
  });

  /// e.g. CAMP-12-1731390000000
  static String generateId(int userId) =>
      'CAMP-$userId-${DateTime.now().millisecondsSinceEpoch}';

  factory CampInspectionModel.fromMap(Map<String, Object?> m) {
    String s(String k) => m[k]?.toString() ?? '';
    int? i(String k) {
      final v = m[k];
      return v is int ? v : int.tryParse('${v ?? ''}');
    }

    return CampInspectionModel(
      inspectionId: s('inspection_id'),
      userId: i('user_id') ?? 0,
      permitId: i('permit_id'),
      scheduleId: i('schedule_id') ?? 0,
      serverInspectionId: i('server_inspection_id'),
      campName: s('camp_name'),
      permitNumber: s('permit_number'),
      address: s('address'),
      ownerOperator: s('owner_operator'),
      offSeasonAddress: s('off_season_address'),
      campDirector: s('camp_director'),
      phone: s('phone'),
      campType: s('camp_type'),
      waterSource: s('water_source'),
      camperCapacity: s('camper_capacity'),
      inspectionDate: s('inspection_date'),
      inspector: s('inspector'),
      inspectorId: i('inspector_id'),
      status: m['status']?.toString() ?? statusIncomplete,
      currentStep: i('current_step') ?? 0,
      createdAt: m['created_at']?.toString(),
      updatedAt: m['updated_at']?.toString(),
    );
  }

  /// server_inspection_id is not written here, so saving the Establishment
  /// tab never clears the id returned by /camp/inspection.
  Map<String, Object?> toMap() => {
        'inspection_id': inspectionId,
        'user_id': userId,
        'permit_id': permitId,
        'schedule_id': scheduleId,
        'camp_name': campName,
        'permit_number': permitNumber,
        'address': address,
        'owner_operator': ownerOperator,
        'off_season_address': offSeasonAddress,
        'camp_director': campDirector,
        'phone': phone,
        'camp_type': campType,
        'water_source': waterSource,
        'camper_capacity': camperCapacity,
        'inspection_date': inspectionDate,
        'inspector': inspector,
        'inspector_id': inspectorId,
        'status': status,
        'current_step': currentStep,
      };

  /// Search on the incomplete list.
  bool matches(String lowerQuery) {
    if (lowerQuery.isEmpty) return true;
    return [campName, permitNumber, address, inspector, campDirector]
        .any((v) => v.toLowerCase().contains(lowerQuery));
  }
}

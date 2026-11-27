/// Establishment tab: one row of the PoolInspection table.
class PoolInspectionModel {
  static const String statusIncomplete = 'incomplete';

  final String inspectionId;
  final int userId;
  final int? permitId;
  final int? serverInspectionId;
  final String businessName;
  final String address;
  final String permitNumber;
  final String poolType;
  final String ownerName;
  final String ownerAddress;
  final String inspectionDate; // yyyy-MM-dd
  final String poolCapacity;
  final String treatmentMethod;
  final String batherLoad;
  final String lifeguards;
  final String waterSource;
  final String inspector;
  final int? inspectorId;
  final String status;
  final int currentStep;
  final String? createdAt;
  final String? updatedAt;

  const PoolInspectionModel({
    required this.inspectionId,
    required this.userId,
    this.permitId,
    this.serverInspectionId,
    required this.businessName,
    this.address = '',
    this.permitNumber = '',
    this.poolType = '',
    this.ownerName = '',
    this.ownerAddress = '',
    required this.inspectionDate,
    this.poolCapacity = '',
    this.treatmentMethod = '',
    this.batherLoad = '',
    this.lifeguards = '',
    this.waterSource = '',
    this.inspector = '',
    this.inspectorId,
    this.status = statusIncomplete,
    this.currentStep = 0,
    this.createdAt,
    this.updatedAt,
  });

  static String generateId(int userId) =>
      'PI-$userId-${DateTime.now().millisecondsSinceEpoch}';

  /// server_inspection_id is left out: an edit must not clear it.
  Map<String, dynamic> toMap() => {
        'inspection_id': inspectionId,
        'user_id': userId,
        'permit_id': permitId,
        'business_name': businessName,
        'address': address,
        'permit_number': permitNumber,
        'pool_type': poolType,
        'owner_name': ownerName,
        'owner_address': ownerAddress,
        'inspection_date': inspectionDate,
        'pool_capacity': poolCapacity,
        'treatment_method': treatmentMethod,
        'bather_load': batherLoad,
        'lifeguards': lifeguards,
        'water_source': waterSource,
        'inspector': inspector,
        'inspector_id': inspectorId,
        'status': status,
        'current_step': currentStep,
      };

  factory PoolInspectionModel.fromMap(Map<String, dynamic> m) {
    String s(String k) => m[k]?.toString() ?? '';
    int? i(String k) => m[k] is int ? m[k] as int : int.tryParse(s(k));
    return PoolInspectionModel(
      inspectionId: s('inspection_id'),
      userId: i('user_id') ?? 0,
      permitId: i('permit_id'),
      serverInspectionId: i('server_inspection_id'),
      businessName: s('business_name'),
      address: s('address'),
      permitNumber: s('permit_number'),
      poolType: s('pool_type'),
      ownerName: s('owner_name'),
      ownerAddress: s('owner_address'),
      inspectionDate: s('inspection_date'),
      poolCapacity: s('pool_capacity'),
      treatmentMethod: s('treatment_method'),
      batherLoad: s('bather_load'),
      lifeguards: s('lifeguards'),
      waterSource: s('water_source'),
      inspector: s('inspector'),
      inspectorId: i('inspector_id'),
      status: s('status').isEmpty ? statusIncomplete : s('status'),
      currentStep: i('current_step') ?? 0,
      createdAt: m['created_at']?.toString(),
      updatedAt: m['updated_at']?.toString(),
    );
  }

  bool matches(String lowerQuery) {
    if (lowerQuery.isEmpty) return true;
    return [businessName, permitNumber, address, inspector, ownerName]
        .any((v) => v.toLowerCase().contains(lowerQuery));
  }
}

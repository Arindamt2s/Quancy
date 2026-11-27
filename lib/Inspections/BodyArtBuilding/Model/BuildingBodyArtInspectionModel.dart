/// A Body Art Building inspection saved on the device (bba_inspections table)
/// until it is submitted. Holds the Establishment tab and the Final Submit
/// tab (signatures are stored as FILE PATHS, dates as yyyy-MM-dd).
class BuildingBodyArtInspectionModel {
  final String inspectionId;
  final int userId;
  final int? permitId;

  /// Schedule the inspection was started from (null = started from a permit).
  final int? scheduleId;

  // ---- Establishment ----
  final String facilityName;
  final String permitNumber;
  final String address;
  final String personInCharge;
  final bool bodyPiercing;
  final bool scarification;
  final bool tattooing;
  final bool branding;
  final String? inspectionType;
  final String? inspectionDate; // yyyy-MM-dd
  final int? inspectorId;
  final String inspectorName;

  // ---- Final Submit ----
  final String? operatorSignPath;
  final String? operatorSignDate; // yyyy-MM-dd
  final String? healthSignPath;
  final String? healthSignDate; // yyyy-MM-dd

  /// Document browsed on the Final Submit tab (sent as "document").
  final String? documentPath;
  final String? documentName;

  final int currentStep;
  final String? createdAt;
  final String? updatedAt;

  const BuildingBodyArtInspectionModel({
    required this.inspectionId,
    required this.userId,
    this.permitId,
    this.scheduleId,
    this.facilityName = '',
    this.permitNumber = '',
    this.address = '',
    this.personInCharge = '',
    this.bodyPiercing = false,
    this.scarification = false,
    this.tattooing = false,
    this.branding = false,
    this.inspectionType,
    this.inspectionDate,
    this.inspectorId,
    this.inspectorName = '',
    this.operatorSignPath,
    this.operatorSignDate,
    this.healthSignPath,
    this.healthSignDate,
    this.documentPath,
    this.documentName,
    this.currentStep = 0,
    this.createdAt,
    this.updatedAt,
  });

  /// "BBA-<userId>-<millis>"
  static String generateId(int userId) =>
      'BBA-$userId-${DateTime.now().millisecondsSinceEpoch}';

  List<String> get bodyArtTypes => [
        if (bodyPiercing) 'Body Piercing',
        if (scarification) 'Scarification',
        if (tattooing) 'Tattooing',
        if (branding) 'Branding',
      ];

  Map<String, Object?> toDb() => {
        'inspection_id': inspectionId,
        'user_id': userId,
        'permit_id': permitId,
        'schedule_id': scheduleId,
        'facility_name': facilityName,
        'permit_number': permitNumber,
        'address': address,
        'person_in_charge': personInCharge,
        'body_piercing': bodyPiercing ? 1 : 0,
        'scarification': scarification ? 1 : 0,
        'tattooing': tattooing ? 1 : 0,
        'branding': branding ? 1 : 0,
        'inspection_type': inspectionType,
        'inspection_date': inspectionDate,
        'inspector_id': inspectorId,
        'inspector_name': inspectorName,
        'operator_sign_path': operatorSignPath,
        'operator_sign_date': operatorSignDate,
        'health_sign_path': healthSignPath,
        'health_sign_date': healthSignDate,
        'document_path': documentPath,
        'document_name': documentName,
        'current_step': currentStep,
      };

  static int? _int(Object? v) =>
      v is int ? v : int.tryParse(v?.toString() ?? '');

  static String? _str(Object? v) {
    final t = v?.toString().trim() ?? '';
    return t.isEmpty ? null : t;
  }

  factory BuildingBodyArtInspectionModel.fromDb(Map<String, Object?> r) {
    return BuildingBodyArtInspectionModel(
      inspectionId: '${r['inspection_id']}',
      userId: _int(r['user_id']) ?? 0,
      permitId: _int(r['permit_id']),
      scheduleId: _int(r['schedule_id']),
      facilityName: _str(r['facility_name']) ?? '',
      permitNumber: _str(r['permit_number']) ?? '',
      address: _str(r['address']) ?? '',
      personInCharge: _str(r['person_in_charge']) ?? '',
      bodyPiercing: _int(r['body_piercing']) == 1,
      scarification: _int(r['scarification']) == 1,
      tattooing: _int(r['tattooing']) == 1,
      branding: _int(r['branding']) == 1,
      inspectionType: _str(r['inspection_type']),
      inspectionDate: _str(r['inspection_date']),
      inspectorId: _int(r['inspector_id']),
      inspectorName: _str(r['inspector_name']) ?? '',
      operatorSignPath: _str(r['operator_sign_path']),
      operatorSignDate: _str(r['operator_sign_date']),
      healthSignPath: _str(r['health_sign_path']),
      healthSignDate: _str(r['health_sign_date']),
      documentPath: _str(r['document_path']),
      documentName: _str(r['document_name']),
      currentStep: _int(r['current_step']) ?? 0,
      createdAt: _str(r['created_at']),
      updatedAt: _str(r['updated_at']),
    );
  }

  /// Same inspection with the given file paths (used to switch between
  /// full paths in memory and relative paths in the database).
  BuildingBodyArtInspectionModel copyWithPaths({
    String? operatorSignPath,
    String? healthSignPath,
    String? documentPath,
  }) =>
      BuildingBodyArtInspectionModel(
        inspectionId: inspectionId,
        userId: userId,
        permitId: permitId,
        scheduleId: scheduleId,
        facilityName: facilityName,
        permitNumber: permitNumber,
        address: address,
        personInCharge: personInCharge,
        bodyPiercing: bodyPiercing,
        scarification: scarification,
        tattooing: tattooing,
        branding: branding,
        inspectionType: inspectionType,
        inspectionDate: inspectionDate,
        inspectorId: inspectorId,
        inspectorName: inspectorName,
        operatorSignPath: operatorSignPath,
        operatorSignDate: operatorSignDate,
        healthSignPath: healthSignPath,
        healthSignDate: healthSignDate,
        documentPath: documentPath,
        documentName: documentName,
        currentStep: currentStep,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );
}

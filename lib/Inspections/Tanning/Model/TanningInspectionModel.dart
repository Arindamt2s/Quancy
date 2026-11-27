/// "Inspection Type" / "Reason for inspection" → inspection_purpose_id.
///
/// The web form and the PDF show Routine, Follow-up, Complaint, Other.
/// Change the ids here if the backend numbers them differently.
class TanningPurpose {
  final int id;
  final String label;
  const TanningPurpose(this.id, this.label);

  static const List<TanningPurpose> all = [
    TanningPurpose(1, 'Routine'),
    TanningPurpose(2, 'Follow-up'),
    TanningPurpose(3, 'Complaint'),
    TanningPurpose(4, 'Other'),
  ];

  static String labelOf(int? id) {
    for (final p in all) {
      if (p.id == id) return p.label;
    }
    return '';
  }
}

/// One row of the TanningInspection table: Establishment tab + Final Submit
/// tab. Dates are stored as yyyy-MM-dd.
class TanningInspectionModel {
  static const String statusIncomplete = 'incomplete';

  final String inspectionId;
  final int userId;
  final int? permitId;
  final int? scheduleId;
  final int? serverInspectionId;

  // ---- Establishment ----
  final String permitNumber;
  final String establishmentName;
  final String address;
  final String personInCharge;
  final String phone;
  final String inspectionDate; // yyyy-MM-dd
  final String tanningDevices; // as typed
  final String inspector; // name
  final int? inspectorId;
  final int? purposeId; // TanningPurpose.id

  // ---- Final Submit ----
  final String reinspectionDate; // yyyy-MM-dd or ''
  final String signDate; // yyyy-MM-dd ("Date")
  final String? inspectorSignPath; // relative file path
  final String? personInChargeSignPath; // relative file path

  final String status;
  final int currentStep;
  final String? createdAt;
  final String? updatedAt;

  const TanningInspectionModel({
    required this.inspectionId,
    required this.userId,
    this.permitId,
    this.scheduleId,
    this.serverInspectionId,
    this.permitNumber = '',
    this.establishmentName = '',
    this.address = '',
    this.personInCharge = '',
    this.phone = '',
    required this.inspectionDate,
    this.tanningDevices = '',
    this.inspector = '',
    this.inspectorId,
    this.purposeId,
    this.reinspectionDate = '',
    this.signDate = '',
    this.inspectorSignPath,
    this.personInChargeSignPath,
    this.status = statusIncomplete,
    this.currentStep = 0,
    this.createdAt,
    this.updatedAt,
  });

  static String generateId(int userId) =>
      'TN-$userId-${DateTime.now().millisecondsSinceEpoch}';

  String get purposeLabel => TanningPurpose.labelOf(purposeId);

  /// Establishment columns only. server_inspection_id, the signatures and
  /// the Final Submit fields are saved by their own calls, so an
  /// Establishment save never clears them.
  Map<String, dynamic> toEstablishmentMap() => {
        'inspection_id': inspectionId,
        'user_id': userId,
        'permit_id': permitId,
        'schedule_id': scheduleId,
        'permit_number': permitNumber,
        'establishment_name': establishmentName,
        'address': address,
        'person_in_charge': personInCharge,
        'phone': phone,
        'inspection_date': inspectionDate,
        'tanning_devices': tanningDevices,
        'inspector': inspector,
        'inspector_id': inspectorId,
        'purpose_id': purposeId,
        'status': status,
        'current_step': currentStep,
      };

  factory TanningInspectionModel.fromMap(Map<String, dynamic> m) {
    String s(String k) => m[k]?.toString() ?? '';
    int? i(String k) => m[k] is int ? m[k] as int : int.tryParse(s(k));
    String? path(String k) => s(k).isEmpty ? null : s(k);
    return TanningInspectionModel(
      inspectionId: s('inspection_id'),
      userId: i('user_id') ?? 0,
      permitId: i('permit_id'),
      scheduleId: i('schedule_id'),
      serverInspectionId: i('server_inspection_id'),
      permitNumber: s('permit_number'),
      establishmentName: s('establishment_name'),
      address: s('address'),
      personInCharge: s('person_in_charge'),
      phone: s('phone'),
      inspectionDate: s('inspection_date'),
      tanningDevices: s('tanning_devices'),
      inspector: s('inspector'),
      inspectorId: i('inspector_id'),
      purposeId: i('purpose_id'),
      reinspectionDate: s('reinspection_date'),
      signDate: s('sign_date'),
      inspectorSignPath: path('inspector_sign_path'),
      personInChargeSignPath: path('pic_sign_path'),
      status: s('status').isEmpty ? statusIncomplete : s('status'),
      currentStep: i('current_step') ?? 0,
      createdAt: m['created_at']?.toString(),
      updatedAt: m['updated_at']?.toString(),
    );
  }

  /// Card title: the establishment name, else the address.
  String get title => establishmentName.isNotEmpty
      ? establishmentName
      : (address.isNotEmpty ? address : 'Unnamed establishment');

  bool matches(String lowerQuery) {
    if (lowerQuery.isEmpty) return true;
    return [
      establishmentName,
      address,
      personInCharge,
      permitNumber,
      inspector,
    ].any((v) => v.toLowerCase().contains(lowerQuery));
  }
}

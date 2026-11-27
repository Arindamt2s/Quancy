import 'dart:convert';

/// One row of the HousingInspection table: Establishment tab + Final Submit
/// tab + how many copies of each section were added.
///
/// Dates are stored as yyyy-MM-dd; numbers as typed (text), converted to
/// int only when the request is built.
class HousingInspectionModel {
  static const String statusIncomplete = 'incomplete';
  static const String yes = 'Yes';
  static const String no = 'No';

  final String inspectionId;
  final int userId;
  final int? permitId;
  final int? scheduleId;
  final int? serverInspectionId;

  // ---- Establishment (header of the PDF) ----
  final String permitNumber;
  final String complainant;
  final String address; // rental property
  final String phone;
  final String floors;
  final String apartmentNumber;
  final String occupants;

  /// 'Yes' / 'No' / '' (not answered).
  final String childrenUnderSix;
  final bool leadDeterminationPerformed;
  final String toBePerformedDate; // yyyy-MM-dd or ''
  final String inspectionDate; // yyyy-MM-dd
  final String propertyOwner;
  final String ownerPhone;
  final String ownerAddress;
  final String habitableRooms;
  final String sleepingRooms;
  final String stories;
  final String dwellingUnits;
  final String roomingUnits;

  // ---- Inspection referrals ----
  final String buildingDepartment;
  final String plumbingDepartment;
  final String wireInspector;
  final String fireDepartment;
  final String housingRehabilitation;
  final String leadPaintInspector;
  final String other1;
  final String other2;

  final String inspector; // name
  final int? inspectorId;

  /// section_id → number of copies (looping ids 1..n). Missing = 1.
  final Map<int, int> sectionLoops;

  // ---- Final Submit ----
  /// 'Yes' / 'No' / '' – "one or more violations … may endanger …"
  final String oneOrMoreViolations;
  final String? inspectorSignPath; // relative file path
  final String signDate; // yyyy-MM-dd

  // ---- Person in charge (Final Submit) ----
  final String personInchargeName;
  final String? personInchargeSignPath; // relative file path
  final String personInchargeSignDate; // yyyy-MM-dd

  final String status;
  final int currentStep;
  final String? createdAt;
  final String? updatedAt;

  const HousingInspectionModel({
    required this.inspectionId,
    required this.userId,
    this.permitId,
    this.scheduleId,
    this.serverInspectionId,
    this.permitNumber = '',
    this.complainant = '',
    this.address = '',
    this.phone = '',
    this.floors = '',
    this.apartmentNumber = '',
    this.occupants = '',
    this.childrenUnderSix = '',
    this.leadDeterminationPerformed = false,
    this.toBePerformedDate = '',
    required this.inspectionDate,
    this.propertyOwner = '',
    this.ownerPhone = '',
    this.ownerAddress = '',
    this.habitableRooms = '',
    this.sleepingRooms = '',
    this.stories = '',
    this.dwellingUnits = '',
    this.roomingUnits = '',
    this.buildingDepartment = '',
    this.plumbingDepartment = '',
    this.wireInspector = '',
    this.fireDepartment = '',
    this.housingRehabilitation = '',
    this.leadPaintInspector = '',
    this.other1 = '',
    this.other2 = '',
    this.inspector = '',
    this.inspectorId,
    this.sectionLoops = const {},
    this.oneOrMoreViolations = '',
    this.inspectorSignPath,
    this.signDate = '',
    this.personInchargeName = '',
    this.personInchargeSignPath,
    this.personInchargeSignDate = '',
    this.status = statusIncomplete,
    this.currentStep = 0,
    this.createdAt,
    this.updatedAt,
  });

  static String generateId(int userId) =>
      'HI-$userId-${DateTime.now().millisecondsSinceEpoch}';

  int loopsOf(int sectionId) => sectionLoops[sectionId] ?? 1;

  static Map<int, int> _decodeLoops(dynamic v) {
    try {
      final m = jsonDecode('${v ?? '{}'}');
      if (m is Map) {
        return {
          for (final e in m.entries)
            if (int.tryParse('${e.key}') != null)
              int.parse('${e.key}'): int.tryParse('${e.value}') ?? 1,
        };
      }
    } catch (_) {}
    return {};
  }

  static String encodeLoops(Map<int, int> loops) =>
      jsonEncode({for (final e in loops.entries) '${e.key}': e.value});

  /// Establishment columns only. server_inspection_id, the signature and the
  /// Final Submit fields are saved by their own calls, so an Establishment
  /// save never clears them.
  Map<String, dynamic> toEstablishmentMap() => {
        'inspection_id': inspectionId,
        'user_id': userId,
        'permit_id': permitId,
        'schedule_id': scheduleId,
        'permit_number': permitNumber,
        'complainant': complainant,
        'address': address,
        'phone': phone,
        'floors': floors,
        'apartment_number': apartmentNumber,
        'occupants': occupants,
        'children_under_six': childrenUnderSix,
        'lead_performed': leadDeterminationPerformed ? 1 : 0,
        'to_be_performed_date': toBePerformedDate,
        'inspection_date': inspectionDate,
        'property_owner': propertyOwner,
        'owner_phone': ownerPhone,
        'owner_address': ownerAddress,
        'habitable_rooms': habitableRooms,
        'sleeping_rooms': sleepingRooms,
        'stories': stories,
        'dwelling_units': dwellingUnits,
        'rooming_units': roomingUnits,
        'building_department': buildingDepartment,
        'plumbing_department': plumbingDepartment,
        'wire_inspector': wireInspector,
        'fire_department': fireDepartment,
        'housing_rehabilitation': housingRehabilitation,
        'lead_paint_inspector': leadPaintInspector,
        'other1': other1,
        'other2': other2,
        'inspector': inspector,
        'inspector_id': inspectorId,
        'status': status,
        'current_step': currentStep,
      };

  factory HousingInspectionModel.fromMap(Map<String, dynamic> m) {
    String s(String k) => m[k]?.toString() ?? '';
    int? i(String k) => m[k] is int ? m[k] as int : int.tryParse(s(k));
    String? path(String k) => s(k).isEmpty ? null : s(k);
    return HousingInspectionModel(
      inspectionId: s('inspection_id'),
      userId: i('user_id') ?? 0,
      permitId: i('permit_id'),
      scheduleId: i('schedule_id'),
      serverInspectionId: i('server_inspection_id'),
      permitNumber: s('permit_number'),
      complainant: s('complainant'),
      address: s('address'),
      phone: s('phone'),
      floors: s('floors'),
      apartmentNumber: s('apartment_number'),
      occupants: s('occupants'),
      childrenUnderSix: s('children_under_six'),
      leadDeterminationPerformed: i('lead_performed') == 1,
      toBePerformedDate: s('to_be_performed_date'),
      inspectionDate: s('inspection_date'),
      propertyOwner: s('property_owner'),
      ownerPhone: s('owner_phone'),
      ownerAddress: s('owner_address'),
      habitableRooms: s('habitable_rooms'),
      sleepingRooms: s('sleeping_rooms'),
      stories: s('stories'),
      dwellingUnits: s('dwelling_units'),
      roomingUnits: s('rooming_units'),
      buildingDepartment: s('building_department'),
      plumbingDepartment: s('plumbing_department'),
      wireInspector: s('wire_inspector'),
      fireDepartment: s('fire_department'),
      housingRehabilitation: s('housing_rehabilitation'),
      leadPaintInspector: s('lead_paint_inspector'),
      other1: s('other1'),
      other2: s('other2'),
      inspector: s('inspector'),
      inspectorId: i('inspector_id'),
      sectionLoops: _decodeLoops(m['section_loops_json']),
      oneOrMoreViolations: s('one_or_more_violations'),
      inspectorSignPath: path('inspector_sign_path'),
      signDate: s('sign_date'),
      personInchargeName: s('person_incharge_name'),
      personInchargeSignPath: path('person_incharge_sign_path'),
      personInchargeSignDate: s('person_incharge_sign_date'),
      status: s('status').isEmpty ? statusIncomplete : s('status'),
      currentStep: i('current_step') ?? 0,
      createdAt: m['created_at']?.toString(),
      updatedAt: m['updated_at']?.toString(),
    );
  }

  /// Card title: the rental address, else the complainant.
  String get title => address.isNotEmpty
      ? address
      : (complainant.isNotEmpty ? complainant : 'Unnamed property');

  bool matches(String lowerQuery) {
    if (lowerQuery.isEmpty) return true;
    return [
      address,
      complainant,
      propertyOwner,
      permitNumber,
      apartmentNumber,
      inspector,
    ].any((v) => v.toLowerCase().contains(lowerQuery));
  }
}
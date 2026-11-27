import 'dart:convert';

/// One row of the RoomingInspection table: Establishment tab + Final Submit
/// tab + how many copies of each section were added.
///
/// Dates are stored as yyyy-MM-dd; numbers as typed (text), converted to
/// int only when the request is built.
class RoomingInspectionModel {
  static const String statusIncomplete = 'incomplete';
  static const String yes = 'Yes';
  static const String no = 'No';

  final String inspectionId;
  final int userId;
  final int? permitId;
  final int? scheduleId;
  final int? serverInspectionId;

  // ---- Establishment ----
  final String permitNumber;
  final String establishmentName;
  final String address;
  final String phone;
  final String floors;
  final String apartmentNumber;
  final String occupants;

  /// 'Yes' / 'No' / '' (not answered).
  final String loModIncome;
  final String race;

  /// 'Yes' / 'No' / ''.
  final String femaleHeadOfHousehold;
  final String numberOfOccupants;

  /// 'Yes' / 'No' / ''.
  final String childrenUnderSix;
  final bool leadDeterminationPerformed;
  final String toBePerformedDate; // yyyy-MM-dd or ''
  final String inspectionDate; // yyyy-MM-dd
  final String propertyOwner;
  final String ownerAddress;
  final String ownerPhone;

  // ---- Property information ----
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
  final String receiverName;
  final String? receiverSignPath; // relative file path

  final String status;
  final int currentStep;
  final String? createdAt;
  final String? updatedAt;

  const RoomingInspectionModel({
    required this.inspectionId,
    required this.userId,
    this.permitId,
    this.scheduleId,
    this.serverInspectionId,
    this.permitNumber = '',
    this.establishmentName = '',
    this.address = '',
    this.phone = '',
    this.floors = '',
    this.apartmentNumber = '',
    this.occupants = '',
    this.loModIncome = '',
    this.race = '',
    this.femaleHeadOfHousehold = '',
    this.numberOfOccupants = '',
    this.childrenUnderSix = '',
    this.leadDeterminationPerformed = false,
    this.toBePerformedDate = '',
    required this.inspectionDate,
    this.propertyOwner = '',
    this.ownerAddress = '',
    this.ownerPhone = '',
    this.habitableRooms = '',
    this.sleepingRooms = '',
    this.stories = '',
    this.dwellingUnits = '',
    this.roomingUnits = '',
    this.buildingDepartment = '',
    this.plumbingDepartment = '',
    this.wireInspector = '',
    this.fireDepartment = '',
    this.other1 = '',
    this.other2 = '',
    this.inspector = '',
    this.inspectorId,
    this.sectionLoops = const {},
    this.oneOrMoreViolations = '',
    this.inspectorSignPath,
    this.signDate = '',
    this.receiverName = '',
    this.receiverSignPath,
    this.status = statusIncomplete,
    this.currentStep = 0,
    this.createdAt,
    this.updatedAt,
  });

  static String generateId(int userId) =>
      'RI-$userId-${DateTime.now().millisecondsSinceEpoch}';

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

  /// Establishment columns only. server_inspection_id, the signatures and the
  /// Final Submit fields are saved by their own calls, so an Establishment
  /// save never clears them.
  Map<String, dynamic> toEstablishmentMap() => {
        'inspection_id': inspectionId,
        'user_id': userId,
        'permit_id': permitId,
        'schedule_id': scheduleId,
        'permit_number': permitNumber,
        'establishment_name': establishmentName,
        'address': address,
        'phone': phone,
        'floors': floors,
        'apartment_number': apartmentNumber,
        'occupants': occupants,
        'lo_mod_income': loModIncome,
        'race': race,
        'female_head_of_household': femaleHeadOfHousehold,
        'number_of_occupants': numberOfOccupants,
        'children_under_six': childrenUnderSix,
        'lead_performed': leadDeterminationPerformed ? 1 : 0,
        'to_be_performed_date': toBePerformedDate,
        'inspection_date': inspectionDate,
        'property_owner': propertyOwner,
        'owner_address': ownerAddress,
        'owner_phone': ownerPhone,
        'habitable_rooms': habitableRooms,
        'sleeping_rooms': sleepingRooms,
        'stories': stories,
        'dwelling_units': dwellingUnits,
        'rooming_units': roomingUnits,
        'building_department': buildingDepartment,
        'plumbing_department': plumbingDepartment,
        'wire_inspector': wireInspector,
        'fire_department': fireDepartment,
        'other1': other1,
        'other2': other2,
        'inspector': inspector,
        'inspector_id': inspectorId,
        'status': status,
        'current_step': currentStep,
      };

  factory RoomingInspectionModel.fromMap(Map<String, dynamic> m) {
    String s(String k) => m[k]?.toString() ?? '';
    int? i(String k) => m[k] is int ? m[k] as int : int.tryParse(s(k));
    String? path(String k) => s(k).isEmpty ? null : s(k);
    return RoomingInspectionModel(
      inspectionId: s('inspection_id'),
      userId: i('user_id') ?? 0,
      permitId: i('permit_id'),
      scheduleId: i('schedule_id'),
      serverInspectionId: i('server_inspection_id'),
      permitNumber: s('permit_number'),
      establishmentName: s('establishment_name'),
      address: s('address'),
      phone: s('phone'),
      floors: s('floors'),
      apartmentNumber: s('apartment_number'),
      occupants: s('occupants'),
      loModIncome: s('lo_mod_income'),
      race: s('race'),
      femaleHeadOfHousehold: s('female_head_of_household'),
      numberOfOccupants: s('number_of_occupants'),
      childrenUnderSix: s('children_under_six'),
      leadDeterminationPerformed: i('lead_performed') == 1,
      toBePerformedDate: s('to_be_performed_date'),
      inspectionDate: s('inspection_date'),
      propertyOwner: s('property_owner'),
      ownerAddress: s('owner_address'),
      ownerPhone: s('owner_phone'),
      habitableRooms: s('habitable_rooms'),
      sleepingRooms: s('sleeping_rooms'),
      stories: s('stories'),
      dwellingUnits: s('dwelling_units'),
      roomingUnits: s('rooming_units'),
      buildingDepartment: s('building_department'),
      plumbingDepartment: s('plumbing_department'),
      wireInspector: s('wire_inspector'),
      fireDepartment: s('fire_department'),
      other1: s('other1'),
      other2: s('other2'),
      inspector: s('inspector'),
      inspectorId: i('inspector_id'),
      sectionLoops: _decodeLoops(m['section_loops_json']),
      oneOrMoreViolations: s('one_or_more_violations'),
      inspectorSignPath: path('inspector_sign_path'),
      signDate: s('sign_date'),
      receiverName: s('receiver_name'),
      receiverSignPath: path('receiver_sign_path'),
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
      propertyOwner,
      permitNumber,
      apartmentNumber,
      inspector,
    ].any((v) => v.toLowerCase().contains(lowerQuery));
  }
}

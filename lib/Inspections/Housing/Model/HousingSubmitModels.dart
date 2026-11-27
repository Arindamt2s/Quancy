import 'package:quincy/Inspections/Housing/Model/HousingAnswerModel.dart';
import 'package:quincy/Inspections/Housing/Model/HousingInspectionModel.dart';

/// yyyy-MM-dd → MM-dd-yyyy ('' stays '').
String housingApiDate(String db) {
  final d = DateTime.tryParse(db);
  if (d == null) return db;
  return '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}-${d.year}';
}

int _num(String s) => int.tryParse(s.trim()) ?? 0;

/// Body of POST /housing/inspection
class HousingInspectionRequest {
  final int complaintHousingId;
  final int scheduleId;

  // ---- Complainant / tenant ----
  final String complainant;
  final String complainantAddress;
  final String complainantEmail;
  final String tenantTel;

  // ---- Owner ----
  final String ownerName;
  final String ownerPhone;
  final String ownerAddress;
  final String ownerEmail;

  final String inspectionType; // e.g. "Reinspection"
  final int floors;
  final String apartmentNumber;
  final int occupants;
  final String occupantName;
  final String under6Children; // 'y' = Yes, 'n' = No
  final String leadDeterminationPerformed; // "Yes" / "No"
  final String toBePerformedDate; // MM-dd-yyyy
  final int habitableRooms;
  final int sleepingRooms;
  final int stories;
  final int dwellingUnits;
  final int roomingUnits;

  // ---- Referrals (old keys) ----
  final String buildingDepartment;
  final String plumbingDepartment;
  final String wireInspector;
  final String fireDepartment;
  final String housingRehabilitation;
  final String leadPaintInspector;
  final String other1;
  final String other2;

  final int inspectorId;

  // ---- Referrals (new keys) ----
  // referral_electric, referral_fire, referral_plumbing, referral_building
  // and referral_other are always sent as 0.

  // ---- Re-inspection ----
  final String reinspectionDate; // MM-dd-yyyy
  final String reinspectionTime; // HH:mm

  final String date; // inspection date, MM-dd-yyyy

  // ---- Person in charge ----
  final String personInchargeName;
  final String personInchargeSignDate; // MM-dd-yyyy

  // ---- Signatures (base64) ----
  final String inspectorSign;
  final String personInchargeSign;

  const HousingInspectionRequest({
    required this.complaintHousingId,
    required this.scheduleId,
    required this.complainant,
    required this.complainantAddress,
    required this.complainantEmail,
    required this.tenantTel,
    required this.ownerName,
    required this.ownerPhone,
    required this.ownerAddress,
    required this.ownerEmail,
    required this.inspectionType,
    required this.floors,
    required this.apartmentNumber,
    required this.occupants,
    required this.occupantName,
    required this.under6Children,
    required this.leadDeterminationPerformed,
    required this.toBePerformedDate,
    required this.habitableRooms,
    required this.sleepingRooms,
    required this.stories,
    required this.dwellingUnits,
    required this.roomingUnits,
    required this.buildingDepartment,
    required this.plumbingDepartment,
    required this.wireInspector,
    required this.fireDepartment,
    required this.housingRehabilitation,
    required this.leadPaintInspector,
    required this.other1,
    required this.other2,
    required this.inspectorId,
    required this.reinspectionDate,
    required this.reinspectionTime,
    required this.date,
    required this.personInchargeName,
    required this.personInchargeSignDate,
    required this.inspectorSign,
    required this.personInchargeSign,
  });

  /// Builds the body from the saved inspection.
  ///
  /// [complaintHousingId] is the complaint id of the Housing record; when not
  /// given, the saved permit id is used. Values the form does not collect yet
  /// (emails, occupant name, inspection type, re-inspection, person in
  /// charge) are optional and sent as ''. Dates passed here are yyyy-MM-dd
  /// and are converted to MM-dd-yyyy.
  factory HousingInspectionRequest.fromInspection(
    HousingInspectionModel i, {
    required int inspectorId,
    required int scheduleId,
    required String inspectorSignBase64,
    int? complaintHousingId,
    String complainantEmail = '',
    String ownerEmail = '',
    String inspectionType = '',
    String occupantName = '',
    String reinspectionDate = '',
    String reinspectionTime = '',
    String personInchargeName = '',
    String personInchargeSignDate = '',
    String personInchargeSignBase64 = '',
  }) =>
      HousingInspectionRequest(
        complaintHousingId: complaintHousingId ?? i.permitId ?? 0,
        scheduleId: scheduleId,
        complainant: i.complainant,
        complainantAddress: i.address,
        complainantEmail: complainantEmail.trim(),
        tenantTel: i.phone,
        ownerName: i.propertyOwner,
        ownerPhone: i.ownerPhone,
        ownerAddress: i.ownerAddress,
        ownerEmail: ownerEmail.trim(),
        inspectionType: inspectionType,
        floors: _num(i.floors),
        apartmentNumber: i.apartmentNumber,
        occupants: _num(i.occupants),
        occupantName: occupantName.trim(),
        under6Children:
            i.childrenUnderSix == HousingInspectionModel.yes ? 'y' : 'n',
        leadDeterminationPerformed: i.leadDeterminationPerformed
            ? HousingInspectionModel.yes
            : HousingInspectionModel.no,
        toBePerformedDate: housingApiDate(i.toBePerformedDate),
        habitableRooms: _num(i.habitableRooms),
        sleepingRooms: _num(i.sleepingRooms),
        stories: _num(i.stories),
        dwellingUnits: _num(i.dwellingUnits),
        roomingUnits: _num(i.roomingUnits),
        buildingDepartment: i.buildingDepartment,
        plumbingDepartment: i.plumbingDepartment,
        wireInspector: i.wireInspector,
        fireDepartment: i.fireDepartment,
        housingRehabilitation: i.housingRehabilitation,
        leadPaintInspector: i.leadPaintInspector,
        other1: i.other1,
        other2: i.other2,
        inspectorId: inspectorId,
        reinspectionDate: housingApiDate(reinspectionDate),
        reinspectionTime: reinspectionTime.trim(),
        date: housingApiDate(i.inspectionDate),
        personInchargeName: personInchargeName.trim(),
        personInchargeSignDate: housingApiDate(personInchargeSignDate),
        inspectorSign: inspectorSignBase64,
        personInchargeSign: personInchargeSignBase64,
      );

  Map<String, dynamic> toJson() => {
        'complaint_housing_id': complaintHousingId,
        'schedule_id': scheduleId,
        'complainant': complainant,
        'complainant_address': complainantAddress,
        'complainant_email': complainantEmail,
        'tenant_tel': tenantTel,
        'owner_name': ownerName,
        'owner_phone': ownerPhone,
        'owner_address': ownerAddress,
        'owner_email': ownerEmail,
        'inspection_type': inspectionType,
        'floors': floors,
        'apartment_number': apartmentNumber,
        'occupants': occupants,
        'occupant_name': occupantName,
        'under_6_children': under6Children,
        'led_determination_performed': leadDeterminationPerformed,
        'to_be_performed_date': toBePerformedDate,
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
        'inspector_id': inspectorId,
        'referral_electric': 0,
        'referral_fire': 0,
        'referral_plumbing': 0,
        'referral_building': 0,
        'referral_other': 0,
        'reinspection_date': reinspectionDate,
        'reinspection_time': reinspectionTime,
        'date': date,
        'person_incharge_name': personInchargeName,
        'person_incharge_sign_date': personInchargeSignDate,
        'inspector_sign': inspectorSign,
        'person_incharge_sign': personInchargeSign,
      };
}

/// One element of the array sent to POST /housing/inspection-item
class HousingInspectionItemRequest {
  static const List<String> imageKeys = ['image', 'image1', 'image2', 'image3'];

  final int inspectionId;
  final int sectionId;
  final int loopingId;
  final int itemId;
  final String status; // 'Y', 'X' or ''
  final String comment;
  final List<String> imagesBase64;

  /// Local answer this element came from (to mark it uploaded).
  final String answerKey;

  const HousingInspectionItemRequest({
    required this.inspectionId,
    required this.sectionId,
    required this.loopingId,
    required this.itemId,
    required this.answerKey,
    this.status = '',
    this.comment = '',
    this.imagesBase64 = const [],
  });

  factory HousingInspectionItemRequest.fromAnswer(
    HousingAnswerModel a,
    int serverInspectionId, {
    required List<String> imagesBase64,
  }) =>
      HousingInspectionItemRequest(
        inspectionId: serverInspectionId,
        sectionId: a.sectionId,
        loopingId: a.loopingId,
        itemId: a.itemId,
        answerKey: a.key,
        status: a.status ?? '',
        comment: a.comment.trim(),
        imagesBase64: imagesBase64,
      );

  bool get hasData =>
      status.isNotEmpty ||
      comment.isNotEmpty ||
      imagesBase64.any((e) => e.isNotEmpty);

  /// Rough request size, used to split big uploads into batches.
  int get approxBytes =>
      200 + comment.length + imagesBase64.fold(0, (s, e) => s + e.length);

  Map<String, dynamic> toJson() => {
        'inspection_id': inspectionId,
        'section_id': sectionId,
        'looping_id': loopingId,
        'item_id': itemId,
        'status': status,
        'comment': comment,
        for (var i = 0; i < imageKeys.length; i++)
          imageKeys[i]: i < imagesBase64.length ? imagesBase64[i] : '',
      };
}
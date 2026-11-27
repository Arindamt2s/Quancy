import 'package:quincy/Inspections/Rooming/Model/RoomingAnswerModel.dart';
import 'package:quincy/Inspections/Rooming/Model/RoomingInspectionModel.dart';

/// yyyy-MM-dd → MM-dd-yyyy ('' stays '').
String roomingApiDate(String db) {
  final d = DateTime.tryParse(db);
  if (d == null) return db;
  return '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}-${d.year}';
}

int _num(String s) => int.tryParse(s.trim()) ?? 0;

/// 'Yes' → 'y', anything else → 'n'.
String _yn(String v) => v == RoomingInspectionModel.yes ? 'y' : 'n';

/// 'Yes' → 'Yes', anything else → 'No'.
String _yesNo(String v) =>
    v == RoomingInspectionModel.yes ? RoomingInspectionModel.yes : RoomingInspectionModel.no;

/// Body of POST /rooming/inspection
class RoomingInspectionRequest {
  final int scheduleId;
  final int roomingPermitId;
  final String permitNumber;
  final int floors;
  final String apartmentNumber;
  final int occupants;
  final String loModIncome; // "Yes" / "No"
  final String race;
  final String householdHeadFemale; // "Yes" / "No"
  final int numberOfOccupants;
  final String toBePerformedDate; // MM-dd-yyyy
  final String under6Children; // 'y' / 'n'
  final String leadDeterminationPerformed; // "Yes" / "No"
  final int habitableRooms;
  final int sleepingRooms;
  final int stories;
  final int dwellingUnits;
  final int roomingUnits;
  final String buildingDepartment;
  final String plumbingDepartment;
  final String wireInspector;
  final String fireDepartment;
  final String other1;
  final String other2;
  final String oneOrMoreViolations; // 'y' / 'n'
  final String inspectorName;
  final String inspectorSignDate; // MM-dd-yyyy
  final String receiverName;
  final String signature; // inspector, base64
  final String receiverSignature; // base64

  const RoomingInspectionRequest({
    required this.scheduleId,
    required this.roomingPermitId,
    required this.permitNumber,
    required this.floors,
    required this.apartmentNumber,
    required this.occupants,
    required this.loModIncome,
    required this.race,
    required this.householdHeadFemale,
    required this.numberOfOccupants,
    required this.toBePerformedDate,
    required this.under6Children,
    required this.leadDeterminationPerformed,
    required this.habitableRooms,
    required this.sleepingRooms,
    required this.stories,
    required this.dwellingUnits,
    required this.roomingUnits,
    required this.buildingDepartment,
    required this.plumbingDepartment,
    required this.wireInspector,
    required this.fireDepartment,
    required this.other1,
    required this.other2,
    required this.oneOrMoreViolations,
    required this.inspectorName,
    required this.inspectorSignDate,
    required this.receiverName,
    required this.signature,
    required this.receiverSignature,
  });

  factory RoomingInspectionRequest.fromInspection(
    RoomingInspectionModel i, {
    required int scheduleId,
    required String inspectorName,
    required String signatureBase64,
    required String receiverSignatureBase64,
  }) =>
      RoomingInspectionRequest(
        scheduleId: scheduleId,
        roomingPermitId: i.permitId ?? 0,
        permitNumber: i.permitNumber,
        floors: _num(i.floors),
        apartmentNumber: i.apartmentNumber,
        occupants: _num(i.occupants),
        loModIncome: _yesNo(i.loModIncome),
        race: i.race,
        householdHeadFemale: _yesNo(i.femaleHeadOfHousehold),
        numberOfOccupants: _num(i.numberOfOccupants),
        toBePerformedDate: roomingApiDate(i.toBePerformedDate),
        under6Children: _yn(i.childrenUnderSix),
        leadDeterminationPerformed: i.leadDeterminationPerformed
            ? RoomingInspectionModel.yes
            : RoomingInspectionModel.no,
        habitableRooms: _num(i.habitableRooms),
        sleepingRooms: _num(i.sleepingRooms),
        stories: _num(i.stories),
        dwellingUnits: _num(i.dwellingUnits),
        roomingUnits: _num(i.roomingUnits),
        buildingDepartment: i.buildingDepartment,
        plumbingDepartment: i.plumbingDepartment,
        wireInspector: i.wireInspector,
        fireDepartment: i.fireDepartment,
        other1: i.other1,
        other2: i.other2,
        oneOrMoreViolations: _yn(i.oneOrMoreViolations),
        inspectorName: inspectorName,
        inspectorSignDate:
            roomingApiDate(i.signDate.isNotEmpty ? i.signDate : i.inspectionDate),
        receiverName: i.receiverName,
        signature: signatureBase64,
        receiverSignature: receiverSignatureBase64,
      );

  Map<String, dynamic> toJson() => {
        'schedule_id': scheduleId,
        'rooming_permit_id': roomingPermitId,
        'permit_number': permitNumber,
        'floors': floors,
        'apartment_number': apartmentNumber,
        'occupants': occupants,
        'lo_mod_income': loModIncome,
        'race': race,
        'household_head_female': householdHeadFemale,
        'number_of_occupants': numberOfOccupants,
        'to_be_performed_date': toBePerformedDate,
        'under_6_children': under6Children,
        'led_determination_performed': leadDeterminationPerformed,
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
        'one_or_more_violations': oneOrMoreViolations,
        'inspector_name': inspectorName,
        'inspector_sign_date': inspectorSignDate,
        'receiver_name': receiverName,
        'signature': signature,
        'receiver_signature': receiverSignature,
      };
}

/// One element of the array sent to POST /rooming/inspection-item
class RoomingInspectionItemRequest {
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

  const RoomingInspectionItemRequest({
    required this.inspectionId,
    required this.sectionId,
    required this.loopingId,
    required this.itemId,
    required this.answerKey,
    this.status = '',
    this.comment = '',
    this.imagesBase64 = const [],
  });

  factory RoomingInspectionItemRequest.fromAnswer(
    RoomingAnswerModel a,
    int serverInspectionId, {
    required List<String> imagesBase64,
  }) =>
      RoomingInspectionItemRequest(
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

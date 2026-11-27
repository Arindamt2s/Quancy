import 'package:quincy/Inspections/ShortTermRental/Model/ShortTermRentalAnswerModel.dart';
import 'package:quincy/Inspections/ShortTermRental/Model/ShortTermRentalInspectionModel.dart';

/// yyyy-MM-dd → MM-dd-yyyy ('' stays '').
String shortTermRentalApiDate(String db) {
  final d = DateTime.tryParse(db);
  if (d == null) return db;
  return '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}-${d.year}';
}

int _num(String s) => int.tryParse(s.trim()) ?? 0;

/// Body of POST /short-term-rental/inspection
class ShortTermRentalInspectionRequest {
  final int permitId;
  final int scheduleId;
  final int floors;
  final String apartmentNumber;
  final int occupants;
  final String under6Children; // 'y' = Yes, 'n' = No
  final String leadDeterminationPerformed; // "Yes" / "No"
  final String toBePerformedDate; // MM-dd-yyyy
  final int habitableRooms;
  final int sleepingRooms;
  final int stories;
  final int dwellingUnits;
  final int roomingUnits;
  final String buildingDepartment;
  final String plumbingDepartment;
  final String wireInspector;
  final String fireDepartment;
  final String housingRehabilitation;
  final String leadPaintInspector;
  final String other1;
  final String other2;
  final int inspectorId;
  final String oneOrMoreViolations; // 'y' = Yes, 'n' = No
  final String date; // inspection date, MM-dd-yyyy
  final String inspectorSign; // base64

  const ShortTermRentalInspectionRequest({
    required this.permitId,
    required this.scheduleId,
    required this.floors,
    required this.apartmentNumber,
    required this.occupants,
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
    required this.oneOrMoreViolations,
    required this.date,
    required this.inspectorSign,
  });

  factory ShortTermRentalInspectionRequest.fromInspection(
    ShortTermRentalInspectionModel i, {
    required int inspectorId,
    required int scheduleId,
    required String inspectorSignBase64,
  }) =>
      ShortTermRentalInspectionRequest(
        permitId: i.permitId ?? 0,
        scheduleId: scheduleId,
        floors: _num(i.floors),
        apartmentNumber: i.apartmentNumber,
        occupants: _num(i.occupants),
        under6Children:
            i.childrenUnderSix == ShortTermRentalInspectionModel.yes ? 'y' : 'n',
        leadDeterminationPerformed: i.leadDeterminationPerformed
            ? ShortTermRentalInspectionModel.yes
            : ShortTermRentalInspectionModel.no,
        toBePerformedDate: shortTermRentalApiDate(i.toBePerformedDate),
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
        oneOrMoreViolations:
            i.oneOrMoreViolations == ShortTermRentalInspectionModel.yes ? 'y' : 'n',
        date: shortTermRentalApiDate(i.inspectionDate),
        inspectorSign: inspectorSignBase64,
      );

  Map<String, dynamic> toJson() => {
        'permit_id': permitId,
        'schedule_id': scheduleId,
        'floors': floors,
        'apartment_number': apartmentNumber,
        'occupants': occupants,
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
        'one_or_more_violations': oneOrMoreViolations,
        'date': date,
        'inspector_sign': inspectorSign,
      };
}

/// One element of the array sent to POST /short-term-rental/inspection-item
class ShortTermRentalInspectionItemRequest {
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

  const ShortTermRentalInspectionItemRequest({
    required this.inspectionId,
    required this.sectionId,
    required this.loopingId,
    required this.itemId,
    required this.answerKey,
    this.status = '',
    this.comment = '',
    this.imagesBase64 = const [],
  });

  factory ShortTermRentalInspectionItemRequest.fromAnswer(
    ShortTermRentalAnswerModel a,
    int serverInspectionId, {
    required List<String> imagesBase64,
  }) =>
      ShortTermRentalInspectionItemRequest(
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
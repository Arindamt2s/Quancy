import 'package:quincy/Inspections/Rodent/Model/RodentModels.dart';

/// yyyy-MM-dd → MM-dd-yyyy ('' stays '').
String rodentApiDate(String db) {
  final d = DateTime.tryParse(db);
  if (d == null) return db;
  return '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}-${d.year}';
}

/// Body of POST /rodent/inspection
class RodentInspectionRequest {
  final int scheduleId;
  final String establishmentType;
  final String establishmentAddress;
  final String dateOfComplaint; // MM-dd-yyyy
  final String natureOfComplaint;
  final String dateOfInspection; // MM-dd-yyyy
  final int inspectorId;
  final String nameOfComplaint; // complainant name
  final String phone;
  final String totalArsScore;
  final String noteOfInspection;
  final String lat;
  final String long;
  final String baiting;
  final String inspectorSign; // base64
  final String personSign; // base64

  const RodentInspectionRequest({
    required this.scheduleId,
    required this.establishmentType,
    required this.establishmentAddress,
    required this.dateOfComplaint,
    required this.natureOfComplaint,
    required this.dateOfInspection,
    required this.inspectorId,
    required this.nameOfComplaint,
    required this.phone,
    required this.totalArsScore,
    required this.noteOfInspection,
    required this.lat,
    required this.long,
    required this.baiting,
    required this.inspectorSign,
    required this.personSign,
  });

  factory RodentInspectionRequest.fromInspection(
    RodentInspectionModel i, {
    required int inspectorId,
    required int scheduleId,
    required String inspectorSignBase64,
    String personSignBase64 = '',
  }) =>
      RodentInspectionRequest(
        scheduleId: scheduleId,
        establishmentType: i.establishmentType,
        establishmentAddress: i.establishmentAddress,
        dateOfComplaint: rodentApiDate(i.dateOfComplaint),
        natureOfComplaint: i.natureOfComplaint,
        dateOfInspection: rodentApiDate(i.dateOfInspection),
        inspectorId: inspectorId,
        nameOfComplaint: i.complainantName,
        phone: i.phone,
        totalArsScore: i.totalArsScore.trim(),
        noteOfInspection: i.notes.trim(),
        lat: i.lat.trim(),
        long: i.long.trim(),
        baiting: i.baiting,
        inspectorSign: inspectorSignBase64,
        personSign: personSignBase64,
      );

  Map<String, dynamic> toJson() => {
        'schedule_id': scheduleId,
        'establishment_type': establishmentType,
        'establishment_address': establishmentAddress,
        'date_of_complaint': dateOfComplaint,
        'nature_of_complaint': natureOfComplaint,
        'date_of_inspection': dateOfInspection,
        'inspector_id': inspectorId,
        'name_of_complaint': nameOfComplaint,
        'phone': phone,
        'total_ars_score': totalArsScore,
        'note_of_inspection': noteOfInspection,
        'lat': lat,
        'long': long,
        'baiting': baiting,
        'inspector_sign': inspectorSign,
        'person_sign': personSign,
      };
}

/// One element of the array sent to POST /rodent/inspection-item
class RodentInspectionItemRequest {
  final int inspectionId;
  final int itemId;
  final String status; // 'Y', 'X' or ''
  final String comment;
  final String imageBase64; // '' = no photo

  const RodentInspectionItemRequest({
    required this.inspectionId,
    required this.itemId,
    this.status = '',
    this.comment = '',
    this.imageBase64 = '',
  });

  factory RodentInspectionItemRequest.fromAnswer(
    RodentAnswerModel a,
    int serverInspectionId, {
    required String imageBase64,
  }) =>
      RodentInspectionItemRequest(
        inspectionId: serverInspectionId,
        itemId: a.itemId,
        status: a.status ?? '',
        comment: a.comment.trim(),
        imageBase64: imageBase64,
      );

  bool get hasData =>
      status.isNotEmpty || comment.isNotEmpty || imageBase64.isNotEmpty;

  /// Rough request size, used to split big uploads into batches.
  int get approxBytes => 150 + comment.length + imageBase64.length;

  Map<String, dynamic> toJson() => {
        'inspection_id': inspectionId,
        'item_id': itemId,
        'status': status,
        'comment': comment,
        'image': imageBase64,
      };
}

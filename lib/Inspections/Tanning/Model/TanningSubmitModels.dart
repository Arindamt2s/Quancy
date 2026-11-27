import 'dart:typed_data';

import 'package:quincy/Inspections/Tanning/Model/TanningAnswerModel.dart';
import 'package:quincy/Inspections/Tanning/Model/TanningInspectionModel.dart';

/// yyyy-MM-dd → MM-dd-yyyy ('' stays '').
String tanningApiDate(String db) {
  final d = DateTime.tryParse(db);
  if (d == null) return db;
  return '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}-${d.year}';
}

/// Body of POST /tanning/inspection
///
/// {
///   "schedule_id": 42, "tanning_permit_id": 12, "permit_number": "TN-0012",
///   "inspection_purpose_id": 1, "inspection_date": "11-12-2026",
///   "re_inspection_date": "12-12-2026", "date": "11-12-2026",
///   "inspector_id": 7, "tanning_devices": "4",
///   "inspector_sign": "...", "person_in_charge_sign": "..."
/// }
class TanningInspectionRequest {
  final int scheduleId;
  final int tanningPermitId;
  final String permitNumber;
  final int inspectionPurposeId;
  final String inspectionDate; // MM-dd-yyyy
  final String reInspectionDate; // MM-dd-yyyy or ''
  final String date; // MM-dd-yyyy
  final int inspectorId;
  final String tanningDevices;
  final String inspectorSign; // base64
  final String personInChargeSign; // base64

  const TanningInspectionRequest({
    required this.scheduleId,
    required this.tanningPermitId,
    required this.permitNumber,
    required this.inspectionPurposeId,
    required this.inspectionDate,
    required this.reInspectionDate,
    required this.date,
    required this.inspectorId,
    required this.tanningDevices,
    required this.inspectorSign,
    required this.personInChargeSign,
  });

  factory TanningInspectionRequest.fromInspection(
    TanningInspectionModel i, {
    required int inspectorId,
    required int scheduleId,
    required String inspectorSignBase64,
    required String personInChargeSignBase64,
  }) =>
      TanningInspectionRequest(
        scheduleId: scheduleId,
        tanningPermitId: i.permitId ?? 0,
        permitNumber: i.permitNumber,
        inspectionPurposeId: i.purposeId ?? 0,
        inspectionDate: tanningApiDate(i.inspectionDate),
        reInspectionDate: tanningApiDate(i.reinspectionDate),
        date: tanningApiDate(
            i.signDate.isNotEmpty ? i.signDate : i.inspectionDate),
        inspectorId: inspectorId,
        tanningDevices: i.tanningDevices.trim(),
        inspectorSign: inspectorSignBase64,
        personInChargeSign: personInChargeSignBase64,
      );

  Map<String, dynamic> toJson() => {
        'schedule_id': scheduleId,
        'tanning_permit_id': tanningPermitId,
        'permit_number': permitNumber,
        'inspection_purpose_id': inspectionPurposeId,
        'inspection_date': inspectionDate,
        're_inspection_date': reInspectionDate,
        'date': date,
        'inspector_id': inspectorId,
        'tanning_devices': tanningDevices,
        'inspector_sign': inspectorSign,
        'person_in_charge_sign': personInChargeSign,
      };
}

/// One POST /tanning/inspection-details request (multipart/form-data),
/// sent once per answered item:
///
///   inspection_id  integer  (required) id returned by /tanning/inspection
///   item_id        integer  (required) id from /tanning/items-list
///   status         string   (required) Y = compliant, X = violation,
///                                       NA = not applicable
///   comment        string   (required)
///   image, image1, image2, image3   file (optional photos 1–4)
class TanningInspectionItemRequest {
  static const List<String> imageKeys = ['image', 'image1', 'image2', 'image3'];

  /// "comment" is required by the API. Sent when the inspector wrote
  /// nothing; change it (e.g. to 'N/A') if the server rejects ''.
  static const String emptyComment = '';

  final int inspectionId;
  final int itemId;
  final String status; // 'Y', 'X' or 'NA'
  final String comment;

  /// One entry per photo slot (image … image3); null = no photo.
  /// JPEG bytes, already compressed.
  final List<Uint8List?> images;

  const TanningInspectionItemRequest({
    required this.inspectionId,
    required this.itemId,
    required this.status,
    this.comment = '',
    this.images = const [],
  });

  factory TanningInspectionItemRequest.fromAnswer(
    TanningAnswerModel a,
    int serverInspectionId, {
    required List<Uint8List?> images,
  }) =>
      TanningInspectionItemRequest(
        inspectionId: serverInspectionId,
        itemId: a.itemId,
        status: a.status ?? '',
        comment: a.comment.trim(),
        images: images,
      );

  /// Only items with a status are sent (status is required).
  bool get hasData => status.isNotEmpty;

  /// Text fields of the form.
  Map<String, String> get fields => {
        'inspection_id': '$inspectionId',
        'item_id': '$itemId',
        'status': status,
        'comment': comment.isEmpty ? emptyComment : comment,
      };

  /// imageKeys[i] → bytes, only for the slots that have a photo.
  Map<String, Uint8List> get files => {
        for (var i = 0; i < imageKeys.length && i < images.length; i++)
          if (images[i] != null && images[i]!.isNotEmpty) imageKeys[i]: images[i]!,
      };

  /// For the debug log (no image bytes).
  Map<String, dynamic> toLog() => {
        ...fields,
        for (final e in files.entries) e.key: '<jpeg ${e.value.length} bytes>',
      };
}
import 'dart:typed_data';

import 'package:quincy/Inspections/IceRink/Model/IceRinkAnswerModel.dart';
import 'package:quincy/Inspections/IceRink/Model/IceRinkInspectionModel.dart';

/// yyyy-MM-dd → MM-dd-yyyy ('' stays '').
String iceRinkApiDate(String db) {
  final d = DateTime.tryParse(db);
  if (d == null) return db;
  return '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}-${d.year}';
}

/// Body of POST /ice-rink/inspection (JSON). Keys exactly as the API:
///
/// permit_id, permit_number, inspection_date, time, inspection_conducted_by,
/// name_of_rink, street, city, state, zip, contact, telephone_number,
/// fax_number, number_of_resurfacing_prior, number_of_resurfacing_per_day,
/// monday … sunday, supply, supply_capacity, exhaust, exhaust_capacity,
/// square_feet, celing_height,
/// outSide20minDate / Time / CarbonMonoxide / NitrogenDioxide /
///   AirSampleDevice / Remarks (… 40min, 60min, immediately20min …),
/// re_inspection_date, final_comment, inspector_name, inspector_sign_date,
/// inspector_sign, person_incharge_name, person_incharge_sign_date,
/// person_incharge_sign
class IceRinkInspectionRequest {
  final Map<String, dynamic> body;
  const IceRinkInspectionRequest(this.body);

  factory IceRinkInspectionRequest.fromInspection(
    IceRinkInspectionModel i, {
    required int inspectorId,
    required String inspectorSignBase64,
    required String personInChargeSignBase64,
  }) {
    String t(String v) => v.trim();
    return IceRinkInspectionRequest({
      'permit_id': i.permitId ?? 0,
      'permit_number': i.permitNumber,
      'inspection_date': iceRinkApiDate(i.inspectionDate),
      'time': i.inspectionTime,
      'inspection_conducted_by': inspectorId,
      'name_of_rink': t(i.nameOfRink),
      'street': t(i.street),
      'city': t(i.city),
      'state': t(i.state),
      'zip': t(i.zip),
      'contact': t(i.contact),
      'telephone_number': t(i.telephoneNumber),
      'fax_number': t(i.faxNumber),
      'number_of_resurfacing_prior': t(i.resurfacingPrior),
      'number_of_resurfacing_per_day': t(i.resurfacingPerDay),
      // unchecked day → ""
      for (final d in IceRinkWeekday.all) d.key: t(i.weekdays[d.key] ?? ''),
      'supply': i.supply,
      'supply_capacity': t(i.supplyCapacity),
      'exhaust': i.exhaust,
      'exhaust_capacity': t(i.exhaustCapacity),
      'square_feet': t(i.squareFeet),
      'celing_height': t(i.ceilingHeight), // (sic) API key
      for (final a in IceRinkAirTest.all) ...{
        '${a.key}Date': iceRinkApiDate(i.sampleOf(a.key).date),
        '${a.key}Time': i.sampleOf(a.key).time,
        '${a.key}CarbonMonoxide': t(i.sampleOf(a.key).carbonMonoxide),
        '${a.key}NitrogenDioxide': t(i.sampleOf(a.key).nitrogenDioxide),
        '${a.key}AirSampleDevice': t(i.sampleOf(a.key).airSampleDevice),
        '${a.key}Remarks': t(i.sampleOf(a.key).remarks),
      },
      're_inspection_date': iceRinkApiDate(i.reinspectionDate),
      'final_comment': t(i.finalComment),
      'inspector_name': i.inspector,
      'inspector_sign_date': iceRinkApiDate(
          i.inspectorSignDate.isNotEmpty ? i.inspectorSignDate : i.inspectionDate),
      'inspector_sign': inspectorSignBase64,
      'person_incharge_name': t(i.personInChargeName),
      'person_incharge_sign_date': iceRinkApiDate(i.personInChargeSignDate),
      'person_incharge_sign': personInChargeSignBase64,
    });
  }

  Map<String, dynamic> toJson() => body;
}

/// One POST /ice-rink/inspection-item request (multipart/form-data),
/// sent once per answered item:
///
///   inspection_id  integer (required) inspectionID from /ice-rink/inspection
///   item_id        integer (required) id from /ice-rink/items-list
///   section_id     integer  the item's section
///   looping_id     integer  always 1 (like the web form)
///   status         string   Y / X for y_n items; the typed text otherwise
///   comment        string
///   image, image1, image2, image3   optional photo files
class IceRinkInspectionItemRequest {
  static const List<String> imageKeys = ['image', 'image1', 'image2', 'image3'];

  final int inspectionId;
  final int itemId;
  final int sectionId;
  final int loopingId;
  final String status;
  final String comment;

  /// One entry per photo slot (image … image3); null = no photo.
  /// JPEG bytes, already compressed.
  final List<Uint8List?> images;

  const IceRinkInspectionItemRequest({
    required this.inspectionId,
    required this.itemId,
    required this.sectionId,
    this.loopingId = IceRinkAnswerModel.apiLoopingId,
    this.status = '',
    this.comment = '',
    this.images = const [],
  });

  factory IceRinkInspectionItemRequest.fromAnswer(
    IceRinkAnswerModel a,
    int serverInspectionId, {
    required List<Uint8List?> images,
  }) =>
      IceRinkInspectionItemRequest(
        inspectionId: serverInspectionId,
        itemId: a.itemId,
        sectionId: a.sectionId,
        status: (a.status ?? '').trim(),
        comment: a.comment.trim(),
        images: images,
      );

  /// Text fields of the form (section_id left out when unknown, so the
  /// server uses the item's own section).
  Map<String, String> get fields => {
        'inspection_id': '$inspectionId',
        'item_id': '$itemId',
        if (sectionId > 0) 'section_id': '$sectionId',
        'looping_id': '$loopingId',
        'status': status,
        'comment': comment,
      };

  /// imageKeys[i] → bytes, only for the slots that have a photo.
  Map<String, Uint8List> get files => {
        for (var i = 0; i < imageKeys.length && i < images.length; i++)
          if (images[i] != null && images[i]!.isNotEmpty)
            imageKeys[i]: images[i]!,
      };

  /// For the debug log (no image bytes).
  Map<String, dynamic> toLog() => {
        ...fields,
        for (final e in files.entries) e.key: '<jpeg ${e.value.length} bytes>',
      };
}

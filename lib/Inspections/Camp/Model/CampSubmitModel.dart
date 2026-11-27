import 'package:quincy/Inspections/Camp/Model/CampAnswerModel.dart';

// ---------------------------------------------------------------------------
// Request / response bodies for the Camp submit APIs.
//
//   1. POST /camp/inspection       → creates the inspection, returns its id
//   2. POST /camp/inspection-item  → JSON ARRAY of answered items (+ photos)
// ---------------------------------------------------------------------------

/// Body of POST /camp/inspection
class CampInspectionRequest {
  final int campPermitId;
  final String permitNumber;
  final String estName;
  final String address;
  final String owner;
  final String offSeasonAddress;
  final String campDirector;
  final String phone;
  final String typeOfCamp;
  final String waterSource;
  final int? camperCapacity;
  final String inspectionDateTime; // m-d-Y (MM-dd-yyyy)
  final int? inspectorId;
  final String signature; // base64 PNG
  final int scheduleId; // 0 = not from a schedule

  const CampInspectionRequest({
    required this.campPermitId,
    required this.permitNumber,
    required this.estName,
    required this.address,
    required this.owner,
    required this.offSeasonAddress,
    required this.campDirector,
    required this.phone,
    required this.typeOfCamp,
    required this.waterSource,
    required this.camperCapacity,
    required this.inspectionDateTime,
    required this.inspectorId,
    required this.signature,
    required this.scheduleId,
  });

  Map<String, dynamic> toJson() => {
        'camp_permit_id': campPermitId,
        'permit_number': permitNumber,
        'est_name': estName,
        'address': address,
        'owner': owner,
        'off_season_address': offSeasonAddress,
        'camp_director': campDirector,
        'phone': phone,
        'type_of_camp': typeOfCamp,
        'water_source': waterSource,
        'camper_capacity': camperCapacity,
        'inspection_date_time': inspectionDateTime,
        'inspector_id': inspectorId,
        'signature': signature,
        'schedule_id': scheduleId,
      };
}

/// Response of POST /camp/inspection
/// {"status": true, "inspectionID": 150, "permit_id": 101}
class CampInspectionResponse {
  final bool status;
  final int? inspectionId;
  final int? permitId;
  final String? message;

  const CampInspectionResponse({
    required this.status,
    this.inspectionId,
    this.permitId,
    this.message,
  });

  static int? _int(Object? v) =>
      v is int ? v : (v is num ? v.toInt() : int.tryParse('${v ?? ''}'));

  factory CampInspectionResponse.fromJson(Map<String, dynamic> j) =>
      CampInspectionResponse(
        status:
            j['status'] == true || j['status'] == 1 || j['status'] == 'true',
        // "inspectionID" is the documented key; the others are fallbacks
        inspectionId: _int(j['inspectionID'] ?? j['inspection_id'] ?? j['id']),
        permitId: _int(j['permit_id']),
        message: j['message']?.toString(),
      );

  bool get hasId => (inspectionId ?? 0) > 0;
}

/// One row of POST /camp/inspection-item (the body is a list of these)
class CampInspectionItemRequest {
  /// Photo keys, one per slot
  static const List<String> imageKeys = ['image', 'image1', 'image2', 'image3'];

  /// DB value → "status" sent to the API ("X/Y/NA").
  /// ⚠️ Assumed Y = Yes, X = No (violation), NA = N/A – swap if needed.
  static const Map<String, String> answerForApi = {
    CampAnswerModel.yes: 'Y',
    CampAnswerModel.no: 'X',
    CampAnswerModel.na: 'NA',
  };

  final int inspectionId;
  final int itemId;
  final String answer;
  final String comment;

  /// Base64 JPEGs, one per slot ('' = empty slot)
  final List<String> images;

  const CampInspectionItemRequest({
    required this.inspectionId,
    required this.itemId,
    required this.answer,
    required this.comment,
    required this.images,
  });

  factory CampInspectionItemRequest.fromAnswer(
    CampAnswerModel a,
    int serverInspectionId, {
    required List<String> imagesBase64,
  }) =>
      CampInspectionItemRequest(
        inspectionId: serverInspectionId,
        itemId: a.itemId,
        answer: answerForApi[a.result] ?? '',
        comment: a.comment.trim(),
        images: imagesBase64,
      );

  /// Untouched items are not sent.
  bool get hasData =>
      answer.isNotEmpty ||
      comment.isNotEmpty ||
      images.any((i) => i.isNotEmpty);

  Map<String, dynamic> toJson() => {
        'inspection_id': inspectionId,
        'item_id': itemId,
        'status': answer,
        'comment': comment,
        for (var i = 0; i < imageKeys.length; i++)
          imageKeys[i]: i < images.length ? images[i] : '',
      };
}

/// Result of a Camp API call: either success (with optional [data])
/// or failure (with a message that can be shown to the user).
class CampApiResult<T> {
  final bool isSuccess;
  final T? data;
  final String? error;

  /// Success. [data] is optional (e.g. CampApiResult<void>.success()).
  const CampApiResult.success([this.data])
      : isSuccess = true,
        error = null;

  /// Failure. The message is required, so a failure never looks like
  /// a success.
  const CampApiResult.failure(String this.error)
      : isSuccess = false,
        data = null;

  bool get isFailure => !isSuccess;

  /// Error text that is never null (for SnackBars).
  String get errorMessage => error ?? 'Something went wrong.';

  @override
  String toString() => isSuccess
      ? 'CampApiResult.success($data)'
      : 'CampApiResult.failure($error)';
}
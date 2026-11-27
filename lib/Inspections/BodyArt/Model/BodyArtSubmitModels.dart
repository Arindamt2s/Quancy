/// Request / response models of the Body Art submit APIs.

/// POST /body-art/inspection
class BodyArtInspectionRequest {
  final int scheduleId; // no schedules for Body Art → 0
  final int bodyArtPermitId;
  final String permitNumber;
  final int? inspectionPurposeId;
  final String inspectionDate; // MM-dd-yyyy
  final String operatorSignDate; // MM-dd-yyyy
  final String quincyHealthDeptSignDate; // MM-dd-yyyy
  final int? inspectorId;
  final String operatorSign; // base64 PNG
  final String quincyHealthDeptSign; // base64 PNG

  const BodyArtInspectionRequest({
    this.scheduleId = 0,
    required this.bodyArtPermitId,
    required this.permitNumber,
    required this.inspectionPurposeId,
    required this.inspectionDate,
    required this.operatorSignDate,
    required this.quincyHealthDeptSignDate,
    required this.inspectorId,
    required this.operatorSign,
    required this.quincyHealthDeptSign,
  });

  Map<String, dynamic> toJson() => {
        'schedule_id': scheduleId,
        'body_art_permit_id': bodyArtPermitId,
        'permit_number': permitNumber,
        'inspection_purpose_id': inspectionPurposeId,
        'inspection_date': inspectionDate,
        'operator_sign_date': operatorSignDate,
        'quincy_health_dept_sign_date': quincyHealthDeptSignDate,
        'inspector_id': inspectorId,
        'operator_sign': operatorSign,
        'quincy_health_dept_sign': quincyHealthDeptSign,
      };
}

/// Response of POST /body-art/inspection:
/// { "status": true, "inspectionID": 101, "permit_id": 12 }
///
/// "inspectionID" is the id sent as "inspection_id" to
/// /body-art/inspection-item. Other spellings are still accepted as a
/// fallback in case the server changes the key.
class BodyArtInspectionResponse {
  final bool status;
  final String? message;
  final int? inspectionId;
  final int? permitId;

  const BodyArtInspectionResponse({
    required this.status,
    this.message,
    this.inspectionId,
    this.permitId,
  });

  static int? _id(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is Map) {
      return _id(v['inspectionID']) ??
          _id(v['inspection_id']) ??
          _id(v['id']);
    }
    return int.tryParse(v.toString());
  }

  factory BodyArtInspectionResponse.fromJson(Map<String, dynamic> j) {
    final s = j['status'];
    return BodyArtInspectionResponse(
      status: s == true || s == 1 || '$s'.toLowerCase() == 'true' ||
          '$s'.toLowerCase() == 'success',
      message: j['message']?.toString(),
      inspectionId: _id(j['inspectionID']) ?? // ← actual API key
          _id(j['inspection_id']) ??
          _id(j['inspectionId']) ??
          _id(j['data']) ??
          _id(j['inspection']) ??
          _id(j['id']),
      permitId: _id(j['permit_id']),
    );
  }
}

/// One entry of the POST /body-art/inspection-item array.
class BodyArtInspectionItemRequest {
  static const imageKeys = ['image', 'image1', 'image2', 'image3'];

  final int inspectionId;
  final int itemId;
  final String status; // 'Y' / 'N' / ''
  final String comment;
  final List<String> images; // base64, '' = empty slot

  const BodyArtInspectionItemRequest({
    required this.inspectionId,
    required this.itemId,
    required this.status,
    required this.comment,
    required this.images,
  });

  bool get hasData =>
      status.isNotEmpty ||
      comment.trim().isNotEmpty ||
      images.any((i) => i.isNotEmpty);

  Map<String, dynamic> toJson() => {
        'inspection_id': inspectionId,
        'item_id': itemId,
        'status': status,
        'comment': comment,
        for (var i = 0; i < imageKeys.length; i++)
          imageKeys[i]: i < images.length ? images[i] : '',
      };
}

/// Response of POST /body-art/inspection-item:
/// { "status": true, "Id": 11 }
class BodyArtInspectionItemResponse {
  final bool status;
  final int? id;
  final String? message;

  const BodyArtInspectionItemResponse({
    required this.status,
    this.id,
    this.message,
  });

  static int? _int(dynamic v) =>
      v is int ? v : int.tryParse('${v ?? ''}');

  factory BodyArtInspectionItemResponse.fromJson(Map<String, dynamic> j) {
    final s = j['status'];
    return BodyArtInspectionItemResponse(
      status: s == true || s == 1 || '$s'.toLowerCase() == 'true',
      id: _int(j['Id']) ?? _int(j['id']) ?? _int(j['ID']), // API sends "Id"
      message: j['message']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'status': status,
        'Id': id,
        if (message != null) 'message': message,
      };
}

/// Common result of every Body Art API call.
///
///   BodyArtApiResult<BodyArtInspectionResponse>      → /body-art/inspection
///   BodyArtApiResult<BodyArtInspectionItemResponse>  → /body-art/inspection-item
///
/// Success is an explicit flag (not "error == null"), so a failure created
/// without a message is still a failure.
class BodyArtApiResult<T> {
  final T? data;
  final String? error;
  final bool isSuccess;

  const BodyArtApiResult.success(this.data)
      : error = null,
        isSuccess = true;

  const BodyArtApiResult.failure(this.error)
      : data = null,
        isSuccess = false;

  /// Text to show the user (never empty for a failure).
  String get message =>
      isSuccess ? '' : ((error ?? '').trim().isEmpty ? 'Request failed.' : error!);
}
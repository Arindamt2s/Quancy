/// POST /body-art/inspection – Body Art **Building** request body.
///
/// {
///   "schedule_id": 42,
///   "body_art_permit_id": 12,
///   "permit_number": "BA-0012",
///   "inspection_purpose_id": 1,
///   "inspection_date": "11-12-2026",
///   "operator_sign_date": "11-12-2026",
///   "quincy_health_dept_sign_date": "11-12-2026",
///   "inspector_id": 7,
///   "operator_sign": "/9j/4AAQSkZJRg==",
///   "quincy_health_dept_sign": "/9j/4AAQSkZJRg==",
///   "document": "JVBERi0xLjQK"
/// }
///
/// The response and the /body-art/inspection-item array use the shared
/// Body Art models (BodyArtInspectionResponse / BodyArtInspectionItemRequest):
/// [ { "inspection_id", "item_id", "status", "comment",
///     "image", "image1", "image2", "image3" } ]
class BuildingBodyArtInspectionRequest {
  final int scheduleId; // 0 = not started from a schedule
  final int bodyArtPermitId;
  final String permitNumber;
  final int? inspectionPurposeId;
  final String inspectionDate; // MM-dd-yyyy
  final String operatorSignDate; // MM-dd-yyyy
  final String quincyHealthDeptSignDate; // MM-dd-yyyy
  final int? inspectorId;
  final String operatorSign; // base64
  final String quincyHealthDeptSign; // base64
  final String document; // base64 of the browsed file, '' = none

  const BuildingBodyArtInspectionRequest({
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
    this.document = '',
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
        'document': document,
      };
}

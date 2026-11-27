import 'package:quincy/Inspections/Pool/Model/PoolInspectionAnswerModel.dart';

/// Body of POST /pool/inspection
class PoolInspectionRequest {
  final int poolPermitId;
  final int inspectorId;
  final String inspectionDate; // mm-dd-yyyy
  final String permitNumber;
  final int? batherLoad;
  final String lifeGuards;
  final String operatorName;
  final String quincyHealthDepartment; // inspector name
  final String finalComment;
  final String operatorSign; // base64
  final String quincyHealthDeptSign; // base64
  final int scheduleId;

  const PoolInspectionRequest({
    required this.poolPermitId,
    required this.inspectorId,
    required this.inspectionDate,
    required this.permitNumber,
    required this.batherLoad,
    required this.lifeGuards,
    required this.operatorName,
    required this.quincyHealthDepartment,
    required this.finalComment,
    required this.operatorSign,
    required this.quincyHealthDeptSign,
    required this.scheduleId,
  });

  Map<String, dynamic> toJson() => {
        'pool_permit_id': poolPermitId,
        'inspector_id': inspectorId,
        'inspection_date': inspectionDate,
        'permit_number': permitNumber,
        'bather_load': batherLoad,
        'life_guards': lifeGuards,
        'operator_name': operatorName,
        'quincy_health_department': quincyHealthDepartment,
        'final_comment': finalComment,
        'operator_sign': operatorSign,
        'quincy_health_dept_sign': quincyHealthDeptSign,
        'schedule_id': scheduleId,
      };
}

/// One element of the array sent to POST /pool/inspection-details
class PoolInspectionItemRequest {
  static const List<String> imageKeys = ['image', 'image1', 'image2', 'image3'];

  final int inspectionId;
  final int itemId;

  /// 'Y' (tick), 'X' (cross) or '' (not answered).
  final String status;
  final String comment;
  final List<String> imagesBase64;

  const PoolInspectionItemRequest({
    required this.inspectionId,
    required this.itemId,
    this.status = '',
    this.comment = '',
    this.imagesBase64 = const [],
  });

  /// Poolside readings have no field of their own in this API,
  /// so a reading is sent as the comment of its child item.
  factory PoolInspectionItemRequest.fromAnswer(
    PoolInspectionAnswerModel a,
    int inspectionId, {
    required List<String> imagesBase64,
  }) {
    final String status;
    if (a.result == PoolInspectionAnswerModel.resultYes) {
      status = 'Y';
    } else if (a.result == PoolInspectionAnswerModel.resultNo) {
      status = 'X';
    } else {
      status = '';
    }
    final comment = a.comment.trim();
    return PoolInspectionItemRequest(
      inspectionId: inspectionId,
      itemId: a.itemId,
      status: status,
      comment: comment.isNotEmpty ? comment : a.reading.trim(),
      imagesBase64: imagesBase64,
    );
  }

  bool get hasData =>
      status.isNotEmpty ||
      comment.isNotEmpty ||
      imagesBase64.any((e) => e.isNotEmpty);

  Map<String, dynamic> toJson() => {
        'inspection_id': inspectionId,
        'item_id': itemId,
        'status': status,
        'comment': comment,
        for (var i = 0; i < imageKeys.length; i++)
          imageKeys[i]: i < imagesBase64.length ? imagesBase64[i] : '',
      };
}

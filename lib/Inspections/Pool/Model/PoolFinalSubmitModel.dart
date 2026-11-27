/// Final Submit tab: one row of the PoolInspectionFinal table.
class PoolFinalSubmitModel {
  final String inspectionId;
  final String? operatorSignature; // file path
  final String operatorName;
  final String? inspectorSignature; // file path
  final String inspectorName;
  final String finalComment;

  const PoolFinalSubmitModel({
    required this.inspectionId,
    this.operatorSignature,
    this.operatorName = '',
    this.inspectorSignature,
    this.inspectorName = '',
    this.finalComment = '',
  });

  PoolFinalSubmitModel withSignatures({String? operatorPath, String? inspectorPath}) =>
      PoolFinalSubmitModel(
        inspectionId: inspectionId,
        operatorSignature: operatorPath,
        operatorName: operatorName,
        inspectorSignature: inspectorPath,
        inspectorName: inspectorName,
        finalComment: finalComment,
      );

  Map<String, dynamic> toMap() => {
        'inspection_id': inspectionId,
        'operator_signature': operatorSignature,
        'operator_name': operatorName,
        'inspector_signature': inspectorSignature,
        'inspector_name': inspectorName,
        'final_comment': finalComment,
      };

  factory PoolFinalSubmitModel.fromMap(Map<String, dynamic> m) =>
      PoolFinalSubmitModel(
        inspectionId: m['inspection_id']?.toString() ?? '',
        operatorSignature: m['operator_signature']?.toString(),
        operatorName: m['operator_name']?.toString() ?? '',
        inspectorSignature: m['inspector_signature']?.toString(),
        inspectorName: m['inspector_name']?.toString() ?? '',
        finalComment: m['final_comment']?.toString() ?? '',
      );
}

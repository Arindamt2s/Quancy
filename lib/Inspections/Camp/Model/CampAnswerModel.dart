/// One item answer of a Camp inspection (CampInspectionAnswer table).
/// photo_1..photo_4 hold file paths RELATIVE to the camp files folder.
class CampAnswerModel {
  static const int photoSlots = 4;

  /// Values saved in the DB (the API value is mapped in CampSubmitModel).
  static const String yes = 'YES';
  static const String no = 'NO';
  static const String na = 'NA';

  final String inspectionId;
  final int itemId;

  /// YES / NO / NA, or null when nothing is selected
  final String? result;
  final String comment;
  final List<String?> photos;

  CampAnswerModel({
    required this.inspectionId,
    required this.itemId,
    this.result,
    this.comment = '',
    List<String?>? photos,
  }) : photos = photos ?? List<String?>.filled(photoSlots, null);

  /// Nothing selected, no comment, no photos → the row is deleted.
  bool get isEmpty =>
      (result == null || result!.isEmpty) &&
      comment.trim().isEmpty &&
      photos.every((p) => p == null || p.isEmpty);

  factory CampAnswerModel.fromMap(Map<String, Object?> m) {
    String? photo(String k) {
      final v = m[k]?.toString();
      return (v == null || v.isEmpty) ? null : v;
    }

    final r = m['result']?.toString();
    return CampAnswerModel(
      inspectionId: m['inspection_id']?.toString() ?? '',
      itemId: (m['item_id'] as num?)?.toInt() ?? 0,
      result: (r == null || r.isEmpty) ? null : r,
      comment: m['comment']?.toString() ?? '',
      photos: [
        photo('photo_1'),
        photo('photo_2'),
        photo('photo_3'),
        photo('photo_4'),
      ],
    );
  }

  Map<String, Object?> toMap() => {
        'inspection_id': inspectionId,
        'item_id': itemId,
        'result': result,
        'comment': comment,
        for (var i = 0; i < photoSlots; i++)
          'photo_${i + 1}': i < photos.length ? photos[i] : null,
      };
}

/// Final Submit tab: only the signature (CampInspectionFinal table).
class CampFinalModel {
  final String inspectionId;

  /// Signature PNG, path RELATIVE to the camp files folder
  final String? signature;

  const CampFinalModel({required this.inspectionId, this.signature});

  factory CampFinalModel.fromMap(Map<String, Object?> m) {
    final s = m['signature']?.toString();
    return CampFinalModel(
      inspectionId: m['inspection_id']?.toString() ?? '',
      signature: (s == null || s.isEmpty) ? null : s,
    );
  }

  Map<String, Object?> toMap() => {
        'inspection_id': inspectionId,
        'signature': signature,
      };
}

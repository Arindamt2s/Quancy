/// One row of the PoolInspectionAnswer table.
///
/// Questions use [result], [comment] and [photos].
/// Poolside readings (child items) use [reading] only.
class PoolInspectionAnswerModel {
  static const int photoSlots = 4;
  static const String resultYes = 'YES'; // tick
  static const String resultNo = 'NO'; // cross

  final String inspectionId;
  final int itemId;
  final String? result;
  final String comment;
  final String reading;
  final List<String?> photos;

  const PoolInspectionAnswerModel({
    required this.inspectionId,
    required this.itemId,
    this.result,
    this.comment = '',
    this.reading = '',
    this.photos = const [null, null, null, null],
  });

  bool get isEmpty =>
      result == null &&
      comment.trim().isEmpty &&
      reading.trim().isEmpty &&
      photos.every((p) => p == null || p.isEmpty);

  PoolInspectionAnswerModel withPhotos(List<String?> list) =>
      PoolInspectionAnswerModel(
        inspectionId: inspectionId,
        itemId: itemId,
        result: result,
        comment: comment,
        reading: reading,
        photos: list,
      );

  Map<String, dynamic> toMap() => {
        'inspection_id': inspectionId,
        'item_id': itemId,
        'result': result,
        'comment': comment,
        'reading': reading,
        for (var i = 0; i < photoSlots; i++)
          'photo_${i + 1}': i < photos.length ? photos[i] : null,
      };

  factory PoolInspectionAnswerModel.fromMap(Map<String, dynamic> m) {
    String? text(String k) {
      final v = m[k]?.toString();
      return (v == null || v.isEmpty) ? null : v;
    }

    return PoolInspectionAnswerModel(
      inspectionId: m['inspection_id']?.toString() ?? '',
      itemId: m['item_id'] is int
          ? m['item_id'] as int
          : int.tryParse('${m['item_id']}') ?? 0,
      result: text('result'),
      comment: m['comment']?.toString() ?? '',
      reading: m['reading']?.toString() ?? '',
      photos: [for (var i = 1; i <= photoSlots; i++) text('photo_$i')],
    );
  }
}

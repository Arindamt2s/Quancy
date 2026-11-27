/// What the inspector entered for one item
/// (one row of the body_art_inspection_answers table).
///
/// * [status]  : 'Y' / 'N' (YES / NO buttons) or null
/// * [comment] : comment, or the answer itself for "text" items
/// * [photos]  : file paths, one per slot → image, image1, image2, image3
class BodyArtAnswerModel {
  static const photoSlots = 4;

  final String inspectionId;
  final int itemId;
  String? status;
  String comment;
  final List<String?> photos;

  BodyArtAnswerModel({
    required this.inspectionId,
    required this.itemId,
    this.status,
    this.comment = '',
    List<String?>? photos,
  }) : photos = List<String?>.generate(
          photoSlots,
          (i) => (photos != null && i < photos.length) ? photos[i] : null,
        );

  bool get hasData =>
      (status ?? '').isNotEmpty ||
      comment.trim().isNotEmpty ||
      photos.any((p) => p != null && p.isNotEmpty);

  /// Nothing entered → DBManager deletes the row.
  bool get isEmpty => !hasData;

  BodyArtAnswerModel copy() => BodyArtAnswerModel(
        inspectionId: inspectionId,
        itemId: itemId,
        status: status,
        comment: comment,
        photos: List<String?>.from(photos),
      );

  Map<String, Object?> toDb() => {
        'inspection_id': inspectionId,
        'item_id': itemId,
        'status': status,
        'comment': comment,
        'image': photos[0],
        'image1': photos[1],
        'image2': photos[2],
        'image3': photos[3],
      };

  static String? _p(Object? v) {
    final t = v?.toString().trim() ?? '';
    return t.isEmpty ? null : t;
  }

  factory BodyArtAnswerModel.fromDb(Map<String, Object?> r) =>
      BodyArtAnswerModel(
        inspectionId: '${r['inspection_id']}',
        itemId: r['item_id'] is int
            ? r['item_id'] as int
            : int.tryParse('${r['item_id']}') ?? 0,
        status: _p(r['status']),
        comment: r['comment']?.toString() ?? '',
        photos: [_p(r['image']), _p(r['image1']), _p(r['image2']), _p(r['image3'])],
      );
}

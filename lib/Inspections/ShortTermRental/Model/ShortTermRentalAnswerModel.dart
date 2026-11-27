/// One row of the ShortTermRentalInspectionAnswer table: the answer of one item in
/// one copy (looping_id) of a section.
///
/// [photos] hold paths RELATIVE to DBManager.instance.shortTermRentalInspectionFileBaseDir()
/// ("<inspection_id>/<file>.jpg"), so they survive app-container moves.
class ShortTermRentalAnswerModel {
  static const int photoSlots = 4;
  static const String yes = 'Y'; // tick
  static const String no = 'X'; // cross (violation)

  final String inspectionId;
  final int sectionId;
  final int loopingId;
  final int itemId;

  /// 'Y', 'X' or null.
  final String? status;
  final String comment;
  final List<String?> photos;

  /// true once this answer reached POST /short-term-rental/inspection-item, so a retry
  /// after a partly failed upload does not send it twice.
  final bool uploaded;

  const ShortTermRentalAnswerModel({
    required this.inspectionId,
    required this.sectionId,
    required this.loopingId,
    required this.itemId,
    this.status,
    this.comment = '',
    this.photos = const [null, null, null, null],
    this.uploaded = false,
  });

  /// Key used by the view model: one answer per item per section copy.
  static String keyOf(int itemId, int loopingId) => '$itemId#$loopingId';
  String get key => keyOf(itemId, loopingId);

  bool get isEmpty =>
      status == null &&
      comment.trim().isEmpty &&
      photos.every((p) => p == null || p.isEmpty);

  Map<String, dynamic> toDb() => {
        'inspection_id': inspectionId,
        'section_id': sectionId,
        'looping_id': loopingId,
        'item_id': itemId,
        'status': status,
        'comment': comment,
        for (var i = 0; i < photoSlots; i++)
          'photo_${i + 1}': i < photos.length ? photos[i] : null,
        'uploaded': uploaded ? 1 : 0,
      };

  factory ShortTermRentalAnswerModel.fromDb(Map<String, dynamic> m) {
    String? text(String k) {
      final v = m[k]?.toString();
      return (v == null || v.isEmpty) ? null : v;
    }

    int intOf(String k, int fallback) =>
        m[k] is int ? m[k] as int : int.tryParse('${m[k]}') ?? fallback;

    return ShortTermRentalAnswerModel(
      inspectionId: m['inspection_id']?.toString() ?? '',
      sectionId: intOf('section_id', 0),
      loopingId: intOf('looping_id', 1),
      itemId: intOf('item_id', 0),
      status: text('status'),
      comment: m['comment']?.toString() ?? '',
      photos: [for (var i = 1; i <= photoSlots; i++) text('photo_$i')],
      uploaded: intOf('uploaded', 0) == 1,
    );
  }
}

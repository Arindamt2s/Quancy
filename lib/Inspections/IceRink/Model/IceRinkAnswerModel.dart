/// One row of the IceRinkInspectionAnswer table: the answer of one item.
///
/// For y_n items [status] is 'Y' / 'X'; for the other items it holds the
/// text the inspector typed (sent as "status", like the web form).
///
/// [photos] hold paths RELATIVE to DBManager.instance.iceRinkInspectionFileBaseDir()
/// ("<inspection_id>/<file>.jpg"), so they survive app-container moves.
class IceRinkAnswerModel {
  static const int photoSlots = 4;
  static const String yes = 'Y'; // tick
  static const String no = 'X'; // cross (violation)

  /// The web form always uses looping_id 1.
  static const int apiLoopingId = 1;

  final String inspectionId;
  final int itemId;
  final int sectionId;

  /// 'Y' / 'X' (y_n items), the typed text (other items) or null.
  final String? status;
  final String comment;
  final List<String?> photos;

  /// true once this answer reached POST /ice-rink/inspection-item, so a
  /// retry after a partly failed upload does not send it twice.
  final bool uploaded;

  const IceRinkAnswerModel({
    required this.inspectionId,
    required this.itemId,
    this.sectionId = 0,
    this.status,
    this.comment = '',
    this.photos = const [null, null, null, null],
    this.uploaded = false,
  });

  bool get isEmpty =>
      (status == null || status!.trim().isEmpty) &&
      comment.trim().isEmpty &&
      photos.every((p) => p == null || p.isEmpty);

  Map<String, dynamic> toDb() => {
        'inspection_id': inspectionId,
        'item_id': itemId,
        'section_id': sectionId,
        'status': status,
        'comment': comment,
        for (var i = 0; i < photoSlots; i++)
          'photo_${i + 1}': i < photos.length ? photos[i] : null,
        'uploaded': uploaded ? 1 : 0,
      };

  factory IceRinkAnswerModel.fromDb(Map<String, dynamic> m) {
    String? text(String k) {
      final v = m[k]?.toString();
      return (v == null || v.isEmpty) ? null : v;
    }

    int intOf(String k, int fallback) =>
        m[k] is int ? m[k] as int : int.tryParse('${m[k]}') ?? fallback;

    return IceRinkAnswerModel(
      inspectionId: m['inspection_id']?.toString() ?? '',
      itemId: intOf('item_id', 0),
      sectionId: intOf('section_id', 0),
      status: text('status'),
      comment: m['comment']?.toString() ?? '',
      photos: [for (var i = 1; i <= photoSlots; i++) text('photo_$i')],
      uploaded: intOf('uploaded', 0) == 1,
    );
  }
}

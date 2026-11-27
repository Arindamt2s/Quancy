/// One row of /body-art/items-list → "items".
///
/// answer_type decides what the Inspection Items tab shows:
/// * text        → comment box only        (e.g. names of practitioners)
/// * yes_no      → YES / NO buttons
/// * text_yes_no → YES / NO buttons + comment box
class BodyArtItemModel {
  static const typeText = 'text';
  static const typeYesNo = 'yes_no';
  static const typeTextYesNo = 'text_yes_no';

  final int id;
  final String? code;
  final String name;
  final int status;
  final String answerType;
  final int sortOrder;

  const BodyArtItemModel({
    required this.id,
    required this.name,
    required this.answerType,
    this.code,
    this.status = 1,
    this.sortOrder = 0,
  });

  /// Shows YES / NO buttons.
  bool get hasYesNo => answerType == typeYesNo || answerType == typeTextYesNo;

  /// Shows a comment / text box.
  bool get hasText => answerType == typeText || answerType == typeTextYesNo;

  bool get isActive => status == 1;

  static int _i(dynamic v, [int def = 0]) =>
      v is int ? v : int.tryParse(v?.toString() ?? '') ?? def;

  factory BodyArtItemModel.fromJson(Map<String, dynamic> j, {int sort = 0}) {
    final type = (j['answer_type'] ?? typeYesNo).toString().trim().toLowerCase();
    return BodyArtItemModel(
      id: _i(j['id']),
      code: j['code']?.toString(),
      // The API sends names with extra spaces (" Any violations observed?")
      name: (j['name'] ?? '').toString().replaceAll(RegExp(r'\s+'), ' ').trim(),
      status: _i(j['status'], 1),
      answerType: type.isEmpty ? typeYesNo : type,
      sortOrder: _i(j['sort_order'], sort),
    );
  }

  Map<String, Object?> toDb() => {
        'id': id,
        'code': code,
        'name': name,
        'status': status,
        'answer_type': answerType,
        'sort_order': sortOrder,
      };

  factory BodyArtItemModel.fromDb(Map<String, Object?> row) =>
      BodyArtItemModel.fromJson(Map<String, dynamic>.from(row));
}

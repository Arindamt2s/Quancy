/// GET /ice-rink/sections-list → { "status": true, "sections": [ ... ] }
/// GET /ice-rink/items-list    → { "status": true, "items": [ ... ] }
///
/// Items belong to a section (section_id). answer_type "y_n" = Yes / No
/// buttons; anything else ("") = the inspector types the answer.

int? _int(dynamic v) => v is int ? v : int.tryParse('${v ?? ''}');

String? _text(dynamic v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}

/// "Active", "active", 1, "1", "" → active.
bool _isActive(dynamic status, dynamic deletedAt) {
  final s = '${status ?? ''}'.trim().toLowerCase();
  final active = s == 'active' || s == '1' || s.isEmpty;
  return active && (_text(deletedAt) == null);
}

/// The API text can contain HTML entities and double spaces.
String decodeIceRinkText(String s) => s
    .replaceAll('&deg;', '°')
    .replaceAll('&amp;', '&')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&nbsp;', ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

class IceRinkSectionModel {
  final int id;
  final String name;
  final String status;
  final String? deletedAt;

  /// Filled by DBManager.getIceRinkChecklist().
  final List<IceRinkItemModel> items;

  const IceRinkSectionModel({
    required this.id,
    this.name = '',
    this.status = 'Active',
    this.deletedAt,
    this.items = const [],
  });

  bool get isActive => _isActive(status, deletedAt);
  String get displayName => decodeIceRinkText(name);

  factory IceRinkSectionModel.fromJson(Map<String, dynamic> j) =>
      IceRinkSectionModel(
        id: _int(j['id']) ?? 0,
        name: j['name']?.toString() ?? '',
        status: j['status']?.toString() ?? 'Active',
        deletedAt: _text(j['deleted_at']),
      );

  factory IceRinkSectionModel.fromDb(Map<String, dynamic> m) =>
      IceRinkSectionModel.fromJson(m);

  Map<String, dynamic> toDb({required int sortOrder}) => {
        'id': id,
        'name': name,
        'status': status,
        'sort_order': sortOrder,
        'deleted_at': deletedAt,
      };

  IceRinkSectionModel withItems(List<IceRinkItemModel> list) =>
      IceRinkSectionModel(
        id: id,
        name: name,
        status: status,
        deletedAt: deletedAt,
        items: list,
      );
}

class IceRinkItemModel {
  static const String answerYesNo = 'y_n';

  final int id;
  final int sectionId;
  final String name;
  final String answerType; // "y_n" or "" (typed answer)
  final String status; // 1 / "Active"
  final String? deletedAt;

  const IceRinkItemModel({
    required this.id,
    this.sectionId = 0,
    this.name = '',
    this.answerType = answerYesNo,
    this.status = '1',
    this.deletedAt,
  });

  /// Yes / No buttons (status Y / X); otherwise a text answer.
  bool get isYesNo => answerType.trim().toLowerCase() == answerYesNo;

  bool get isActive => _isActive(status, deletedAt);
  String get displayName => decodeIceRinkText(name);

  factory IceRinkItemModel.fromJson(Map<String, dynamic> j) => IceRinkItemModel(
        id: _int(j['id']) ?? 0,
        sectionId: _int(j['section_id'] ?? j['ice_rink_section_id']) ?? 0,
        name: j['name']?.toString() ?? '',
        answerType: j['answer_type']?.toString() ?? '',
        status: '${j['status'] ?? '1'}',
        deletedAt: _text(j['deleted_at']),
      );

  factory IceRinkItemModel.fromDb(Map<String, dynamic> m) =>
      IceRinkItemModel.fromJson(m);

  Map<String, dynamic> toDb({required int sortOrder}) => {
        'id': id,
        'section_id': sectionId,
        'name': name,
        'answer_type': answerType,
        'status': status,
        'sort_order': sortOrder,
        'deleted_at': deletedAt,
      };
}

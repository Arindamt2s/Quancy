/// GET /short-term-rental/sections-list → { "status": true, "sections": [ ... ] }
///
/// [max] is how many copies of the section one inspection may have
/// (BATHROOM 5, KITCHEN 2, SLEEPING ROOM 30, the others 1). Each copy is
/// sent to the API as "looping_id" 1..max.
class ShortTermRentalSectionModel {
  final int id;
  final String name;
  final String notes;
  final int max;
  final int status;
  final String? createdAt;
  final String? updatedAt;
  final String? deletedAt;

  /// Items of this section (filled when read from the database).
  final List<ShortTermRentalItemModel> items;

  const ShortTermRentalSectionModel({
    required this.id,
    required this.name,
    this.notes = '',
    this.max = 1,
    this.status = 1,
    this.createdAt,
    this.updatedAt,
    this.deletedAt,
    this.items = const [],
  });

  static int? _int(dynamic v) => v is int ? v : int.tryParse('${v ?? ''}');

  static String? _text(dynamic v) {
    final s = v?.toString().trim();
    return (s == null || s.isEmpty) ? null : s;
  }

  bool get repeatable => max > 1;

  /// "BATHROOM #2" for repeatable sections, "LIVING ROOM" otherwise.
  String labelFor(int loopingId) => repeatable ? '$name #$loopingId' : name;

  factory ShortTermRentalSectionModel.fromJson(Map<String, dynamic> j) =>
      ShortTermRentalSectionModel(
        id: _int(j['id']) ?? 0,
        name: (j['name']?.toString() ?? '').trim(),
        notes: j['notes']?.toString() ?? '',
        max: (_int(j['max']) ?? 1).clamp(1, 999),
        status: _int(j['status']) ?? 1,
        createdAt: _text(j['created_at']),
        updatedAt: _text(j['updated_at']),
        deletedAt: _text(j['deleted_at']),
      );

  factory ShortTermRentalSectionModel.fromDb(Map<String, dynamic> m) =>
      ShortTermRentalSectionModel.fromJson(m);

  Map<String, dynamic> toDb({required int sortOrder}) => {
        'id': id,
        'name': name,
        'notes': notes,
        'max': max,
        'status': status,
        'sort_order': sortOrder,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
      };

  ShortTermRentalSectionModel withItems(List<ShortTermRentalItemModel> list) =>
      ShortTermRentalSectionModel(
        id: id,
        name: name,
        notes: notes,
        max: max,
        status: status,
        createdAt: createdAt,
        updatedAt: updatedAt,
        deletedAt: deletedAt,
        items: list,
      );
}

/// GET /short-term-rental/items-list → { "status": true, "items": [ ... ] }
class ShortTermRentalItemModel {
  final int id;
  final int sectionId;
  final String code; // regulation, e.g. "110(B)(1)"
  final String name;
  final String notes; // footnote shown under the section ("*A conventional…")
  final int status;

  const ShortTermRentalItemModel({
    required this.id,
    required this.sectionId,
    this.code = '',
    this.name = '',
    this.notes = '',
    this.status = 1,
  });

  /// The API text can contain tabs and double spaces.
  String get displayName => name.replaceAll(RegExp(r'\s+'), ' ').trim();

  static int? _int(dynamic v) => v is int ? v : int.tryParse('${v ?? ''}');

  factory ShortTermRentalItemModel.fromJson(Map<String, dynamic> j) => ShortTermRentalItemModel(
        id: _int(j['id']) ?? 0,
        sectionId: _int(j['section_id']) ?? 0,
        code: (j['code']?.toString() ?? '').trim(),
        name: j['name']?.toString() ?? '',
        notes: (j['notes']?.toString() ?? '').trim(),
        status: _int(j['status']) ?? 1,
      );

  factory ShortTermRentalItemModel.fromDb(Map<String, dynamic> m) =>
      ShortTermRentalItemModel.fromJson(m);

  Map<String, dynamic> toDb({required int sortOrder}) => {
        'id': id,
        'section_id': sectionId,
        'code': code,
        'name': name,
        'notes': notes,
        'status': status,
        'sort_order': sortOrder,
      };
}

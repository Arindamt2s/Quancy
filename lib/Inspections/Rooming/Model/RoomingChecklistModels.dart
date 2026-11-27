/// "Active" / "Inactive" / 1 / 0 / null → 1 or 0 (null = active).
int roomingStatusInt(dynamic v) {
  if (v is int) return v;
  if (v is bool) return v ? 1 : 0;
  final t = '${v ?? ''}'.trim().toLowerCase();
  if (t.isEmpty || t == 'active' || t == '1' || t == 'true') return 1;
  if (t == 'inactive' || t == '0' || t == 'false' || t == 'deleted') return 0;
  return int.tryParse(t) ?? 1;
}

String? _text(dynamic v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}

int? _int(dynamic v) => v is int ? v : int.tryParse('${v ?? ''}');

/// GET /rooming/section-list → { "status": true, "sections": [ ... ] }
///
/// [max] is how many copies of the section one inspection may have
/// (BATHROOM 5, KITCHEN 2, SLEEPING ROOM 30, the others 1). Each copy is
/// sent to the API as "looping_id" 1..max.
class RoomingSectionModel {
  final int id;
  final String name;
  final String notes;
  final int max;
  final int status;
  final String? createdAt;
  final String? updatedAt;
  final String? deletedAt;

  /// Items of this section (filled when read from the database).
  final List<RoomingItemModel> items;

  const RoomingSectionModel({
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

  bool get repeatable => max > 1;

  /// "BATHROOM #2" for repeatable sections, "LIVING ROOM" otherwise.
  String labelFor(int loopingId) => repeatable ? '$name #$loopingId' : name;

  factory RoomingSectionModel.fromJson(Map<String, dynamic> j) =>
      RoomingSectionModel(
        id: _int(j['id']) ?? 0,
        name: (j['name']?.toString() ?? '').trim(),
        notes: j['notes']?.toString() ?? '',
        max: (_int(j['max']) ?? 1).clamp(1, 999),
        status: roomingStatusInt(j['status']),
        createdAt: _text(j['created_at']),
        updatedAt: _text(j['updated_at']),
        deletedAt: _text(j['deleted_at']),
      );

  factory RoomingSectionModel.fromDb(Map<String, dynamic> m) =>
      RoomingSectionModel.fromJson(m);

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

  RoomingSectionModel withItems(List<RoomingItemModel> list) =>
      RoomingSectionModel(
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

/// GET /rooming/items-list → { "status": true, "items": [ ... ] }
/// Each item points to its section with "rooming_section_id".
class RoomingItemModel {
  final int id;
  final int sectionId;
  final String code; // regulation, e.g. "110(B)(1)"
  final String name;
  final String notes; // footnote shown under the section ("*A conventional…")
  final int status;
  final String? deletedAt;

  const RoomingItemModel({
    required this.id,
    required this.sectionId,
    this.code = '',
    this.name = '',
    this.notes = '',
    this.status = 1,
    this.deletedAt,
  });

  /// The API text can contain tabs and double spaces.
  String get displayName => name.replaceAll(RegExp(r'\s+'), ' ').trim();

  factory RoomingItemModel.fromJson(Map<String, dynamic> j) => RoomingItemModel(
        id: _int(j['id']) ?? 0,
        sectionId:
            _int(j['rooming_section_id'] ?? j['section_id'] ?? j['parent_id']) ??
                0,
        code: (j['code']?.toString() ?? '').trim(),
        name: j['name']?.toString() ?? '',
        notes: (j['notes']?.toString() ?? '').trim(),
        status: roomingStatusInt(j['status']),
        deletedAt: _text(j['deleted_at']),
      );

  factory RoomingItemModel.fromDb(Map<String, dynamic> m) =>
      RoomingItemModel.fromJson(m);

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

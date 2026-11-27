/// One question from GET /pool/items-list.
/// [children] are the poolside readings of an item, entered as values.
class PoolItemModel {
  final int id;
  final int? parentId;
  final String code;
  final String name;
  final String? status;
  final String? createdAt;
  final String? updatedAt;
  final String? deletedAt;
  final List<PoolItemModel> children;

  const PoolItemModel({
    required this.id,
    this.parentId,
    this.code = '',
    this.name = '',
    this.status,
    this.createdAt,
    this.updatedAt,
    this.deletedAt,
    this.children = const [],
  });

  /// The API text can contain tabs and double spaces.
  String get displayName => name.replaceAll(RegExp(r'\s+'), ' ').trim();

  static int? _int(dynamic v) => v is int ? v : int.tryParse('${v ?? ''}');

  static String? _text(dynamic v) {
    final s = v?.toString().trim();
    return (s == null || s.isEmpty) ? null : s;
  }

  factory PoolItemModel.fromJson(Map<String, dynamic> j) {
    final kids = j['children'];
    return PoolItemModel(
      id: _int(j['id']) ?? 0,
      parentId: _int(j['parent_id']),
      code: j['code']?.toString() ?? '',
      name: j['name']?.toString() ?? '',
      status: _text(j['status']),
      createdAt: _text(j['created_at']),
      updatedAt: _text(j['updated_at']),
      deletedAt: _text(j['deleted_at']),
      children: kids is List
          ? kids
              .whereType<Map>()
              .map((e) => PoolItemModel.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
    );
  }

  Map<String, dynamic> toDb({required int sortOrder}) => {
        'id': id,
        'parent_id': parentId,
        'code': code,
        'name': name,
        'status': status,
        'sort_order': sortOrder,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
      };

  PoolItemModel withChildren(List<PoolItemModel> list) => PoolItemModel(
        id: id,
        parentId: parentId,
        code: code,
        name: name,
        status: status,
        createdAt: createdAt,
        updatedAt: updatedAt,
        deletedAt: deletedAt,
        children: list,
      );
}

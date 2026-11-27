/// GET /tanning/items-list → { "status": true, "items": [ ... ] }
///
/// Tanning has no sections: the inspection is one flat list of items.
class TanningItemModel {
  final int id;
  final String name;
  final String status; // "Active" / "Inactive"
  final String? createdAt;
  final String? updatedAt;
  final String? deletedAt;

  const TanningItemModel({
    required this.id,
    this.name = '',
    this.status = 'Active',
    this.createdAt,
    this.updatedAt,
    this.deletedAt,
  });

  static int? _int(dynamic v) => v is int ? v : int.tryParse('${v ?? ''}');

  static String? _text(dynamic v) {
    final s = v?.toString().trim();
    return (s == null || s.isEmpty) ? null : s;
  }

  /// "Active", "active", 1, "1" → active.
  bool get isActive {
    final s = status.trim().toLowerCase();
    return s == 'active' || s == '1' || s.isEmpty;
  }

  /// The API text can contain HTML entities ("100 &deg; F") and double
  /// spaces.
  String get displayName => decode(name);

  static String decode(String s) => s
      .replaceAll('&deg;', '°')
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&nbsp;', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  factory TanningItemModel.fromJson(Map<String, dynamic> j) => TanningItemModel(
        id: _int(j['id']) ?? 0,
        name: j['name']?.toString() ?? '',
        status: j['status']?.toString() ?? 'Active',
        createdAt: _text(j['created_at']),
        updatedAt: _text(j['updated_at']),
        deletedAt: _text(j['deleted_at']),
      );

  factory TanningItemModel.fromDb(Map<String, dynamic> m) =>
      TanningItemModel.fromJson(m);

  Map<String, dynamic> toDb({required int sortOrder}) => {
        'id': id,
        'name': name,
        'status': status,
        'sort_order': sortOrder,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
      };
}

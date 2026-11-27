import 'package:quincy/Inspections/Camp/Model/CampJson.dart';

/// Section from GET /camp/sections-list
/// ({"status": true, "sections": [{id, name, status, …}]})
/// e.g. "PERMITS", "CAMP POLICIES - WRITTEN".
class CampSectionModel {
  final int id;
  final String name;
  final String? status;
  final String? deletedAt;

  const CampSectionModel({
    required this.id,
    required this.name,
    this.status,
    this.deletedAt,
  });

  bool get isActive => CampJson.isActive(status, deletedAt);

  factory CampSectionModel.fromJson(Map<String, dynamic> j) => CampSectionModel(
        id: CampJson.integer(j, ['id']) ?? 0,
        name: CampJson.str(j, ['name']) ?? '',
        status: CampJson.str(j, ['status']),
        deletedAt: CampJson.str(j, ['deleted_at']),
      );

  factory CampSectionModel.fromDb(Map<String, Object?> r) => CampSectionModel(
        id: (r['id'] as num).toInt(),
        name: r['name']?.toString() ?? '',
        status: CampJson.mapToString(r['status']),
        deletedAt: CampJson.mapToString(r['deleted_at']),
      );

  Map<String, Object?> toDb() => {
        'id': id,
        'name': name,
        'status': status,
        'deleted_at': deletedAt,
      };
}

/// Item from GET /camp/items-list
/// ({"status": true, "items": [{id, camp_section_id, code, name,
///   item_group_name, status, …}]}).
///
/// Camp has NO sub-sections: every item belongs straight to a section.
/// [itemGroupName] ("Camp Director:", "Health Care Supervisor:") is a
/// title shown above the first item of each group.
class CampItemModel {
  final int id;
  final int sectionId;

  /// Regulation number in the first column (".451", ".300(A)(2)(a)")
  final String code;
  final String name;
  final String itemGroupName;
  final String? status;
  final String? deletedAt;

  const CampItemModel({
    required this.id,
    required this.sectionId,
    required this.code,
    required this.name,
    this.itemGroupName = '',
    this.status,
    this.deletedAt,
  });

  bool get isActive => CampJson.isActive(status, deletedAt);

  factory CampItemModel.fromJson(Map<String, dynamic> j) => CampItemModel(
        id: CampJson.integer(j, ['id']) ?? 0,
        sectionId: CampJson.integer(j, ['camp_section_id']) ?? 0,
        code: CampJson.str(j, ['code']) ?? '',
        name: CampJson.str(j, ['name']) ?? '',
        itemGroupName: CampJson.str(j, ['item_group_name']) ?? '',
        status: CampJson.str(j, ['status']),
        deletedAt: CampJson.str(j, ['deleted_at']),
      );

  factory CampItemModel.fromDb(Map<String, Object?> r) => CampItemModel(
        id: (r['id'] as num).toInt(),
        sectionId: (r['camp_section_id'] as num?)?.toInt() ?? 0,
        code: r['code']?.toString() ?? '',
        name: r['name']?.toString() ?? '',
        itemGroupName: r['item_group_name']?.toString() ?? '',
        status: CampJson.mapToString(r['status']),
        deletedAt: CampJson.mapToString(r['deleted_at']),
      );

  Map<String, Object?> toDb() => {
        'id': id,
        'camp_section_id': sectionId,
        'code': code,
        'name': name,
        'item_group_name': itemGroupName,
        'status': status,
        'deleted_at': deletedAt,
      };
}

/// Section with its items (Inspection Form tab and PDF).
class CampChecklistSectionNode {
  final CampSectionModel section;
  final List<CampItemModel> items;

  CampChecklistSectionNode(this.section, this.items);

  int get itemCount => items.length;

  /// True when [index] starts a new item group (show its title above).
  bool startsGroup(int index) {
    final g = items[index].itemGroupName.trim();
    if (g.isEmpty) return false;
    return index == 0 || items[index - 1].itemGroupName.trim() != g;
  }
}

/// Sections + items downloaded together.
class CampChecklistData {
  final List<CampSectionModel> sections;
  final List<CampItemModel> items;

  const CampChecklistData(this.sections, this.items);

  /// Active sections (by id) with their active items (by id).
  /// Sections without items are left out.
  static List<CampChecklistSectionNode> buildTree(
    List<CampSectionModel> sections,
    List<CampItemModel> items,
  ) {
    final bySection = <int, List<CampItemModel>>{};
    for (final i in items.where((i) => i.isActive)) {
      bySection.putIfAbsent(i.sectionId, () => []).add(i);
    }
    final sorted = sections.where((s) => s.isActive).toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    return [
      for (final s in sorted)
        if ((bySection[s.id] ?? const []).isNotEmpty)
          CampChecklistSectionNode(
            s,
            bySection[s.id]!..sort((a, b) => a.id.compareTo(b.id)),
          ),
    ];
  }
}

import 'dart:convert';

// =============================================================================
// Hotel inspection models
//   API:  /hotel/get-permit-list-by-pagination, /hotel/sections-list,
//         /hotel/items-list, /hotel/get-inspection-shedules-by-pagination,
//         POST /hotel/inspection, POST /hotel/inspection-item
// =============================================================================

// ---------------- Parsing helpers ----------------

int _i(dynamic v, [int def = 0]) =>
    v is int ? v : int.tryParse(v?.toString().trim() ?? '') ?? def;

int? _iN(dynamic v) =>
    v is int ? v : int.tryParse(v?.toString().trim() ?? '');

/// Trimmed text with repeated spaces collapsed; null when empty.
String? _s(dynamic v) {
  if (v == null || v is Map || v is List) return null;
  final t = v.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  return t.isEmpty ? null : t;
}

bool _b(dynamic v) {
  if (v is bool) return v;
  final t = v?.toString().trim().toLowerCase();
  return t == '1' || t == 'true' || t == 'yes';
}

/// Active unless the API says otherwise (null, 1, "1", "active", true).
bool _active(dynamic v) {
  if (v == null) return true;
  if (v is bool) return v;
  final t = v.toString().trim().toLowerCase();
  return t.isEmpty || t == '1' || t == 'active' || t == 'true';
}

/// First non-empty value of [keys] in [j].
String? _pick(Map<String, dynamic> j, List<String> keys) {
  for (final k in keys) {
    final v = _s(j[k]);
    if (v != null) return v;
  }
  return null;
}

Map<String, dynamic> _map(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : const <String, dynamic>{};

Map<String, dynamic> _decode(Object? raw) {
  try {
    final d = jsonDecode('${raw ?? '{}'}');
    if (d is Map) return Map<String, dynamic>.from(d);
  } catch (_) {}
  return {};
}

// =============================================================================
// Permit (/hotel/get-permit-list-by-pagination → "permits")
// =============================================================================

/// One hotel permit. The full API object is kept in [raw] (saved as JSON),
/// so new fields are never lost. Field names are matched loosely because
/// the hotel permit API is new; adjust the key lists if a value is missing.
class HotelPermitModel {
  final int id;
  final String? permitNumber;
  final String? establishmentName;
  final String? address;
  final String? city;
  final String? state;
  final String? zip;
  final String? floors;
  final String? rooms;
  final String? propertyOwner;
  final String? ownerAddress;
  final String? phone;
  final String? email;
  final String? date;
  final String? status;
  final bool isDeleted;
  final String? createdAt;
  final String? updatedAt;
  final String? deletedAt;
  final Map<String, dynamic> raw;

  const HotelPermitModel({
    required this.id,
    required this.raw,
    this.permitNumber,
    this.establishmentName,
    this.address,
    this.city,
    this.state,
    this.zip,
    this.floors,
    this.rooms,
    this.propertyOwner,
    this.ownerAddress,
    this.phone,
    this.email,
    this.date,
    this.status,
    this.isDeleted = false,
    this.createdAt,
    this.updatedAt,
    this.deletedAt,
  });

  factory HotelPermitModel.fromJson(Map<String, dynamic> j) {
    final owner = _map(j['owner']);
    return HotelPermitModel(
      id: _i(j['id']),
      raw: Map<String, dynamic>.from(j),
      permitNumber: _pick(j, ['permit_number', 'permit_no', 'permitNumber']),
      establishmentName: _pick(j, [
        'establishment_name',
        'name_of_establishment',
        'hotel_name',
        'facility_name',
        'business_name',
        'name',
      ]),
      address: _pick(j, [
        'establishment_address',
        'address',
        'hotel_address',
        'facility_address',
        'business_address',
        'location',
      ]),
      city: _pick(j, ['city']),
      state: _pick(j, ['state']),
      zip: _pick(j, ['zip', 'zip_code', 'zipcode']),
      floors: _pick(j, ['number_of_floors', 'no_of_floors', 'floors', 'floor']),
      rooms: _pick(j, ['number_of_rooms', 'no_of_rooms', 'rooms', 'room']),
      propertyOwner: _pick(j, [
            'property_owner',
            'property_owner_name',
            'owner_name',
            'owner',
          ]) ??
          _pick(owner, ['name', 'owner_name']),
      ownerAddress: _pick(j, [
            'owner_address',
            'property_owner_address',
            'mailing_address',
          ]) ??
          _pick(owner, ['address']),
      phone: _pick(j, [
            'phone_number',
            'phone',
            'telephone',
            'owner_phone',
            'contact_number',
          ]) ??
          _pick(owner, ['phone', 'phone_number']),
      email: _pick(j, ['email', 'permit_email', 'owner_email']),
      date: _pick(j, ['date', 'inspection_date']),
      status: _pick(j, ['status']),
      isDeleted: _b(j['isDelete']) || _b(j['is_deleted']),
      createdAt: _pick(j, ['created_at']),
      updatedAt: _pick(j, ['updated_at']),
      deletedAt: _pick(j, ['deleted_at']),
    );
  }

  Map<String, dynamic> toJson() => raw;

  /// Searchable columns + the full API object (hotel_permits table).
  Map<String, Object?> toDb() => {
        'id': id,
        'permit_number': permitNumber,
        'establishment_name': establishmentName,
        'address': address,
        'status': status,
        'isDelete': isDeleted ? 1 : 0,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
        'raw_json': jsonEncode(raw),
      };

  factory HotelPermitModel.fromDb(Map<String, Object?> row) {
    final raw = _decode(row['raw_json']);
    if (raw.isNotEmpty) return HotelPermitModel.fromJson(raw);
    return HotelPermitModel.fromJson(Map<String, dynamic>.from(row));
  }

  /// "Quincy, MA 02169"
  String get cityStateZip {
    final stateZip = [state, zip].whereType<String>().join(' ');
    return [city, stateZip].where((e) => e != null && e.isNotEmpty).join(', ');
  }

  /// "700 Innkeeper Blvd, Quincy, MA 02169"
  String get fullAddress => [address, cityStateZip]
      .where((e) => e != null && e.isNotEmpty)
      .join(', ');

  bool get isActive => (status ?? 'active').toLowerCase() != 'inactive';

  String get searchText => [
        establishmentName,
        permitNumber,
        address,
        city,
        zip,
        propertyOwner,
        phone,
      ].whereType<String>().join(' ').toLowerCase();
}

// =============================================================================
// Section (/hotel/sections-list)
//   parent_id == null → filled once per inspection (LIVING ROOM, EXTERIOR …)
//   parent_id == 11   → part of the "Room" section (BATHROOM, KITCHEN,
//                       SLEEPING ROOM): filled once per added room.
// =============================================================================

class HotelSectionModel {
  final int id;
  final int? parentId;
  final String name;
  final String? notes;
  final int max;
  final int sortOrder;
  final bool isActive;
  final Map<String, dynamic> raw;

  const HotelSectionModel({
    required this.id,
    required this.name,
    required this.raw,
    this.parentId,
    this.notes,
    this.max = 1,
    this.sortOrder = 0,
    this.isActive = true,
  });

  factory HotelSectionModel.fromJson(Map<String, dynamic> j, {int sort = 0}) {
    final parent = _iN(j['parent_id']);
    return HotelSectionModel(
      id: _i(j['id']),
      parentId: parent != null && parent > 0 ? parent : null,
      name: _pick(j, ['name', 'section_name', 'title']) ?? '',
      notes: _s(j['notes']),
      max: _i(j['max'], 1),
      sortOrder: _i(j['sort_order'] ?? j['display_order'] ?? j['order'], sort),
      isActive: _active(j['status']) && _s(j['deleted_at']) == null,
      raw: Map<String, dynamic>.from(j),
    );
  }

  /// Footnotes shown under the section ("* …|** …" → one line each).
  List<String> get noteLines => (notes ?? '')
      .split('|')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  Map<String, Object?> toDb() => {
        'id': id,
        'name': name,
        'status': isActive ? 1 : 0,
        'sort_order': sortOrder,
        'raw_json': jsonEncode(raw),
      };

  factory HotelSectionModel.fromDb(Map<String, Object?> row) {
    final raw = _decode(row['raw_json']);
    return HotelSectionModel.fromJson(
      raw.isEmpty ? Map<String, dynamic>.from(row) : raw,
      sort: _i(row['sort_order']),
    );
  }
}

// =============================================================================
// Item (/hotel/items-list) – one question of a section
// =============================================================================

/// answer_type: text_yes_no (default, like the web form: ✓ / ✗ + comment),
/// yes_no (✓ / ✗ only) or text (comment only).
class HotelItemModel {
  static const typeText = 'text';
  static const typeYesNo = 'yes_no';
  static const typeTextYesNo = 'text_yes_no';

  final int id;
  final int? sectionId;
  final String? code;
  final String name;
  final String answerType;
  final bool isActive;
  final int sortOrder;

  const HotelItemModel({
    required this.id,
    required this.name,
    this.sectionId,
    this.code,
    this.answerType = typeTextYesNo,
    this.isActive = true,
    this.sortOrder = 0,
  });

  bool get hasYesNo => answerType == typeYesNo || answerType == typeTextYesNo;
  bool get hasText => answerType == typeText || answerType == typeTextYesNo;

  factory HotelItemModel.fromJson(Map<String, dynamic> j, {int sort = 0}) {
    final type = (j['answer_type'] ?? '').toString().trim().toLowerCase();
    return HotelItemModel(
      id: _i(j['id']),
      sectionId: _iN(j['hotel_regulation_section_id'] ??
          j['section_id'] ??
          j['hotel_section_id'] ??
          (j['section'] is Map ? (j['section'] as Map)['id'] : null)),
      code: _pick(j, ['code', 'item_code']),
      name: _pick(j, ['name', 'item_name', 'title', 'question']) ?? '',
      answerType: type.isEmpty ? typeTextYesNo : type,
      isActive: _active(j['status']) && _s(j['deleted_at']) == null,
      sortOrder: _i(j['sort_order'] ?? j['order'], sort),
    );
  }

  Map<String, Object?> toDb() => {
        'id': id,
        'section_id': sectionId,
        'code': code,
        'name': name,
        'status': isActive ? 1 : 0,
        'answer_type': answerType,
        'sort_order': sortOrder,
      };

  factory HotelItemModel.fromDb(Map<String, Object?> row) =>
      HotelItemModel.fromJson(Map<String, dynamic>.from(row),
          sort: _i(row['sort_order']));
}

// =============================================================================
// Checklist layout: which sections are filled per room, which once
// =============================================================================

/// Items of one section (section == null → items without a known section).
typedef HotelItemGroup = ({HotelSectionModel? section, List<HotelItemModel> items});

/// Splits the checklist like the web form:
///
/// * [roomGroups]    sections whose parent_id points to another section
///                   (BATHROOM, KITCHEN, SLEEPING ROOM under "Room") –
///                   shown inside every room the inspector adds.
/// * [generalGroups] sections with parent_id == null that are not a parent
///                   themselves (LIVING ROOM, EXTERIOR, GENERAL, COMMON AREAS
///                   AND EXITS) – filled once per inspection.
///
/// A parent section ("Room") is never shown on its own; items placed
/// directly under it are shown first in every room. Items whose section is
/// unknown go to a last general group "Other items".
class HotelChecklist {
  final List<HotelItemGroup> roomGroups;
  final List<HotelItemGroup> generalGroups;

  const HotelChecklist._(this.roomGroups, this.generalGroups);

  static const empty = HotelChecklist._([], []);

  factory HotelChecklist(
      List<HotelSectionModel> sections, List<HotelItemModel> items) {
    final active = sections.where((s) => s.isActive && s.id > 0).toList()
      ..sort((a, b) {
        final c = a.sortOrder.compareTo(b.sortOrder);
        return c != 0 ? c : a.id.compareTo(b.id);
      });
    final byId = {for (final s in active) s.id: s};
    final parentIds = {
      for (final s in active)
        if (s.parentId != null && byId.containsKey(s.parentId)) s.parentId!,
    };

    final itemsBySection = <int?, List<HotelItemModel>>{};
    for (final i in items.where((i) => i.isActive)) {
      final key = byId.containsKey(i.sectionId) ? i.sectionId : null;
      itemsBySection.putIfAbsent(key, () => []).add(i);
    }

    bool isChild(HotelSectionModel s) =>
        s.parentId != null && byId.containsKey(s.parentId);

    final parents = <HotelItemGroup>[]; // items directly on "Room"
    final children = <HotelItemGroup>[]; // BATHROOM, KITCHEN, …
    final general = <HotelItemGroup>[]; // LIVING ROOM, EXTERIOR, …
    for (final s in active) {
      final list = itemsBySection[s.id];
      if (list == null || list.isEmpty) continue;
      final g = (section: s, items: list);
      if (parentIds.contains(s.id)) {
        parents.add(g);
      } else if (isChild(s)) {
        children.add(g);
      } else {
        general.add(g);
      }
    }
    final unknown = itemsBySection[null];
    if (unknown != null && unknown.isNotEmpty) {
      general.add((section: null, items: unknown));
    }
    return HotelChecklist._([...parents, ...children], general);
  }

  List<HotelItemModel> get roomItems => [for (final g in roomGroups) ...g.items];
  List<HotelItemModel> get generalItems =>
      [for (final g in generalGroups) ...g.items];

  bool get hasRoomSections => roomGroups.isNotEmpty;
}

// =============================================================================
// Schedule (/hotel/get-inspection-shedules-by-pagination)
// =============================================================================

class HotelScheduleModel {
  final int id;
  final String? jobCode;
  final int? permitId;
  final String? permitNumber;
  final String? establishmentName;
  final String? address;
  final String? scheduleDate;
  final String? scheduleTime;
  final int? inspectorId;
  final String? inspectorName;
  final String? purpose;
  final String? status;
  final Map<String, dynamic> raw;

  const HotelScheduleModel({
    required this.id,
    required this.raw,
    this.jobCode,
    this.permitId,
    this.permitNumber,
    this.establishmentName,
    this.address,
    this.scheduleDate,
    this.scheduleTime,
    this.inspectorId,
    this.inspectorName,
    this.purpose,
    this.status,
  });

  factory HotelScheduleModel.fromJson(Map<String, dynamic> j) {
    final permit = _map(j['permit']).isNotEmpty
        ? _map(j['permit'])
        : _map(j['hotel_permit']);
    final inspector = _map(j['inspector']);
    final inspectorName = _pick(j, ['inspector_name']) ??
        [_s(inspector['first_name']), _s(inspector['last_name'])]
            .whereType<String>()
            .join(' ')
            .trim();

    return HotelScheduleModel(
      id: _i(j['id']),
      raw: Map<String, dynamic>.from(j),
      jobCode: _pick(j, ['job_code', 'jobCode']),
      permitId: _iN(j['hotel_permit_id'] ?? j['permit_id'] ?? permit['id']),
      permitNumber:
          _pick(j, ['permit_number']) ?? _pick(permit, ['permit_number']),
      establishmentName: _pick(j, ['establishment_name', 'hotel_name']) ??
          _pick(permit, [
            'establishment_name',
            'name_of_establishment',
            'hotel_name',
            'facility_name',
            'name',
          ]),
      address: _pick(j, ['establishment_address', 'address']) ??
          _pick(permit, ['establishment_address', 'address', 'location']),
      scheduleDate: _pick(j, ['schedule_date', 'inspection_date', 'date']),
      scheduleTime: _pick(j, ['schedule_time', 'inspection_time', 'time']),
      inspectorId: _iN(j['inspector_id'] ?? inspector['id']),
      inspectorName: inspectorName.isEmpty ? null : inspectorName,
      purpose: _pick(j, ['inspection_purpose', 'purpose', 'inspection_type']),
      status: _pick(j, ['status']),
    );
  }

  Map<String, dynamic> toJson() => raw;

  String get searchText => [
        jobCode,
        establishmentName,
        permitNumber,
        address,
        inspectorName,
        scheduleDate,
      ].whereType<String>().join(' ').toLowerCase();
}

// =============================================================================
// Establishment → INSPECTION REFERRALS
// =============================================================================

/// One referral row: checkbox + text (API field = [key]).
class HotelReferral {
  final String key;
  final String label;
  const HotelReferral(this.key, this.label);

  static const all = [
    HotelReferral('building_department', 'BUILDING DEPARTMENT'),
    HotelReferral('plumbing_department', 'PLUMBING DEPARTMENT'),
    HotelReferral('wire_inspector', 'WIRE INSPECTOR'),
    HotelReferral('fire_department', 'FIRE DEPARTMENT'),
    HotelReferral('other1', 'OTHER'),
    HotelReferral('other2', 'OTHER'),
  ];
}

/// What the inspector set for one referral.
class HotelReferralValue {
  bool checked;
  String text;
  HotelReferralValue({this.checked = false, this.text = ''});

  Map<String, Object?> toJson() => {'checked': checked, 'text': text};

  factory HotelReferralValue.fromJson(Object? j) {
    final m = _map(j);
    return HotelReferralValue(checked: _b(m['checked']), text: '${m['text'] ?? ''}');
  }

  /// referrals_json column ↔ map of key → value (missing keys = unchecked).
  static String encodeAll(Map<String, HotelReferralValue> map) =>
      jsonEncode({for (final e in map.entries) e.key: e.value.toJson()});

  static Map<String, HotelReferralValue> decodeAll(Object? raw) {
    final m = _decode(raw);
    return {
      for (final r in HotelReferral.all)
        r.key: HotelReferralValue.fromJson(m[r.key]),
    };
  }
}

// =============================================================================
// Rooms (looping): the checklist is filled once per room
// =============================================================================

/// looping_id = 1, 2, 3 … (one per room); room_no = what the inspector typed.
class HotelRoomModel {
  final int loopingId;
  String roomNo;
  HotelRoomModel({required this.loopingId, this.roomNo = ''});

  String label() => roomNo.trim().isEmpty ? 'Room $loopingId' : 'Room ${roomNo.trim()}';

  /// Panel title like the web form: "ROOM: 110".
  String get title => roomNo.trim().isEmpty ? 'ROOM $loopingId' : 'ROOM: ${roomNo.trim()}';
}

// =============================================================================
// Answer (HotelInspectionAnswer) – one item of one room
// =============================================================================

class HotelAnswerModel {
  static const photoSlots = 4;

  final String inspectionId;
  final int loopingId;
  final int itemId;
  final int? sectionId;
  String? status; // 'Y' / 'N'
  String comment;
  final List<String?> photos; // image, image1, image2, image3

  HotelAnswerModel({
    required this.inspectionId,
    required this.loopingId,
    required this.itemId,
    this.sectionId,
    this.status,
    this.comment = '',
    List<String?>? photos,
  }) : photos = List<String?>.generate(
          photoSlots,
          (i) => (photos != null && i < photos.length) ? photos[i] : null,
        );

  /// Map key in the ViewModel: "<looping_id>:<item_id>".
  static String keyOf(int loopingId, int itemId) => '$loopingId:$itemId';
  String get key => keyOf(loopingId, itemId);

  bool get hasData =>
      (status ?? '').isNotEmpty ||
      comment.trim().isNotEmpty ||
      photos.any((p) => p != null && p.isNotEmpty);

  bool get isEmpty => !hasData;

  HotelAnswerModel copyWith({String? inspectionId, List<String?>? photos}) =>
      HotelAnswerModel(
        inspectionId: inspectionId ?? this.inspectionId,
        loopingId: loopingId,
        itemId: itemId,
        sectionId: sectionId,
        status: status,
        comment: comment,
        photos: photos ?? List<String?>.from(this.photos),
      );

  Map<String, Object?> toDb() => {
        'inspection_id': inspectionId,
        'looping_id': loopingId,
        'item_id': itemId,
        'section_id': sectionId,
        'status': status,
        'comment': comment,
        'image': photos[0],
        'image1': photos[1],
        'image2': photos[2],
        'image3': photos[3],
      };

  factory HotelAnswerModel.fromDb(Map<String, Object?> r) => HotelAnswerModel(
        inspectionId: '${r['inspection_id']}',
        loopingId: _i(r['looping_id'], 1),
        itemId: _i(r['item_id']),
        sectionId: _iN(r['section_id']),
        status: _s(r['status']),
        comment: r['comment']?.toString() ?? '',
        photos: [_s(r['image']), _s(r['image1']), _s(r['image2']), _s(r['image3'])],
      );
}

// =============================================================================
// Inspection (HotelInspection) – Establishment + Final Submit, saved offline
// =============================================================================

class HotelInspectionModel {
  static const statusIncomplete = 'incomplete';

  final String inspectionId;
  final int userId;
  final int? permitId;
  final int? scheduleId;

  // Establishment
  final String establishmentName;
  final String permitNumber;
  final String address;
  final String floors;
  final String rooms;
  final String propertyOwner;
  final String ownerAddress;
  final String phone;
  final String? inspectionDate; // yyyy-MM-dd
  final String referralsJson;

  // Final Submit
  final String? violations; // 'Yes' / 'No'
  final String inspectorName;
  final String? inspectorSignPath;
  final String? inspectorSignDate; // yyyy-MM-dd
  final String representativeName;
  final String? representativeSignPath;
  final String? representativeSignDate; // yyyy-MM-dd

  final int currentStep;
  final String? createdAt;
  final String? updatedAt;

  const HotelInspectionModel({
    required this.inspectionId,
    required this.userId,
    this.permitId,
    this.scheduleId,
    this.establishmentName = '',
    this.permitNumber = '',
    this.address = '',
    this.floors = '',
    this.rooms = '',
    this.propertyOwner = '',
    this.ownerAddress = '',
    this.phone = '',
    this.inspectionDate,
    this.referralsJson = '{}',
    this.violations,
    this.inspectorName = '',
    this.inspectorSignPath,
    this.inspectorSignDate,
    this.representativeName = '',
    this.representativeSignPath,
    this.representativeSignDate,
    this.currentStep = 0,
    this.createdAt,
    this.updatedAt,
  });

  /// "HTL-<userId>-<millis>"
  static String generateId(int userId) =>
      'HTL-$userId-${DateTime.now().millisecondsSinceEpoch}';

  Map<String, Object?> toDb() => {
        'inspection_id': inspectionId,
        'user_id': userId,
        'permit_id': permitId,
        'schedule_id': scheduleId,
        'establishment_name': establishmentName,
        'permit_number': permitNumber,
        'address': address,
        'floors': floors,
        'rooms': rooms,
        'property_owner': propertyOwner,
        'owner_address': ownerAddress,
        'phone': phone,
        'inspection_date': inspectionDate,
        'referrals_json': referralsJson,
        'violations': violations,
        'inspector_name': inspectorName,
        'inspector_sign_path': inspectorSignPath,
        'inspector_sign_date': inspectorSignDate,
        'representative_name': representativeName,
        'representative_sign_path': representativeSignPath,
        'representative_sign_date': representativeSignDate,
        'current_step': currentStep,
      };

  factory HotelInspectionModel.fromDb(Map<String, Object?> r) =>
      HotelInspectionModel(
        inspectionId: '${r['inspection_id']}',
        userId: _i(r['user_id']),
        permitId: _iN(r['permit_id']),
        scheduleId: _iN(r['schedule_id']),
        establishmentName: _s(r['establishment_name']) ?? '',
        permitNumber: _s(r['permit_number']) ?? '',
        address: _s(r['address']) ?? '',
        floors: _s(r['floors']) ?? '',
        rooms: _s(r['rooms']) ?? '',
        propertyOwner: _s(r['property_owner']) ?? '',
        ownerAddress: _s(r['owner_address']) ?? '',
        phone: _s(r['phone']) ?? '',
        inspectionDate: _s(r['inspection_date']),
        referralsJson: r['referrals_json']?.toString() ?? '{}',
        violations: _s(r['violations']),
        inspectorName: _s(r['inspector_name']) ?? '',
        inspectorSignPath: _s(r['inspector_sign_path']),
        inspectorSignDate: _s(r['inspector_sign_date']),
        representativeName: _s(r['representative_name']) ?? '',
        representativeSignPath: _s(r['representative_sign_path']),
        representativeSignDate: _s(r['representative_sign_date']),
        currentStep: _i(r['current_step']),
        createdAt: _s(r['created_at']),
        updatedAt: _s(r['updated_at']),
      );

  /// Same inspection with other signature paths (full ↔ relative).
  HotelInspectionModel withSignPaths({
    required String? inspectorSignPath,
    required String? representativeSignPath,
  }) =>
      HotelInspectionModel(
        inspectionId: inspectionId,
        userId: userId,
        permitId: permitId,
        scheduleId: scheduleId,
        establishmentName: establishmentName,
        permitNumber: permitNumber,
        address: address,
        floors: floors,
        rooms: rooms,
        propertyOwner: propertyOwner,
        ownerAddress: ownerAddress,
        phone: phone,
        inspectionDate: inspectionDate,
        referralsJson: referralsJson,
        violations: violations,
        inspectorName: inspectorName,
        inspectorSignPath: inspectorSignPath,
        inspectorSignDate: inspectorSignDate,
        representativeName: representativeName,
        representativeSignPath: representativeSignPath,
        representativeSignDate: representativeSignDate,
        currentStep: currentStep,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );
}

// =============================================================================
// Submit request bodies
// =============================================================================

/// POST /hotel/inspection
class HotelInspectionRequest {
  final int scheduleId; // 0 = not started from a schedule
  final int hotelPermitId;
  final String permitNumber;
  final String inspectionDate; // MM-dd-yyyy
  final int floors;
  final String buildingDepartment;
  final String plumbingDepartment;
  final String wireInspector;
  final String fireDepartment;
  final String other1;
  final String other2;
  final String oneOrMoreViolations; // "Yes" / "No"
  final String inspectorName;
  final String representativeName;
  final String inspectorSignDate; // MM-dd-yyyy
  final String representativeSignDate; // MM-dd-yyyy
  final String signature; // inspector, base64
  final String representativeSignature; // base64

  const HotelInspectionRequest({
    this.scheduleId = 0,
    required this.hotelPermitId,
    required this.permitNumber,
    required this.inspectionDate,
    required this.floors,
    required this.buildingDepartment,
    required this.plumbingDepartment,
    required this.wireInspector,
    required this.fireDepartment,
    required this.other1,
    required this.other2,
    required this.oneOrMoreViolations,
    required this.inspectorName,
    required this.representativeName,
    required this.inspectorSignDate,
    required this.representativeSignDate,
    required this.signature,
    required this.representativeSignature,
  });

  Map<String, dynamic> toJson() => {
        'schedule_id': scheduleId,
        'hotel_permit_id': hotelPermitId,
        'permit_number': permitNumber,
        'inspection_date': inspectionDate,
        'floors': floors,
        'building_department': buildingDepartment,
        'plumbing_department': plumbingDepartment,
        'wire_inspector': wireInspector,
        'fire_department': fireDepartment,
        'other1': other1,
        'other2': other2,
        'one_or_more_violations': oneOrMoreViolations,
        'inspector_name': inspectorName,
        'representative_name': representativeName,
        'inspector_sign_date': inspectorSignDate,
        'representative_sign_date': representativeSignDate,
        'signature': signature,
        'representative_signature': representativeSignature,
      };
}

/// One entry of the POST /hotel/inspection-item array.
class HotelInspectionItemRequest {
  static const imageKeys = ['image', 'image1', 'image2', 'image3'];

  final int inspectionId;
  final int sectionId;
  final int loopingId;
  final String roomNo;
  final int itemId;
  final String status; // 'Y' / 'N' / ''
  final String comment;
  final List<String> images; // base64, '' = empty slot

  const HotelInspectionItemRequest({
    required this.inspectionId,
    required this.sectionId,
    required this.loopingId,
    required this.roomNo,
    required this.itemId,
    required this.status,
    required this.comment,
    required this.images,
  });

  bool get hasData =>
      status.isNotEmpty || comment.trim().isNotEmpty || images.any((i) => i.isNotEmpty);

  Map<String, dynamic> toJson() => {
        'inspection_id': inspectionId,
        'section_id': sectionId,
        'looping_id': loopingId,
        'room_no': roomNo,
        'item_id': itemId,
        'status': status,
        'comment': comment,
        for (var i = 0; i < imageKeys.length; i++)
          imageKeys[i]: i < images.length ? images[i] : '',
      };
}
import 'package:flutter/foundation.dart';

import 'package:quincy/API/BuildingBodyArtRepository.dart' show BuildingBodyArtHttp;
import 'package:quincy/HTTPS/apiConstants.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtSubmitModels.dart'
    show BodyArtApiResult, BodyArtInspectionResponse, BodyArtInspectionItemResponse;
import 'package:quincy/Inspections/Hotel/Model/HotelModels.dart';

/// Hotel API repositories.
///
///   Permits    GET  URLConstants.hotelPermitList          (paginated)
///   Sections   GET  URLConstants.hotelSectionList
///   Items      GET  URLConstants.hotelSectionItemList
///   Schedules  GET  URLConstants.hotelInspectionSchedule  (paginated)
///   Submit 1   POST URLConstants.hotelInspection
///   Submit 2   POST URLConstants.hotelItemListSubmit
///
/// Uses the same HTTP helper and result type as Body Art Building
/// ([BuildingBodyArtHttp] → token header, paging, readable errors).
typedef HotelApiResult<T> = BodyArtApiResult<T>;

// ===========================================================================
// Permits
// ===========================================================================

class HotelPermitRepository {
  HotelPermitRepository({BuildingBodyArtHttp? http})
      : _http = http ?? BuildingBodyArtHttp();

  final BuildingBodyArtHttp _http;

  /// All hotel permits (every page), deleted ones removed.
  Future<HotelApiResult<List<HotelPermitModel>>> fetchAll({
    required String token,
    int perPage = 100,
  }) async {
    final res = await _http.fetchAllPages(
      URLConstants.hotelPermitList,
      token: token,
      keys: const ['permits', 'permit', 'hotel_permits'],
      perPage: perPage,
    );
    if (!res.isSuccess) return HotelApiResult.failure(res.message);

    final list = res.data!
        .map(HotelPermitModel.fromJson)
        .where((p) => p.id > 0 && !p.isDeleted && p.deletedAt == null)
        .toList();
    debugPrint('✅ Hotel permits: ${list.length}');
    return HotelApiResult.success(list);
  }
}

// ===========================================================================
// Sections
// ===========================================================================

class HotelSectionRepository {
  HotelSectionRepository({BuildingBodyArtHttp? http})
      : _http = http ?? BuildingBodyArtHttp();

  final BuildingBodyArtHttp _http;

  Future<HotelApiResult<List<HotelSectionModel>>> fetch({
    required String token,
  }) async {
    final res = await _http.get(URLConstants.hotelSectionList, token: token);
    if (!res.isSuccess) return HotelApiResult.failure(res.message);

    final list = BuildingBodyArtHttp.rows(res.data, const ['sections', 'section'])
        .asMap()
        .entries
        .map((e) => HotelSectionModel.fromJson(e.value, sort: e.key))
        .where((s) => s.id > 0)
        .toList()
      ..sort((a, b) {
        final c = a.sortOrder.compareTo(b.sortOrder);
        return c != 0 ? c : a.id.compareTo(b.id);
      });
    debugPrint('✅ Hotel sections: ${list.length}');
    return HotelApiResult.success(list);
  }
}

// ===========================================================================
// Items
// ===========================================================================

class HotelItemRepository {
  HotelItemRepository({BuildingBodyArtHttp? http})
      : _http = http ?? BuildingBodyArtHttp();

  final BuildingBodyArtHttp _http;

  /// Checklist items. Items nested inside sections
  /// (`{ "sections": [ { "id": 1, "items": [ … ] } ] }`) get that section id.
  Future<HotelApiResult<List<HotelItemModel>>> fetch({
    required String token,
    int? sectionId,
  }) async {
    final res = await _http.get(
      URLConstants.hotelSectionItemList,
      token: token,
      query: sectionId == null ? null : {'section_id': '$sectionId'},
    );
    if (!res.isSuccess) return HotelApiResult.failure(res.message);

    final rows = <Map<String, dynamic>>[];
    for (final r in BuildingBodyArtHttp.rows(res.data, const ['items', 'item'])) {
      rows.add(r);
    }
    // Fallback: items nested under sections.
    if (rows.isEmpty) {
      for (final s in BuildingBodyArtHttp.rows(res.data, const ['sections'])) {
        final nested = s['items'];
        if (nested is List) {
          for (final i in nested.whereType<Map>()) {
            rows.add({'section_id': s['id'], ...Map<String, dynamic>.from(i)});
          }
        }
      }
    }

    final list = rows
        .asMap()
        .entries
        .map((e) => HotelItemModel.fromJson(e.value, sort: e.key))
        .where((i) => i.id > 0)
        .toList()
      ..sort((a, b) {
        final s = (a.sectionId ?? 0).compareTo(b.sectionId ?? 0);
        return s != 0 ? s : a.sortOrder.compareTo(b.sortOrder);
      });
    debugPrint('✅ Hotel items: ${list.length}');
    return HotelApiResult.success(list);
  }
}

// ===========================================================================
// Schedules
// ===========================================================================

class HotelScheduleRepository {
  HotelScheduleRepository({BuildingBodyArtHttp? http})
      : _http = http ?? BuildingBodyArtHttp();

  final BuildingBodyArtHttp _http;

  Future<HotelApiResult<List<HotelScheduleModel>>> fetchAll({
    required String token,
    int perPage = 100,
  }) async {
    final res = await _http.fetchAllPages(
      URLConstants.hotelInspectionSchedule,
      token: token,
      keys: const [
        'schedules',
        'inspection_schedules',
        'inspectionSchedules',
        'shedules',
      ],
      perPage: perPage,
    );
    if (!res.isSuccess) return HotelApiResult.failure(res.message);

    final list = res.data!
        .map(HotelScheduleModel.fromJson)
        .where((s) => s.id > 0)
        .toList();
    debugPrint('✅ Hotel schedules: ${list.length}');
    return HotelApiResult.success(list);
  }
}

// ===========================================================================
// Submit 1: POST /hotel/inspection
// ===========================================================================

class HotelInspectionSubmitRepository {
  HotelInspectionSubmitRepository({BuildingBodyArtHttp? http})
      : _http = http ?? BuildingBodyArtHttp();

  final BuildingBodyArtHttp _http;

  /// Response like the other modules: { "status": true, "inspectionID": 150 }
  /// ("inspection_id", "id" or "data.id" are accepted too).
  Future<HotelApiResult<BodyArtInspectionResponse>> submitInspection(
    HotelInspectionRequest request, {
    required String token,
  }) async {
    final res = await _http.post(
      URLConstants.hotelInspection,
      token: token,
      body: request.toJson(),
    );
    if (!res.isSuccess) return HotelApiResult.failure(res.message);

    final data = res.data;
    if (data is! Map) {
      return const HotelApiResult.failure('Invalid server response.');
    }
    final parsed =
        BodyArtInspectionResponse.fromJson(Map<String, dynamic>.from(data));
    if (!parsed.status) {
      return HotelApiResult.failure(parsed.message ?? 'Inspection was not saved.');
    }
    if (parsed.inspectionId == null) {
      return const HotelApiResult.failure(
          'The server did not return an inspection id.');
    }
    return HotelApiResult.success(parsed);
  }
}

// ===========================================================================
// Submit 2: POST /hotel/inspection-item  (JSON array)
// ===========================================================================

class HotelItemSubmitRepository {
  HotelItemSubmitRepository({BuildingBodyArtHttp? http})
      : _http = http ?? BuildingBodyArtHttp();

  final BuildingBodyArtHttp _http;

  /// Request body: [ { inspection_id, section_id, looping_id, room_no,
  /// item_id, status, comment, image, image1, image2, image3 } ]
  static Object buildBody(List<HotelInspectionItemRequest> items) =>
      items.map((i) => i.toJson()).toList();

  Future<HotelApiResult<BodyArtInspectionItemResponse>> submitItems({
    required List<HotelInspectionItemRequest> items,
    required String token,
  }) async {
    if (items.isEmpty) {
      return const HotelApiResult.success(
          BodyArtInspectionItemResponse(status: true));
    }
    final res = await _http.post(
      URLConstants.hotelItemListSubmit,
      token: token,
      body: buildBody(items),
    );
    if (!res.isSuccess) return HotelApiResult.failure(res.message);

    final data = res.data;
    if (data is! Map) {
      return const HotelApiResult.success(
          BodyArtInspectionItemResponse(status: true));
    }
    final parsed =
        BodyArtInspectionItemResponse.fromJson(Map<String, dynamic>.from(data));
    return parsed.status
        ? HotelApiResult.success(parsed)
        : HotelApiResult.failure(parsed.message ?? 'Items were not saved.');
  }
}
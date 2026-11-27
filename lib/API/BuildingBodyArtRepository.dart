import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'package:quincy/HTTPS/apiConstants.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtPermitModel.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtSubmitModels.dart';
import 'package:quincy/Inspections/BodyArtBuilding/Model/BuildingBodyArtModels.dart';
import 'package:quincy/Inspections/BodyArtBuilding/Model/BuildingBodyArtSubmitModels.dart';

/// Body Art **Building** API repositories.
///
///   Permits    GET  URLConstants.buildingBodyArtPermitList   (paginated)
///   Sections   GET  URLConstants.buildingBodyArtSectionList
///   Items      GET  URLConstants.buildingBodyArtItemList
///   Schedules  GET  URLConstants.buildingBodyArtSchedule     (paginated)
///   Submit     POST URLConstants.buildingBodyArtInspection
///   Items      POST URLConstants.buildingBodyArtItemListSubmit
///
/// Every call returns the same [BodyArtApiResult] the Nursing code uses,
/// so the ViewModels can check `isSuccess` / `message` the same way.

// ===========================================================================
// HTTP helper
// ===========================================================================

class BuildingBodyArtHttp {
  BuildingBodyArtHttp({
    http.Client? client,
    this.timeout = const Duration(seconds: 60),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final Duration timeout;

  static Uri uri(String path, [Map<String, String>? query]) {
    final p = path.startsWith('/') ? path : '/$path';
    final u = Uri.parse('${URLConstants.baseUrl}$p');
    return (query == null || query.isEmpty) ? u : u.replace(queryParameters: query);
  }

  static Map<String, String> _headers(String token) => {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

  Future<BodyArtApiResult<dynamic>> get(
    String path, {
    required String token,
    Map<String, String>? query,
  }) =>
      _send(() => _client.get(uri(path, query), headers: _headers(token)),
          'GET $path');

  Future<BodyArtApiResult<dynamic>> post(
    String path, {
    required String token,
    required Object body,
  }) =>
      _send(
        () => _client.post(uri(path),
            headers: _headers(token), body: jsonEncode(body)),
        'POST $path',
      );

  Future<BodyArtApiResult<dynamic>> _send(
      Future<http.Response> Function() call, String label) async {
    try {
      final res = await call().timeout(timeout);
      debugPrint('🌐 $label → ${res.statusCode}');

      dynamic body;
      try {
        body = res.body.isEmpty ? null : jsonDecode(res.body);
      } catch (_) {
        body = null;
      }

      if (res.statusCode == 401) {
        return const BodyArtApiResult.failure(
            'Session expired. Please log in again.');
      }
      if (res.statusCode < 200 || res.statusCode >= 300) {
        return BodyArtApiResult.failure(
            _message(body) ?? 'Server error (${res.statusCode}).');
      }
      if (body == null) {
        return const BodyArtApiResult.failure('Invalid server response.');
      }
      if (body is Map && _isFalse(body['status'])) {
        return BodyArtApiResult.failure(_message(body) ?? 'Request failed.');
      }
      return BodyArtApiResult.success(body);
    } on SocketException {
      return const BodyArtApiResult.failure('No internet connection.');
    } on TimeoutException {
      return const BodyArtApiResult.failure(
          'The server took too long to answer.');
    } on http.ClientException catch (e) {
      return BodyArtApiResult.failure('Network error: ${e.message}');
    } catch (e) {
      debugPrint('❌ $label error: $e');
      return const BodyArtApiResult.failure('Request failed.');
    }
  }

  static bool _isFalse(dynamic s) =>
      s == false || s == 0 || '$s'.toLowerCase() == 'false';

  static String? _message(dynamic body) {
    if (body is! Map) return null;
    final m = body['message'] ?? body['error'] ?? body['msg'];
    if (m == null) return null;
    if (m is Map) return m.values.expand((v) => v is List ? v : [v]).join(' ');
    final t = m.toString().trim();
    return t.isEmpty ? null : t;
  }

  // ---------------- Response helpers ----------------

  /// Finds the list of rows in a response. Accepts a plain list,
  /// `{ "<key>": [...] }`, `{ "<key>": { "data": [...] } }` (Laravel
  /// paginator) and `{ "data": [...] }`.
  static List<Map<String, dynamic>> rows(dynamic body, List<String> keys) {
    List<Map<String, dynamic>> maps(List l) => l
        .whereType<Map>()
        .map((m) => Map<String, dynamic>.from(m))
        .toList();

    if (body is List) return maps(body);
    if (body is! Map) return [];

    for (final k in [...keys, 'data']) {
      final v = body[k];
      if (v is List) return maps(v);
      if (v is Map && v['data'] is List) return maps(v['data'] as List);
    }
    return [];
  }

  /// `last_page` from the response (top level, `pagination`, or the paginator).
  static int? lastPage(dynamic body, List<String> keys) {
    if (body is! Map) return null;
    int? read(dynamic m) => m is Map
        ? (m['last_page'] is int
            ? m['last_page'] as int
            : int.tryParse('${m['last_page'] ?? m['total_pages'] ?? ''}'))
        : null;

    return read(body) ??
        read(body['pagination']) ??
        read(body['meta']) ??
        keys.map((k) => read(body[k])).firstWhere((v) => v != null,
            orElse: () => null) ??
        read(body['data']);
  }

  /// Downloads every page of a paginated list.
  Future<BodyArtApiResult<List<Map<String, dynamic>>>> fetchAllPages(
    String path, {
    required String token,
    required List<String> keys,
    Map<String, String> extraQuery = const {},
    int perPage = 100,
    int maxPages = 200,
  }) async {
    final all = <Map<String, dynamic>>[];
    dynamic firstIdOfPage1;

    for (var page = 1; page <= maxPages; page++) {
      final res = await get(path, token: token, query: {
        ...extraQuery,
        'page': '$page',
        'per_page': '$perPage',
      });

      if (!res.isSuccess) {
        // Keep what we already have if a later page fails.
        return page == 1
            ? BodyArtApiResult.failure(res.message)
            : BodyArtApiResult.success(all);
      }

      final list = rows(res.data, keys);
      if (list.isEmpty) break;

      // Server ignoring "page" → it sends page 1 again; stop.
      if (page == 1) {
        firstIdOfPage1 = list.first['id'];
      } else if (list.first['id'] == firstIdOfPage1) {
        break;
      }

      all.addAll(list);

      final last = lastPage(res.data, keys);
      if (last != null) {
        if (page >= last) break;
      } else if (list.length < perPage) {
        break;
      }
    }
    return BodyArtApiResult.success(all);
  }
}

// ===========================================================================
// Permits
// ===========================================================================

class BuildingBodyArtPermitRepository {
  BuildingBodyArtPermitRepository({BuildingBodyArtHttp? http})
      : _http = http ?? BuildingBodyArtHttp();

  final BuildingBodyArtHttp _http;

  /// All Building permits (every page), deleted ones removed.
  Future<BodyArtApiResult<List<BodyArtPermitModel>>> fetchAll({
    required String token,
    int perPage = 100,
  }) async {
    final res = await _http.fetchAllPages(
      URLConstants.buildingBodyArtPermitList,
      token: token,
      keys: const ['permits', 'permit'],
      perPage: perPage,
    );
    if (!res.isSuccess) return BodyArtApiResult.failure(res.message);

    final permits = res.data!
        .map(BodyArtPermitModel.fromJson)
        .where((p) => p.id > 0 && !p.isDeleted)
        .toList();
    debugPrint('✅ Building Body Art permits: ${permits.length}');
    return BodyArtApiResult.success(permits);
  }
}

// ===========================================================================
// Sections
// ===========================================================================

class BuildingBodyArtSectionRepository {
  BuildingBodyArtSectionRepository({BuildingBodyArtHttp? http})
      : _http = http ?? BuildingBodyArtHttp();

  final BuildingBodyArtHttp _http;

  Future<BodyArtApiResult<List<BuildingBodyArtSectionModel>>> fetch({
    required String token,
  }) async {
    final res = await _http.get(URLConstants.buildingBodyArtSectionList,
        token: token);
    if (!res.isSuccess) return BodyArtApiResult.failure(res.message);

    final list = BuildingBodyArtHttp.rows(res.data, const ['sections', 'section'])
        .asMap()
        .entries
        .map((e) => BuildingBodyArtSectionModel.fromJson(e.value, sort: e.key))
        .where((s) => s.id > 0)
        .toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

    debugPrint('✅ Building Body Art sections: ${list.length}');
    return BodyArtApiResult.success(list);
  }
}

// ===========================================================================
// Items
// ===========================================================================

class BuildingBodyArtItemRepository {
  BuildingBodyArtItemRepository({BuildingBodyArtHttp? http})
      : _http = http ?? BuildingBodyArtHttp();

  final BuildingBodyArtHttp _http;

  /// Checklist items. Pass [sectionId] to get one section only.
  Future<BodyArtApiResult<List<BuildingBodyArtItemModel>>> fetch({
    required String token,
    int? sectionId,
  }) async {
    final res = await _http.get(
      URLConstants.buildingBodyArtItemList,
      token: token,
      query: sectionId == null ? null : {'section_id': '$sectionId'},
    );
    if (!res.isSuccess) return BodyArtApiResult.failure(res.message);

    final list = BuildingBodyArtHttp.rows(res.data, const ['items', 'item'])
        .asMap()
        .entries
        .map((e) => BuildingBodyArtItemModel.fromJson(e.value, sort: e.key))
        .where((i) => i.id > 0)
        .toList()
      ..sort((a, b) {
        final s = (a.sectionId ?? 0).compareTo(b.sectionId ?? 0);
        return s != 0 ? s : a.sortOrder.compareTo(b.sortOrder);
      });

    debugPrint('✅ Building Body Art items: ${list.length}');
    return BodyArtApiResult.success(list);
  }
}

// ===========================================================================
// Inspection schedules
// ===========================================================================

class BuildingBodyArtScheduleRepository {
  BuildingBodyArtScheduleRepository({BuildingBodyArtHttp? http})
      : _http = http ?? BuildingBodyArtHttp();

  final BuildingBodyArtHttp _http;

  /// All schedules (every page). Pass [inspectorId] to get one inspector's.
  Future<BodyArtApiResult<List<BuildingBodyArtScheduleModel>>> fetchAll({
    required String token,
    int? inspectorId,
    int perPage = 100,
  }) async {
    final res = await _http.fetchAllPages(
      URLConstants.buildingBodyArtSchedule,
      token: token,
      keys: const [
        'schedules',
        'inspection_schedules',
        'inspectionSchedules',
        'shedules',
      ],
      extraQuery: inspectorId == null ? const {} : {'inspector_id': '$inspectorId'},
      perPage: perPage,
    );
    if (!res.isSuccess) return BodyArtApiResult.failure(res.message);

    final list = res.data!
        .map(BuildingBodyArtScheduleModel.fromJson)
        .where((s) => s.id > 0)
        .toList();
    debugPrint('✅ Building Body Art schedules: ${list.length}');
    return BodyArtApiResult.success(list);
  }
}

// ===========================================================================
// Submit: POST /body-art/inspection
// ===========================================================================

class BuildingBodyArtInspectionSubmitRepository {
  BuildingBodyArtInspectionSubmitRepository({BuildingBodyArtHttp? http})
      : _http = http ?? BuildingBodyArtHttp();

  final BuildingBodyArtHttp _http;

  /// Building request (schedule_id … quincy_health_dept_sign + document).
  /// Pass the real `scheduleId` when started from a schedule (0 otherwise).
  Future<BodyArtApiResult<BodyArtInspectionResponse>> submitInspection(
    BuildingBodyArtInspectionRequest request, {
    required String token,
  }) async {
    final res = await _http.post(
      URLConstants.buildingBodyArtInspection,
      token: token,
      body: request.toJson(),
    );
    if (!res.isSuccess) return BodyArtApiResult.failure(res.message);

    final data = res.data;
    if (data is! Map) {
      return const BodyArtApiResult.failure('Invalid server response.');
    }
    final parsed =
        BodyArtInspectionResponse.fromJson(Map<String, dynamic>.from(data));
    if (!parsed.status) {
      return BodyArtApiResult.failure(
          parsed.message ?? 'Inspection was not saved.');
    }
    if (parsed.inspectionId == null) {
      return const BodyArtApiResult.failure(
          'The server did not return an inspection id.');
    }
    return BodyArtApiResult.success(parsed);
  }
}

// ===========================================================================
// Submit: POST /body-art/inspection-item
// ===========================================================================

class BuildingBodyArtItemSubmitRepository {
  BuildingBodyArtItemSubmitRepository({BuildingBodyArtHttp? http})
      : _http = http ?? BuildingBodyArtHttp();

  final BuildingBodyArtHttp _http;

  /// Request body. Change only this if the API wants e.g. `{ "items": [...] }`.
  static Object buildBody(List<BodyArtInspectionItemRequest> items) =>
      items.map((i) => i.toJson()).toList();

  Future<BodyArtApiResult<BodyArtInspectionItemResponse>> submitItems({
    required List<BodyArtInspectionItemRequest> items,
    required String token,
  }) async {
    // Nothing answered → nothing to send.
    if (items.isEmpty) {
      return const BodyArtApiResult.success(
          BodyArtInspectionItemResponse(status: true));
    }

    final res = await _http.post(
      URLConstants.buildingBodyArtItemListSubmit,
      token: token,
      body: buildBody(items),
    );
    if (!res.isSuccess) return BodyArtApiResult.failure(res.message);

    final data = res.data;
    if (data is! Map) {
      // Some servers answer with a bare list / true.
      return const BodyArtApiResult.success(
          BodyArtInspectionItemResponse(status: true));
    }
    final parsed =
        BodyArtInspectionItemResponse.fromJson(Map<String, dynamic>.from(data));
    return parsed.status
        ? BodyArtApiResult.success(parsed)
        : BodyArtApiResult.failure(parsed.message ?? 'Items were not saved.');
  }
}

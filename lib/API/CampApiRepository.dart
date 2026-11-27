import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/HTTPS/apiConstants.dart';
import 'package:quincy/Inspections/Camp/Model/CampChecklistModel.dart';
import 'package:quincy/Inspections/Camp/Model/CampJson.dart';
import 'package:quincy/Inspections/Camp/Model/CampPermitModel.dart';
import 'package:quincy/Inspections/Camp/Model/CampSubmitModel.dart';
import 'package:quincy/Inspections/Camp/Schedule/Model/CampInspectionScheduleModel.dart';

/// Thrown for any Camp API failure; [message] is safe to show to the user.
class CampApiException implements Exception {
  final String message;
  final int? statusCode;
  const CampApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

/// All Nursing → Camp APIs (parsing included).
///
///   GET  /camp/get-permit-list-by-pagination
///   GET  /camp/sections-list
///   GET  /camp/items-list
///   GET  /camp/get-inspection-shedules-by-pagination
///   POST /camp/inspection
///   POST /camp/inspection-item
///
/// Responses: {"status": true, "permits" | "sections" | "items" |
/// "schedules": [ … ]}. A {"status": false, "message"} body is an error.
class CampApiRepository {
  static const Duration _timeout = Duration(seconds: 60);

  /// Safety stop for a server that never stops paging.
  static const int _maxPages = 500;

  // ---------------------------------------------------------------- http

  Future<Map<String, String>> _headers({String? token}) async {
    final t = token ?? await DBManager.instance.getAccessToken();
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (t != null && t.isNotEmpty) 'Authorization': 'Bearer $t',
    };
  }

  Uri _uri(String path, [Map<String, String>? query]) {
    final p = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('${URLConstants.baseUrl}$p');
    return query == null
        ? uri
        : uri.replace(queryParameters: {...uri.queryParameters, ...query});
  }

  Future<dynamic> _get(String path, {Map<String, String>? query}) async {
    final uri = _uri(path, query);
    return _send(() async => http.get(uri, headers: await _headers()), uri);
  }

  Future<dynamic> _post(String path, Object body, {String? token}) async {
    final uri = _uri(path);
    return _send(
      () async => http.post(
        uri,
        headers: await _headers(token: token),
        body: jsonEncode(body),
      ),
      uri,
    );
  }

  Future<dynamic> _send(
      Future<http.Response> Function() call, Uri uri) async {
    final http.Response res;
    try {
      res = await call().timeout(_timeout);
    } on SocketException {
      throw const CampApiException(
          'No internet connection. Please check your network.');
    } on TimeoutException {
      throw const CampApiException('The server took too long to respond.');
    } on http.ClientException catch (e) {
      throw CampApiException('Network error: ${e.message}');
    }

    dynamic json;
    try {
      json = res.body.isEmpty ? null : jsonDecode(res.body);
    } on FormatException {
      json = null;
    }

    if (res.statusCode >= 200 && res.statusCode < 300) {
      // Some APIs return 200 with {"status": false, "message": "..."}
      if (json is Map && (json['status'] == false || json['success'] == false)) {
        throw CampApiException(_message(json) ?? 'Request failed.',
            statusCode: res.statusCode);
      }
      if (json == null && res.body.isNotEmpty) {
        throw CampApiException('Invalid response from the server.',
            statusCode: res.statusCode);
      }
      return json;
    }

    debugPrint('❌ ${res.statusCode} $uri\n${res.body}');
    if (res.statusCode == 401) {
      throw CampApiException('Session expired. Please log in again.',
          statusCode: res.statusCode);
    }
    throw CampApiException(
      _message(json) ?? 'Server error (${res.statusCode}).',
      statusCode: res.statusCode,
    );
  }

  /// "message" or the first validation error.
  String? _message(dynamic json) {
    if (json is! Map) return null;
    final errors = json['errors'];
    if (errors is Map && errors.isNotEmpty) {
      final first = errors.values.first;
      if (first is List && first.isNotEmpty) return first.first.toString();
      if (first != null) return first.toString();
    }
    final m = json['message'] ?? json['error'];
    return m?.toString();
  }

  // ---------------------------------------------------------------- parsing

  /// Finds the list of rows in any of the usual response shapes.
  static List<Map<String, dynamic>> extractList(dynamic json,
      {List<String> keys = const []}) {
    List<Map<String, dynamic>> asRows(List l) => [
          for (final e in l)
            if (e is Map) Map<String, dynamic>.from(e),
        ];

    if (json is List) return asRows(json);
    if (json is! Map) return const [];

    for (final k in [...keys, 'data', 'result', 'results', 'list', 'items']) {
      final v = json[k];
      if (v is List) return asRows(v);
      if (v is Map) {
        final inner = extractList(v, keys: keys);
        if (inner.isNotEmpty) return inner;
      }
    }
    // Last resort: the first list value in the object
    for (final v in json.values) {
      if (v is List && v.isNotEmpty && v.first is Map) return asRows(v);
    }
    return const [];
  }

  /// Safety: ids already downloaded (stops when a page repeats itself,
  /// i.e. the server ignored the paging parameter).
  static List<Map<String, dynamic>> _onlyNew(
      List<Map<String, dynamic>> rows, Set<int> seen) {
    final fresh = <Map<String, dynamic>>[];
    for (final r in rows) {
      final id = CampJson.integer(r, ['id']);
      if (id == null || seen.add(id)) fresh.add(r);
    }
    return fresh;
  }

  // ---------------------------------------------------------------- permits

  /// Permits come in batches: the response carries "last_permit_id", which
  /// is sent back to get the next batch. Stops on an empty / repeated batch.
  ///
  ///   GET /camp/get-permit-list-by-pagination?last_permit_id=0
  ///   → {"status": true, "last_permit_id": 25, "permits": [ … ]}
  Future<List<CampPermitModel>> fetchPermits({
    void Function(int fetched)? onProgress,
  }) async {
    final all = <Map<String, dynamic>>[];
    final seen = <int>{};
    var lastId = 0;

    for (var page = 0; page < _maxPages; page++) {
      final json = await _get(
        URLConstants.nursingCampPermitList,
        query: {'last_permit_id': '$lastId'},
      );
      final fresh = _onlyNew(extractList(json, keys: const ['permits']), seen);
      if (fresh.isEmpty) break;
      all.addAll(fresh);
      onProgress?.call(all.length);

      // Next cursor: last_permit_id from the response, else the biggest id
      var next = json is Map
          ? CampJson.integer(
                  Map<String, dynamic>.from(json), ['last_permit_id']) ??
              0
          : 0;
      if (next <= lastId) {
        for (final r in fresh) {
          final id = CampJson.integer(r, ['id']) ?? 0;
          if (id > next) next = id;
        }
      }
      if (next <= lastId) break;
      lastId = next;
    }

    return all
        .map(CampPermitModel.fromJson)
        .where((p) => p.id > 0)
        .toList();
  }

  // ---------------------------------------------------------------- checklist

  /// GET /camp/sections-list + GET /camp/items-list (in parallel).
  Future<CampChecklistData> fetchChecklist() async {
    final results = await Future.wait([
      _get(URLConstants.nursingCampSectionList),
      _get(URLConstants.nursingCampItemList),
    ]);

    final sections = extractList(results[0], keys: const ['sections'])
        .map(CampSectionModel.fromJson)
        .where((s) => s.id > 0)
        .toList();
    final items = extractList(results[1], keys: const ['items'])
        .map(CampItemModel.fromJson)
        .where((i) => i.id > 0)
        .toList();

    debugPrint('🏕️ Camp checklist: ${sections.length} sections, '
        '${items.length} items');
    return CampChecklistData(sections, items);
  }

  // ---------------------------------------------------------------- schedules

  /// GET /camp/get-inspection-shedules-by-pagination?page=1,2,…
  /// → {"status": true, "schedules": [ … ]}. Stops on an empty or
  /// repeated page.
  Future<List<CampInspectionScheduleModel>> fetchSchedules({
    void Function(int fetched)? onProgress,
  }) async {
    final all = <Map<String, dynamic>>[];
    final seen = <int>{};
    for (var page = 1; page <= _maxPages; page++) {
      final json = await _get(
        URLConstants.nursingCampInspectionSchedule,
        query: {'page': '$page'},
      );
      final fresh =
          _onlyNew(extractList(json, keys: const ['schedules']), seen);
      if (fresh.isEmpty) break;
      all.addAll(fresh);
      onProgress?.call(all.length);
    }
    return all
        .map(CampInspectionScheduleModel.fromJson)
        .where((s) => s.id > 0)
        .toList();
  }

  // ---------------------------------------------------------------- submit

  /// POST /camp/inspection
  /// → {"status": true, "inspectionID": 150, "permit_id": 101}
  Future<CampApiResult<int>> submitInspection(
    CampInspectionRequest request, {
    required String token,
  }) async {
    _printJson(
      '📤 POST ${URLConstants.baseUrl}${URLConstants.nursingCampInspection}',
      request.toJson(),
    );
    try {
      final json = await _post(
        URLConstants.nursingCampInspection,
        request.toJson(),
        token: token,
      );
      _printJson('📥 RESPONSE ${URLConstants.nursingCampInspection}', json);

      if (json is! Map) {
        return const CampApiResult.failure('Invalid response from the server.');
      }
      final res =
          CampInspectionResponse.fromJson(Map<String, dynamic>.from(json));

      if (!res.status) {
        return CampApiResult.failure(res.message ?? 'Submission failed.');
      }
      if (!res.hasId) {
        return const CampApiResult.failure(
            'Server did not return an inspection ID.');
      }
      return CampApiResult.success(res.inspectionId!);
    } on CampApiException catch (e) {
      return CampApiResult.failure(e.message);
    } catch (e) {
      debugPrint('❌ Camp submit inspection error: $e');
      return const CampApiResult.failure('Could not submit the inspection.');
    }
  }

  /// Body of POST /camp/inspection-item: a JSON ARRAY of items
  /// (each row already carries "inspection_id"). Also used for the log.
  static List<Map<String, dynamic>> buildItemsBody(
          List<CampInspectionItemRequest> items) =>
      items.map((e) => e.toJson()).toList();

  /// POST /camp/inspection-item with every answered item.
  /// [serverInspectionId] is only used in the log (it is inside each row).
  Future<CampApiResult<void>> submitItems({
    required int serverInspectionId,
    required List<CampInspectionItemRequest> items,
    required String token,
  }) async {
    if (items.isEmpty) return const CampApiResult.success();

    final body = buildItemsBody(items);
    _printJson(
      '📤 POST ${URLConstants.baseUrl}${URLConstants.nursingCampItemListSubmit} '
      '(inspection $serverInspectionId, ${items.length} items)',
      body,
    );

    try {
      final json = await _post(
        URLConstants.nursingCampItemListSubmit,
        body,
        token: token,
      );
      _printJson('📥 RESPONSE ${URLConstants.nursingCampItemListSubmit}', json);
      return const CampApiResult.success();
    } on CampApiException catch (e) {
      debugPrint('❌ ${URLConstants.nursingCampItemListSubmit} '
          '(${e.statusCode}): ${e.message}');
      return CampApiResult.failure(e.message);
    } catch (e) {
      debugPrint('❌ Camp submit items error: $e');
      return const CampApiResult.failure('Could not submit the items.');
    }
  }

  // ---------------------------------------------------------------- log

  /// true  → print the full base64 of images / signature (very long!)
  /// false → print "<base64 12345 chars: …>" instead
  static const bool _printFullBase64 = false;

  /// Pretty JSON in the console, split into 800-char chunks so long bodies
  /// are not cut off (debug builds only).
  void _printJson(String title, Object? json) {
    if (!kDebugMode) return;

    Object? shorten(Object? v) {
      if (v is Map) {
        return {for (final e in v.entries) '${e.key}': shorten(e.value)};
      }
      if (v is List) return v.map(shorten).toList();
      if (!_printFullBase64 && v is String && v.length > 200) {
        return '<base64 ${v.length} chars: ${v.substring(0, 30)}…>';
      }
      return v;
    }

    try {
      final pretty = const JsonEncoder.withIndent('  ').convert(shorten(json));
      debugPrint(title);
      for (var i = 0; i < pretty.length; i += 800) {
        debugPrint(pretty.substring(i, (i + 800).clamp(0, pretty.length)));
      }
    } catch (e) {
      debugPrint('⚠️ Could not print $title: $e');
    }
  }
}
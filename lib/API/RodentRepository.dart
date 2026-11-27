import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/HTTPS/apiConstants.dart';
import 'package:quincy/Inspections/Rodent/Model/RodentModels.dart';
import 'package:quincy/Inspections/Rodent/Model/RodentSubmitModels.dart';

/// Result of one Rodent API call.
class RodentApiResult<T> {
  final T? data;
  final String? error;
  final bool isOffline;
  final int? statusCode;

  const RodentApiResult._({
    this.data,
    this.error,
    this.isOffline = false,
    this.statusCode,
  });

  factory RodentApiResult.success(T data) => RodentApiResult._(data: data);

  factory RodentApiResult.failure(String error,
          {bool isOffline = false, int? statusCode}) =>
      RodentApiResult._(
          error: error, isOffline: isOffline, statusCode: statusCode);

  bool get isSuccess => error == null && data != null;

  RodentApiResult<R> cast<R>() => RodentApiResult<R>._(
      error: error, isOffline: isOffline, statusCode: statusCode);
}

/// Every Rodent endpoint of [URLConstants]:
///
/// GET  rodentPermitList          → complaints (paged)
/// GET  rodentSectionList         → sections
/// GET  rodentSectionItemList     → items
/// GET  rodentInspectionSchedule  → schedules (paged)
/// POST rodentInspection          → Establishment + Final Submit, returns id
/// POST rodentItemListSubmit      → array of item answers
class RodentRepository {
  RodentRepository({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  // ---- Paging ----
  // The list APIs return { …, "max_complaint_id": 21, "complaints": [...] }.
  // The next page is asked for with the last id received. If the server
  // ignores the parameter and returns everything, the loop still stops (no
  // new ids). Change the names here if the backend uses different ones.
  static const String complaintCursorParam = 'last_complaint_id';
  static const String scheduleCursorParam = 'last_schedule_id';
  static const int _maxPages = 500;

  static const Duration _getTimeout = Duration(seconds: 45);
  static const Duration _postTimeout = Duration(seconds: 120);

  /// Item answers are sent in batches of about this many bytes (photos are
  /// base64), so a large inspection is not one huge request.
  static const int itemBatchBytes = 6 * 1024 * 1024;

  // =====================================================================
  // HTTP helpers
  // =====================================================================

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = URLConstants.baseUrl;
    final joined = base.endsWith('/') && path.startsWith('/')
        ? '$base${path.substring(1)}'
        : (base.endsWith('/') || path.startsWith('/'))
            ? '$base$path'
            : '$base/$path';
    final uri = Uri.parse(joined);
    return (query == null || query.isEmpty)
        ? uri
        : uri.replace(queryParameters: {...uri.queryParameters, ...query});
  }

  Future<String?> _token() async {
    final t = await DBManager.instance.getAccessToken();
    return (t == null || t.trim().isEmpty) ? null : t.trim();
  }

  Map<String, String> _headers(String token, {bool json = false}) => {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
        if (json) 'Content-Type': 'application/json',
      };

  String _messageOf(dynamic body, int code) {
    if (body is Map) {
      final m = body['message'] ?? body['error'] ?? body['msg'];
      if (m != null && '$m'.trim().isNotEmpty) return '$m';
      final errors = body['errors'];
      if (errors is Map && errors.isNotEmpty) {
        final first = errors.values.first;
        return first is List && first.isNotEmpty ? '${first.first}' : '$first';
      }
    }
    if (code == 401) return 'Session expired. Please log in again.';
    return 'Server error ($code).';
  }

  /// `status` of a JSON body: true / false, or null when it has none.
  /// Accepts true, 1, "true", "1" (and the false forms).
  static bool? _statusOf(dynamic body) {
    if (body is! Map || !body.containsKey('status')) return null;
    final s = body['status'];
    if (s is bool) return s;
    final t = '$s'.trim().toLowerCase();
    if (t == 'true' || t == '1') return true;
    if (t == 'false' || t == '0') return false;
    return null;
  }

  /// Sends the request and decodes JSON.
  /// - Body has "status": it decides. The backend sometimes sends a wrong
  ///   HTTP code (e.g. 404 with "status": true after a good save), and a
  ///   `"status": false` body is an error even with HTTP 200.
  /// - No "status" in the body: the HTTP code decides.
  /// - 401 is always an error.
  Future<RodentApiResult<dynamic>> _send(
      Future<http.Response> Function() call, Duration timeout) async {
    try {
      final res = await call().timeout(timeout);
      if (kDebugMode) {
        final b = res.body.length > 500
            ? '${res.body.substring(0, 500)}…'
            : res.body;
        debugPrint('🐀 ${res.request?.method} ${res.request?.url}');
        debugPrint('🐀 HTTP ${res.statusCode}');
        debugPrint('🐀 BODY $b');
      }
      dynamic body;
      try {
        body = res.body.isEmpty ? null : jsonDecode(res.body);
      } catch (_) {
        body = null;
      }
      final okCode = res.statusCode >= 200 && res.statusCode < 300;
      final status = _statusOf(body);
      final ok = res.statusCode != 401 && (status ?? okCode);

      if (ok && !okCode) {
        debugPrint('⚠️ Rodent API: HTTP ${res.statusCode} but "status": true '
            '→ treated as success (${res.request?.url})');
      }

      if (ok) return RodentApiResult.success(body ?? {});
      return RodentApiResult.failure(_messageOf(body, res.statusCode),
          statusCode: res.statusCode);
    } on SocketException {
      return RodentApiResult.failure('No internet connection.',
          isOffline: true);
    } on TimeoutException {
      return RodentApiResult.failure('The server took too long to answer.',
          isOffline: true);
    } on http.ClientException catch (e) {
      return RodentApiResult.failure('Network error: ${e.message}',
          isOffline: true);
    } catch (e) {
      debugPrint('❌ Rodent API error: $e');
      return RodentApiResult.failure('Something went wrong: $e');
    }
  }

  Future<RodentApiResult<dynamic>> _get(String path,
      {Map<String, String>? query}) async {
    final token = await _token();
    if (token == null) {
      return RodentApiResult.failure('Session expired. Please log in again.',
          statusCode: 401);
    }
    return _send(() => _client.get(_uri(path, query), headers: _headers(token)),
        _getTimeout);
  }

  Future<RodentApiResult<dynamic>> _post(String path, Object body,
          {required String token}) =>
      _send(
        () => _client.post(_uri(path),
            headers: _headers(token, json: true), body: jsonEncode(body)),
        _postTimeout,
      );

  /// First list found under one of [keys] (also inside "data").
  static List<Map<String, dynamic>> _listOf(dynamic body, List<String> keys) {
    dynamic found;
    if (body is List) {
      found = body;
    } else if (body is Map) {
      for (final k in keys) {
        if (body[k] is List) {
          found = body[k];
          break;
        }
      }
      final data = body['data'];
      if (found == null && data is List) found = data;
      if (found == null && data is Map) {
        for (final k in [...keys, 'data']) {
          if (data[k] is List) {
            found = data[k];
            break;
          }
        }
      }
    }
    return found is List
        ? found
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
        : const [];
  }

  static int? _int(dynamic v) => v is int ? v : int.tryParse('${v ?? ''}');

  /// Id-cursor paging shared by complaints and schedules. Any failed page
  /// fails the whole download, so a partial list never replaces the saved
  /// one.
  Future<RodentApiResult<List<Map<String, dynamic>>>> _fetchAllPages({
    required String path,
    required String cursorParam,
    required List<String> listKeys,
    required List<String> maxIdKeys,
    void Function(int count)? onProgress,
  }) async {
    final byId = <int, Map<String, dynamic>>{};
    var cursor = 0;

    for (var page = 0; page < _maxPages; page++) {
      final res = await _get(path, query: {cursorParam: '$cursor'});
      if (!res.isSuccess) return res.cast();
      final rows = _listOf(res.data, listKeys);
      var newest = cursor;
      var added = 0;
      for (final r in rows) {
        final id = _int(r['id']) ?? 0;
        if (id <= 0 || byId.containsKey(id)) continue;
        byId[id] = r;
        added++;
        if (id > newest) newest = id;
      }
      onProgress?.call(byId.length);

      int? maxId;
      if (res.data is Map) {
        for (final k in maxIdKeys) {
          maxId ??= _int((res.data as Map)[k]);
        }
      }
      final reachedMax = maxId != null && maxId > 0 && newest >= maxId;
      if (added == 0 || reachedMax || newest == cursor) break;
      cursor = newest;
    }
    return RodentApiResult.success(byId.values.toList());
  }

  // =====================================================================
  // GET
  // =====================================================================

  Future<RodentApiResult<List<RodentComplaintModel>>> fetchComplaints(
      {void Function(int count)? onProgress}) async {
    final res = await _fetchAllPages(
      path: URLConstants.rodentPermitList,
      cursorParam: complaintCursorParam,
      listKeys: const ['complaints', 'complaint'],
      maxIdKeys: const ['max_complaint_id', 'last_complaint_id'],
      onProgress: onProgress,
    );
    if (!res.isSuccess) return res.cast();
    return RodentApiResult.success(
        res.data!.map(RodentComplaintModel.fromJson).toList());
  }

  Future<RodentApiResult<List<RodentScheduleModel>>> fetchSchedules(
      {void Function(int count)? onProgress}) async {
    final res = await _fetchAllPages(
      path: URLConstants.rodentInspectionSchedule,
      cursorParam: scheduleCursorParam,
      // { "max_schedule_id": 8, "schedule": [ ... ] }
      listKeys: const ['schedule', 'schedules'],
      maxIdKeys: const ['max_schedule_id', 'last_schedule_id'],
      onProgress: onProgress,
    );
    if (!res.isSuccess) return res.cast();
    return RodentApiResult.success(
        res.data!.map(RodentScheduleModel.fromJson).toList());
  }

  Future<RodentApiResult<List<RodentSectionModel>>> fetchSections() async {
    final res = await _get(URLConstants.rodentSectionList);
    if (!res.isSuccess) return res.cast();
    // { "status": true, "items": [ { "id": 1, "parent_id": "",
    //   "name": "ARS INDICATORS", "status": "1", "deleted_at": null } ] }
    return RodentApiResult.success(
        _listOf(res.data, const ['items', 'sections'])
            .where(_notDeleted)
            .map(RodentSectionModel.fromJson)
            .toList());
  }

  Future<RodentApiResult<List<RodentItemModel>>> fetchItems() async {
    final res = await _get(URLConstants.rodentSectionItemList);
    if (!res.isSuccess) return res.cast();
    // { "status": true, "data": [ { "id": 3, "parent_id": "1",
    //   "name": "Fresh droppings", "status": "1", ... } ] }
    // parent_id = the section id.
    return RodentApiResult.success(_listOf(res.data, const ['data', 'items'])
        .where(_notDeleted)
        .map(RodentItemModel.fromJson)
        .where((i) => i.id > 0 && i.sectionId > 0)
        .toList());
  }

  static bool _notDeleted(Map<String, dynamic> r) {
    final d = r['deleted_at'];
    return d == null || d.toString().trim().isEmpty;
  }

  // =====================================================================
  // POST
  // =====================================================================

  /// POST /rodent/inspection → the new inspection's server id
  /// ({ "status": true, "inspectionID": 101 }).
  Future<RodentApiResult<int>> submitInspection(
    RodentInspectionRequest request, {
    required String token,
  }) async {
    final res = await _post(URLConstants.rodentInspection, request.toJson(),
        token: token);
    if (!res.isSuccess) return res.cast();

    final body = res.data;
    int? id;
    if (body is Map) {
      final data = body['data'];
      id = _int(body['inspectionID']) ??
          _int(body['inspection_id']) ??
          (data is Map ? _int(data['inspectionID']) ?? _int(data['id']) : null) ??
          _int(body['id']);
    }
    if (id == null || id <= 0) {
      return RodentApiResult.failure(
          'The server did not return an inspection id.');
    }
    return RodentApiResult.success(id);
  }

  static List<Map<String, dynamic>> buildItemsBody(
          List<RodentInspectionItemRequest> items) =>
      items.map((e) => e.toJson()).toList();

  /// Splits [items] into batches of about [itemBatchBytes].
  static List<List<RodentInspectionItemRequest>> batchItems(
      List<RodentInspectionItemRequest> items) {
    final batches = <List<RodentInspectionItemRequest>>[];
    var current = <RodentInspectionItemRequest>[];
    var size = 0;
    for (final i in items) {
      final s = i.approxBytes;
      if (current.isNotEmpty && size + s > itemBatchBytes) {
        batches.add(current);
        current = [];
        size = 0;
      }
      current.add(i);
      size += s;
    }
    if (current.isNotEmpty) batches.add(current);
    return batches;
  }

  /// POST /rodent/inspection-item (one batch).
  Future<RodentApiResult<bool>> submitItems({
    required List<RodentInspectionItemRequest> items,
    required String token,
  }) async {
    if (items.isEmpty) return RodentApiResult.success(true);
    if (kDebugMode) debugPrint('🐀 Submitting ${items.length} item(s)');
    final res = await _post(
        URLConstants.rodentItemListSubmit, buildItemsBody(items),
        token: token);
    if (!res.isSuccess) return res.cast();
    return RodentApiResult.success(true);
  }
}
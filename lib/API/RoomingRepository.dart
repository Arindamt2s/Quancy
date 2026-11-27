import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/HTTPS/apiConstants.dart';
import 'package:quincy/Inspections/Rooming/Model/RoomingChecklistModels.dart';
import 'package:quincy/Inspections/Rooming/Model/RoomingPermitModel.dart';
import 'package:quincy/Inspections/Rooming/Model/RoomingSubmitModels.dart';
import 'package:quincy/Inspections/Rooming/Schedule/Model/RoomingInspectionScheduleModel.dart';

/// Result of one Rooming API call.
class RoomingApiResult<T> {
  final T? data;
  final String? error;
  final bool isOffline;
  final int? statusCode;

  const RoomingApiResult._({
    this.data,
    this.error,
    this.isOffline = false,
    this.statusCode,
  });

  factory RoomingApiResult.success(T data) => RoomingApiResult._(data: data);

  factory RoomingApiResult.failure(String error,
          {bool isOffline = false, int? statusCode}) =>
      RoomingApiResult._(
          error: error, isOffline: isOffline, statusCode: statusCode);

  bool get isSuccess => error == null && data != null;

  RoomingApiResult<R> cast<R>() => RoomingApiResult<R>._(
      error: error, isOffline: isOffline, statusCode: statusCode);
}

/// Every Rooming endpoint of [URLConstants]:
///
/// GET  roomingPermitList          → permits (paged)
/// GET  roomingSectionList         → sections
/// GET  roomingSectionItemList     → items
/// GET  roomingInspectionSchedule  → schedules (paged)
/// POST roomingInspection          → Establishment + Final Submit, returns id
/// POST roomingItemListSubmit      → array of item answers
class RoomingRepository {
  RoomingRepository({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  // ---- Paging ----
  // The list APIs return { …, "max_permit_id": 1234, "permits": [...] }.
  // The next page is asked for with the last id received. If the server
  // ignores the parameter and returns everything, the loop still stops (no
  // new ids). Change the names here if the backend uses different ones.
  static const String permitCursorParam = 'last_permit_id';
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
  /// - Body has "status": it decides (a wrong HTTP code with
  ///   "status": true is a success; "status": false is an error even
  ///   with HTTP 200).
  /// - No "status" in the body: the HTTP code decides.
  /// - 401 is always an error.
  Future<RoomingApiResult<dynamic>> _send(
      Future<http.Response> Function() call, Duration timeout) async {
    try {
      final res = await call().timeout(timeout);
      if (kDebugMode) {
        final b = res.body.length > 500
            ? '${res.body.substring(0, 500)}…'
            : res.body;
        debugPrint('🏠 ${res.request?.method} ${res.request?.url}');
        debugPrint('🏠 HTTP ${res.statusCode}');
        debugPrint('🏠 BODY $b');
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
        debugPrint('⚠️ Rooming API: HTTP ${res.statusCode} but "status": true '
            '→ treated as success (${res.request?.url})');
      }
      if (ok) return RoomingApiResult.success(body ?? {});
      return RoomingApiResult.failure(_messageOf(body, res.statusCode),
          statusCode: res.statusCode);
    } on SocketException {
      return RoomingApiResult.failure('No internet connection.',
          isOffline: true);
    } on TimeoutException {
      return RoomingApiResult.failure('The server took too long to answer.',
          isOffline: true);
    } on http.ClientException catch (e) {
      return RoomingApiResult.failure('Network error: ${e.message}',
          isOffline: true);
    } catch (e) {
      debugPrint('❌ Rooming API error: $e');
      return RoomingApiResult.failure('Something went wrong: $e');
    }
  }

  Future<RoomingApiResult<dynamic>> _get(String path,
      {Map<String, String>? query}) async {
    final token = await _token();
    if (token == null) {
      return RoomingApiResult.failure('Session expired. Please log in again.',
          statusCode: 401);
    }
    return _send(() => _client.get(_uri(path, query), headers: _headers(token)),
        _getTimeout);
  }

  Future<RoomingApiResult<dynamic>> _post(String path, Object body,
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

  static bool _notDeleted(Map<String, dynamic> r) {
    final d = r['deleted_at'];
    return d == null || d.toString().trim().isEmpty;
  }

  /// Id-cursor paging shared by permits and schedules. Any failed page
  /// fails the whole download, so a partial list never replaces the saved
  /// one.
  Future<RoomingApiResult<List<Map<String, dynamic>>>> _fetchAllPages({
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
    return RoomingApiResult.success(byId.values.toList());
  }

  // =====================================================================
  // GET
  // =====================================================================

  Future<RoomingApiResult<List<RoomingPermitModel>>> fetchPermits(
      {void Function(int count)? onProgress}) async {
    final res = await _fetchAllPages(
      path: URLConstants.roomingPermitList,
      cursorParam: permitCursorParam,
      listKeys: const ['permits', 'permit'],
      maxIdKeys: const ['max_permit_id', 'last_permit_id'],
      onProgress: onProgress,
    );
    if (!res.isSuccess) return res.cast();
    return RoomingApiResult.success(res.data!
        .map(RoomingPermitModel.fromJson)
        .where((p) => p.id > 0)
        .toList());
  }

  Future<RoomingApiResult<List<RoomingInspectionScheduleModel>>> fetchSchedules(
      {void Function(int count)? onProgress}) async {
    final res = await _fetchAllPages(
      path: URLConstants.roomingInspectionSchedule,
      cursorParam: scheduleCursorParam,
      listKeys: const ['schedule', 'schedules', 'inspection_schedules'],
      maxIdKeys: const ['max_schedule_id', 'last_schedule_id'],
      onProgress: onProgress,
    );
    if (!res.isSuccess) return res.cast();
    return RoomingApiResult.success(
        res.data!.map(RoomingInspectionScheduleModel.fromJson).toList());
  }

  /// { "status": true, "sections": [ { "id": 1, "name": "BATHROOM",
  ///   "status": "Active", "max": 5, ... } ] }
  Future<RoomingApiResult<List<RoomingSectionModel>>> fetchSections() async {
    final res = await _get(URLConstants.roomingSectionList);
    if (!res.isSuccess) return res.cast();
    return RoomingApiResult.success(
        _listOf(res.data, const ['sections', 'items'])
            .where(_notDeleted)
            .map(RoomingSectionModel.fromJson)
            .where((s) => s.id > 0 && s.status == 1)
            .toList());
  }

  /// { "status": true, "items": [ { "id": 1, "rooming_section_id": 1,
  ///   "code": "110(B)(1)", "name": "...", "status": "Active", ... } ] }
  Future<RoomingApiResult<List<RoomingItemModel>>> fetchItems() async {
    final res = await _get(URLConstants.roomingSectionItemList);
    if (!res.isSuccess) return res.cast();
    return RoomingApiResult.success(_listOf(res.data, const ['items', 'data'])
        .where(_notDeleted)
        .map(RoomingItemModel.fromJson)
        .where((i) => i.id > 0 && i.sectionId > 0 && i.status == 1)
        .toList());
  }

  // =====================================================================
  // POST
  // =====================================================================

  /// POST /rooming/inspection → the new inspection's server id
  /// ({ "status": true, "inspectionID": 101 }).
  Future<RoomingApiResult<int>> submitInspection(
    RoomingInspectionRequest request, {
    required String token,
  }) async {
    final res = await _post(URLConstants.roomingInspection, request.toJson(),
        token: token);
    if (!res.isSuccess) return res.cast();

    final body = res.data;
    int? id;
    if (body is Map) {
      final data = body['data'];
      id = _int(body['inspectionID']) ??
          _int(body['inspection_id']) ??
          _int(body['inspectionId']) ??
          (data is Map
              ? _int(data['inspectionID']) ??
                  _int(data['inspection_id']) ??
                  _int(data['id'])
              : null) ??
          _int(body['id']);
    }
    if (id == null || id <= 0) {
      return RoomingApiResult.failure(
          'The server did not return an inspection id.');
    }
    return RoomingApiResult.success(id);
  }

  static List<Map<String, dynamic>> buildItemsBody(
          List<RoomingInspectionItemRequest> items) =>
      items.map((e) => e.toJson()).toList();

  /// Splits [items] into batches of about [itemBatchBytes].
  static List<List<RoomingInspectionItemRequest>> batchItems(
      List<RoomingInspectionItemRequest> items) {
    final batches = <List<RoomingInspectionItemRequest>>[];
    var current = <RoomingInspectionItemRequest>[];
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

  /// POST /rooming/inspection-item (one batch).
  Future<RoomingApiResult<bool>> submitItems({
    required List<RoomingInspectionItemRequest> items,
    required String token,
  }) async {
    if (items.isEmpty) return RoomingApiResult.success(true);
    final res = await _post(
        URLConstants.roomingItemListSubmit, buildItemsBody(items),
        token: token);
    if (!res.isSuccess) return res.cast();
    return RoomingApiResult.success(true);
  }
}

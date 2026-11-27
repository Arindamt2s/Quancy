import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/HTTPS/apiConstants.dart';
import 'package:quincy/Inspections/Housing/Model/HousingChecklistModels.dart';
import 'package:quincy/Inspections/Housing/Model/HousingPermitModel.dart';
import 'package:quincy/Inspections/Housing/Model/HousingSubmitModels.dart';
import 'package:quincy/Inspections/Housing/Schedule/Model/HousingInspectionScheduleModel.dart';

/// Result of one Housing API call.
class HousingApiResult<T> {
  final T? data;
  final String? error;
  final bool isOffline;
  final int? statusCode;

  const HousingApiResult._({
    this.data,
    this.error,
    this.isOffline = false,
    this.statusCode,
  });

  factory HousingApiResult.success(T data) => HousingApiResult._(data: data);

  factory HousingApiResult.failure(String error,
          {bool isOffline = false, int? statusCode}) =>
      HousingApiResult._(
          error: error, isOffline: isOffline, statusCode: statusCode);

  bool get isSuccess => error == null && data != null;

  HousingApiResult<R> cast<R>() => HousingApiResult<R>._(
      error: error, isOffline: isOffline, statusCode: statusCode);
}

/// Every Housing endpoint of [URLConstants]:
///
/// GET  housingPermitList          → complaints (paged)
/// GET  housingSectionList         → sections ("max" = copies allowed)
/// GET  housingSectionItemList     → items
/// GET  housingInspectionSchedule  → schedules (paged)
/// POST housingInspection          → Establishment + Final Submit, returns id
/// POST housingItemListSubmit      → array of item answers
class HousingRepository {
  HousingRepository({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  // ---- Paging ----
  // The list APIs return { …, "max_permit_id": 64, "permits": [...] }.
  // The next page is asked for with the last id received. If the server
  // ignores the parameter and returns everything, the loop still stops
  // (no new ids), so this is safe either way.
  // Change the names here if the backend uses different ones.
  static const String permitCursorParam = 'last_permit_id';
  static const String scheduleCursorParam = 'last_schedule_id';
  static const int _maxPages = 500;

  static const Duration _getTimeout = Duration(seconds: 45);
  static const Duration _postTimeout = Duration(seconds: 120);

  /// Item answers are sent in batches of about this many bytes (photos are
  /// base64), so one very large inspection does not fail as one huge request.
  static const int itemBatchBytes = 6 * 1024 * 1024;

  // =====================================================================
  // HTTP helpers
  // =====================================================================

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = URLConstants.baseUrl;
    final slash = path.startsWith('/') ? '' : '/';
    final uri = Uri.parse('$base$slash$path');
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

  /// Sends the request and decodes JSON. A `"status": false` body is an
  /// error even with HTTP 200.
  Future<HousingApiResult<dynamic>> _send(
      Future<http.Response> Function() call, Duration timeout) async {
    try {
      final res = await call().timeout(timeout);
      dynamic body;
      try {
        body = res.body.isEmpty ? null : jsonDecode(res.body);
      } catch (_) {
        body = null;
      }
      final okCode = res.statusCode >= 200 && res.statusCode < 300;
      final okStatus = !(body is Map && body['status'] == false);
      if (okCode && okStatus) return HousingApiResult.success(body ?? {});
      return HousingApiResult.failure(_messageOf(body, res.statusCode),
          statusCode: res.statusCode);
    } on SocketException {
      return HousingApiResult.failure('No internet connection.',
          isOffline: true);
    } on TimeoutException {
      return HousingApiResult.failure('The server took too long to answer.',
          isOffline: true);
    } on http.ClientException catch (e) {
      return HousingApiResult.failure('Network error: ${e.message}',
          isOffline: true);
    } catch (e) {
      debugPrint('❌ Housing API error: $e');
      return HousingApiResult.failure('Something went wrong: $e');
    }
  }

  Future<HousingApiResult<dynamic>> _get(String path,
      {Map<String, String>? query}) async {
    final token = await _token();
    if (token == null) {
      return HousingApiResult.failure('Session expired. Please log in again.',
          statusCode: 401);
    }
    return _send(
        () => _client.get(_uri(path, query), headers: _headers(token)),
        _getTimeout);
  }

  Future<HousingApiResult<dynamic>> _post(String path, Object body,
      {required String token}) {
    return _send(
      () => _client.post(_uri(path),
          headers: _headers(token, json: true), body: jsonEncode(body)),
      _postTimeout,
    );
  }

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

  /// Id-cursor paging shared by permits and schedules.
  Future<HousingApiResult<List<Map<String, dynamic>>>> _fetchAllPages({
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
      // Any failed page fails the whole download: the saved list is
      // replaced as a whole, so a partial list must not overwrite it.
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
    return HousingApiResult.success(byId.values.toList());
  }

  // =====================================================================
  // GET
  // =====================================================================

  Future<HousingApiResult<List<HousingPermitModel>>> fetchPermits(
      {void Function(int count)? onProgress}) async {
    final res = await _fetchAllPages(
      path: URLConstants.housingPermitList,
      cursorParam: permitCursorParam,
      // { "status": true, "complaints": [ ... ] }
      listKeys: const ['complaints', 'schedules', 'permits'],
      maxIdKeys: const [
        'max_complaint_id',
        'max_schedule_id',
        'max_permit_id',
        'last_permit_id',
      ],
      onProgress: onProgress,
    );
    if (!res.isSuccess) return res.cast();
    return HousingApiResult.success(
        res.data!.map(HousingPermitModel.fromJson).toList());
  }

  Future<HousingApiResult<List<HousingSectionModel>>> fetchSections() async {
    final res = await _get(URLConstants.housingSectionList);
    if (!res.isSuccess) return res.cast();
    return HousingApiResult.success(_listOf(res.data, const ['sections'])
        .map(HousingSectionModel.fromJson)
        .toList());
  }

  Future<HousingApiResult<List<HousingItemModel>>> fetchItems() async {
    final res = await _get(URLConstants.housingSectionItemList);
    if (!res.isSuccess) return res.cast();
    return HousingApiResult.success(_listOf(res.data, const ['items'])
        .map(HousingItemModel.fromJson)
        .toList());
  }

  Future<HousingApiResult<List<HousingInspectionScheduleModel>>>
      fetchSchedules({void Function(int count)? onProgress}) async {
    final res = await _fetchAllPages(
      path: URLConstants.housingInspectionSchedule,
      cursorParam: scheduleCursorParam,
      listKeys: const ['schedules', 'inspection_schedules', 'inspections'],
      maxIdKeys: const ['max_schedule_id', 'last_schedule_id', 'max_id'],
      onProgress: onProgress,
    );
    if (!res.isSuccess) return res.cast();
    return HousingApiResult.success(
        res.data!.map(HousingInspectionScheduleModel.fromJson).toList());
  }

  // =====================================================================
  // POST
  // =====================================================================

  /// POST /housing/inspection → the new inspection's server id.
  Future<HousingApiResult<int>> submitInspection(
    HousingInspectionRequest request, {
    required String token,
  }) async {
    final res = await _post(URLConstants.housingInspection, request.toJson(),
        token: token);
    if (!res.isSuccess) return res.cast();

    final body = res.data;
    int? id;
    if (body is Map) {
      final data = body['data'];
      final insp = body['inspection'];
      id = _int(body['inspectionID']) ??
          (data is Map ? _int(data['inspectionID']) ?? _int(data['id']) : null) ??
          (insp is Map ? _int(insp['id']) : null) ??
          _int(body['id']) ??
          _int(data);
    }
    if (id == null || id <= 0) {
      return HousingApiResult.failure(
          'The server did not return an inspection id.');
    }
    return HousingApiResult.success(id);
  }

  static List<Map<String, dynamic>> buildItemsBody(
          List<HousingInspectionItemRequest> items) =>
      items.map((e) => e.toJson()).toList();

  /// Splits [items] into batches of about [itemBatchBytes].
  static List<List<HousingInspectionItemRequest>> batchItems(
      List<HousingInspectionItemRequest> items) {
    final batches = <List<HousingInspectionItemRequest>>[];
    var current = <HousingInspectionItemRequest>[];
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

  /// POST /housing/inspection-item (one batch).
  Future<HousingApiResult<bool>> submitItems({
    required List<HousingInspectionItemRequest> items,
    required String token,
  }) async {
    if (items.isEmpty) return HousingApiResult.success(true);
    final res = await _post(
        URLConstants.housingItemListSubmit, buildItemsBody(items),
        token: token);
    if (!res.isSuccess) return res.cast();
    return HousingApiResult.success(true);
  }
}
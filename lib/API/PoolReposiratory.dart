import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;

import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/HTTPS/apiConstants.dart';
import 'package:quincy/Inspections/Pool/Model/PoolItemModel.dart';
import 'package:quincy/Inspections/Pool/Model/PoolPermitModel.dart';
import 'package:quincy/Inspections/Pool/Model/PoolSubmitModels.dart';
import 'package:quincy/Inspections/Pool/Schedule/Model/PoolInspectionScheduleModel.dart';

/// Result of one API call.
class PoolApiResult<T> {
  final T? data;
  final String? error;
  final bool isOffline;

  const PoolApiResult.success(this.data)
      : error = null,
        isOffline = false;

  const PoolApiResult.failure(this.error, {this.isOffline = false})
      : data = null;

  bool get isSuccess => error == null;
}

/// All Pool API calls.
class PoolRepository {
  static const Duration _readTimeout = Duration(seconds: 60);
  static const Duration _submitTimeout = Duration(minutes: 3);

  /// Safety limit for the pagination loops.
  static const int _maxPages = 500;

  // ---------------- Permits ----------------

  /// Downloads every page. The next page is requested with the
  /// last_permit_id of the previous one and the loop stops as soon as a page
  /// brings nothing new.
  Future<PoolApiResult<List<PoolPermitModel>>> fetchPermits() async {
    final byId = <int, PoolPermitModel>{};
    var lastId = 0;

    for (var page = 0; page < _maxPages; page++) {
      final res = await _get(
        URLConstants.poolPermitList,
        query: {'last_permit_id': '$lastId'},
      );
      if (!res.isSuccess) {
        return PoolApiResult.failure(res.error, isOffline: res.isOffline);
      }

      final parsed = PoolPermitPage.fromJson(res.data!);
      final before = byId.length;
      for (final p in parsed.permits) {
        byId[p.id] = p;
      }

      final noNewRows = byId.length == before;
      final noNextPage =
          parsed.lastPermitId <= lastId && parsed.permits.isEmpty;
      if (noNewRows || noNextPage || parsed.lastPermitId <= lastId) break;
      lastId = parsed.lastPermitId;
    }
    return PoolApiResult.success(byId.values.toList());
  }

  // ---------------- Checklist ----------------

  Future<PoolApiResult<List<PoolItemModel>>> fetchItems() async {
    final res = await _get(URLConstants.poolItemDetails);
    if (!res.isSuccess) {
      return PoolApiResult.failure(res.error, isOffline: res.isOffline);
    }
    final list = res.data!['items'];
    return PoolApiResult.success(
      list is List
          ? list
              .whereType<Map>()
              .map((e) => PoolItemModel.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : <PoolItemModel>[],
    );
  }

  // ---------------- Schedules ----------------

  /// The response format of this endpoint was not available, so the list
  /// is searched under the usual keys and paged like the permit list.
  Future<PoolApiResult<List<PoolInspectionScheduleModel>>> fetchSchedules({
    void Function(int count)? onProgress,
  }) async {
    final byId = <int, PoolInspectionScheduleModel>{};
    var lastId = 0;

    for (var page = 0; page < _maxPages; page++) {
      final res = await _get(
        URLConstants.poolInspectionScheduleList,
        query: {'last_schedule_id': '$lastId'},
      );
      if (!res.isSuccess) {
        return PoolApiResult.failure(res.error, isOffline: res.isOffline);
      }

      final body = res.data!;
      final list = _firstList(body);
      final before = byId.length;
      for (final e in list.whereType<Map>()) {
        final s = PoolInspectionScheduleModel.fromJson(
            Map<String, dynamic>.from(e));
        byId[s.id] = s;
      }
      onProgress?.call(byId.length);

      final nextId = int.tryParse(
              '${body['last_schedule_id'] ?? body['last_id'] ?? ''}') ??
          0;
      if (byId.length == before || nextId <= lastId) break;
      lastId = nextId;
    }
    return PoolApiResult.success(byId.values.toList());
  }

  List<dynamic> _firstList(Map<String, dynamic> body) {
    for (final key in const [
      'schedules',
      'inspection_schedules',
      'items',
      'data',
    ]) {
      final v = body[key];
      if (v is List) return v;
      if (v is Map && v['data'] is List) return v['data'] as List;
      if (v is Map && v['schedules'] is List) return v['schedules'] as List;
    }
    return const [];
  }

  // ---------------- Submit ----------------

  /// POST /pool/inspection → the inspection id on the server.
  Future<PoolApiResult<int>> submitInspection(
    PoolInspectionRequest request, {
    required String token,
  }) async {
    final res = await _post(
      URLConstants.poolInspectionSubmit,
      request.toJson(),
      token: token,
    );
    if (!res.isSuccess) {
      return PoolApiResult.failure(res.error, isOffline: res.isOffline);
    }

    final body = res.data!;
    final data = body['data'];
    final raw = body['inspectionID'] ??
        body['inspection_id'] ??
        (data is Map
            ? (data['inspectionID'] ?? data['inspection_id'] ?? data['id'])
            : null) ??
        body['id'];
    final id = int.tryParse('${raw ?? ''}');
    if (id == null) {
      return const PoolApiResult.failure(
          'Server did not return an inspection ID.');
    }
    return PoolApiResult.success(id);
  }

  /// The API takes a plain JSON array.
  static List<Map<String, dynamic>> buildItemsBody(
          List<PoolInspectionItemRequest> items) =>
      items.map((e) => e.toJson()).toList();

  /// POST /pool/inspection-details
  Future<PoolApiResult<void>> submitItems({
    required List<PoolInspectionItemRequest> items,
    required String token,
  }) async {
    final res = await _post(
      URLConstants.poolInspectionItemSubmit,
      buildItemsBody(items),
      token: token,
    );
    if (!res.isSuccess) {
      return PoolApiResult.failure(res.error, isOffline: res.isOffline);
    }
    return const PoolApiResult.success(null);
  }

  // ---------------- Debug log ----------------

  /// Prints long text in pieces, so the console does not cut it off.
  void _printLong(String text) {
    for (var i = 0; i < text.length; i += 800) {
      debugPrint(text.substring(i, (i + 800).clamp(0, text.length)));
    }
  }

  /// Copy of [v] with base64 images replaced by a short summary.
  Object? _shorten(Object? v) {
    if (v is Map) return {for (final e in v.entries) '${e.key}': _shorten(e.value)};
    if (v is List) return v.map(_shorten).toList();
    if (v is String && v.length > 200) return '<base64 ${v.length} chars>';
    return v;
  }

  void _logRequest(String method, Uri uri, Object body, int byteCount) {
    if (!kDebugMode) return;
    debugPrint('📤 POOL $method $uri ($byteCount bytes)');
    _printLong(const JsonEncoder.withIndent('  ').convert(_shorten(body)));
  }

  void _logResponse(Uri uri, int statusCode, String text) {
    if (!kDebugMode) return;
    debugPrint('📥 POOL $uri → HTTP $statusCode');
    _printLong(text.isEmpty ? '<empty response>' : text);
  }

  // ---------------- HTTP ----------------

  Uri _uri(String path, [Map<String, String>? query]) {
    final uri = Uri.parse('${URLConstants.baseUrl}$path');
    return query == null ? uri : uri.replace(queryParameters: query);
  }

  Future<PoolApiResult<Map<String, dynamic>>> _get(
    String path, {
    Map<String, String>? query,
  }) async {
    final token = await DBManager.instance.getAccessToken();
    return _send('GET', _uri(path, query), token: token, timeout: _readTimeout);
  }

  Future<PoolApiResult<Map<String, dynamic>>> _post(
    String path,
    Object body, {
    required String token,
  }) =>
      _send(
        'POST',
        _uri(path),
        token: token,
        body: body,
        timeout: _submitTimeout,
      );

  Future<PoolApiResult<Map<String, dynamic>>> _send(
    String method,
    Uri uri, {
    String? token,
    Object? body,
    required Duration timeout,
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 30);
    try {
      final request = await client.openUrl(method, uri).timeout(timeout);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      if (token != null && token.isNotEmpty) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      }
      if (body != null) {
        final bytes = utf8.encode(jsonEncode(body));
        request.headers.contentType = ContentType.json;
        // A fixed length instead of chunked upload: some servers read a
        // chunked request as an empty body.
        request.contentLength = bytes.length;
        _logRequest(method, uri, body, bytes.length);
        request.add(bytes);
      }

      final response = await request.close().timeout(timeout);
      final text =
          await response.transform(utf8.decoder).join().timeout(timeout);

      Map<String, dynamic> json = const {};
      try {
        final decoded = jsonDecode(text);
        if (decoded is Map) {
          json = Map<String, dynamic>.from(decoded);
        } else if (decoded is List) {
          json = {'data': decoded};
        }
      } catch (_) {
        json = const {};
      }

      if (body != null) _logResponse(uri, response.statusCode, text);

      if (response.statusCode == 401) {
        return const PoolApiResult.failure(
            'Session expired. Please log in again.');
      }
      final rejected = json['status'] == false || json['success'] == false;
      // A submit may answer 2xx with an empty or plain-text body.
      final emptyIsError = json.isEmpty && body == null;
      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          rejected ||
          emptyIsError) {
        final message = json['message']?.toString();
        return PoolApiResult.failure(
          (message != null && message.isNotEmpty)
              ? message
              : 'Server error (${response.statusCode}).',
        );
      }
      return PoolApiResult.success(json);
    } on SocketException {
      return const PoolApiResult.failure(
        'No internet connection.',
        isOffline: true,
      );
    } on HandshakeException {
      return const PoolApiResult.failure(
        'Could not connect securely to the server.',
        isOffline: true,
      );
    } on TimeoutException {
      return const PoolApiResult.failure(
        'The server took too long to respond.',
        isOffline: true,
      );
    } catch (e) {
      return PoolApiResult.failure('Request failed: $e');
    } finally {
      client.close();
    }
  }
}
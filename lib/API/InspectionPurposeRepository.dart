import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/HTTPS/apiConstants.dart';
import 'package:quincy/InspectionPurpose/Model/InspectionPurposeModel.dart';

/// Result of one inspection-purpose call.
class InspectionPurposeApiResult {
  final List<InspectionPurposeModel>? data;
  final String? error;
  final bool isOffline;

  const InspectionPurposeApiResult._({this.data, this.error, this.isOffline = false});

  factory InspectionPurposeApiResult.success(List<InspectionPurposeModel> d) =>
      InspectionPurposeApiResult._(data: d);

  factory InspectionPurposeApiResult.failure(String e, {bool isOffline = false}) =>
      InspectionPurposeApiResult._(error: e, isOffline: isOffline);

  bool get isSuccess => error == null && data != null;
}

/// GET /<type>/inspection-purpose for every inspection type
/// (see [InspectionPurposeModule.endpoint]).
///
/// { "status": true, "inspectionPurposes": [ { "id": 6, "name": "HACCP", … } ] }
class InspectionPurposeRepository {
  InspectionPurposeRepository({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;
  static const Duration _timeout = Duration(seconds: 30);

  Uri _uri(String path) {
    final base = URLConstants.baseUrl;
    final joined = base.endsWith('/') && path.startsWith('/')
        ? '$base${path.substring(1)}'
        : (base.endsWith('/') || path.startsWith('/'))
            ? '$base$path'
            : '$base/$path';
    return Uri.parse(joined);
  }

  static bool? _statusOf(dynamic body) {
    if (body is! Map || !body.containsKey('status')) return null;
    final t = '${body['status']}'.trim().toLowerCase();
    if (t == 'true' || t == '1') return true;
    if (t == 'false' || t == '0') return false;
    return null;
  }

  static String _messageOf(dynamic body, int code) {
    if (body is Map) {
      final m = body['message'] ?? body['error'];
      if (m != null && '$m'.trim().isNotEmpty) return '$m';
    }
    if (code == 401) return 'Session expired. Please log in again.';
    return 'Server error ($code).';
  }

  /// The purpose list of one inspection type: active rows only, in the
  /// server's order (display_order first when the server sets it).
  Future<InspectionPurposeApiResult> fetch(
      InspectionPurposeModule module) async {
    final token = await DBManager.instance.getAccessToken();
    if (token == null || token.trim().isEmpty) {
      return InspectionPurposeApiResult.failure(
          'Session expired. Please log in again.');
    }
    try {
      final res = await _client.get(_uri(module.endpoint), headers: {
        'Accept': 'application/json',
        'Authorization': 'Bearer ${token.trim()}',
      }).timeout(_timeout);

      dynamic body;
      try {
        body = res.body.isEmpty ? null : jsonDecode(res.body);
      } catch (_) {
        body = null;
      }
      if (kDebugMode) {
        debugPrint('🎯 GET ${module.endpoint} → HTTP ${res.statusCode}');
      }

      final okCode = res.statusCode >= 200 && res.statusCode < 300;
      final ok = res.statusCode != 401 && (_statusOf(body) ?? okCode);
      if (!ok) {
        return InspectionPurposeApiResult.failure(
            _messageOf(body, res.statusCode));
      }

      final raw = body is Map
          ? (body['inspectionPurposes'] ??
              body['inspection_purposes'] ??
              body['purposes'] ??
              body['data'])
          : body;
      final list = (raw is List ? raw : const [])
          .whereType<Map>()
          .map((m) => InspectionPurposeModel.fromJson(Map<String, dynamic>.from(m)))
          .where((p) => p.id > 0 && p.name.isNotEmpty && p.isActive)
          .toList();

      // display_order when set (nulls keep the server order, at the end).
      final indexed = list.asMap().entries.toList()
        ..sort((a, b) {
          final da = a.value.displayOrder, db = b.value.displayOrder;
          if (da != null && db != null && da != db) return da.compareTo(db);
          if (da != null && db == null) return -1;
          if (da == null && db != null) return 1;
          return a.key.compareTo(b.key);
        });
      return InspectionPurposeApiResult.success(
          indexed.map((e) => e.value).toList());
    } on SocketException {
      return InspectionPurposeApiResult.failure('No internet connection.',
          isOffline: true);
    } on TimeoutException {
      return InspectionPurposeApiResult.failure('The server took too long.',
          isOffline: true);
    } catch (e) {
      debugPrint('❌ Inspection purpose ${module.key} error: $e');
      return InspectionPurposeApiResult.failure(
          'Could not load the inspection purposes.');
    }
  }
}

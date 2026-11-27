import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/HTTPS/apiConstants.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtSubmitModels.dart';

/// Small HTTP helper shared by the Body Art repositories:
/// builds the URL, adds the Bearer token, decodes JSON and turns every
/// failure into a readable [BodyArtApiResult.failure].
class BodyArtApiClient {
  BodyArtApiClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _timeout = Duration(seconds: 60);

  static Uri uri(String path, [Map<String, String>? query]) {
    final p = path.startsWith('/') ? path : '/$path';
    final u = Uri.parse('${URLConstants.baseUrl}$p');
    return query == null ? u : u.replace(queryParameters: query);
  }

  static Map<String, String> headers(String token) => {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

  /// Latest access token from the auth_session table (null = logged out).
  static Future<String?> accessToken() async {
    try {
      final t = (await DBManager.instance.getAccessToken())?.trim();
      return (t == null || t.isEmpty) ? null : t;
    } catch (e) {
      debugPrint('❌ Body Art token error: $e');
      return null;
    }
  }

  Future<BodyArtApiResult<dynamic>> get(
    String path, {
    required String token,
    Map<String, String>? query,
  }) =>
      _send(() => _client
          .get(uri(path, query), headers: headers(token))
          .timeout(_timeout));

  Future<BodyArtApiResult<dynamic>> post(
    String path, {
    required String token,
    required Object body,
  }) =>
      _send(() => _client
          .post(uri(path), headers: headers(token), body: jsonEncode(body))
          .timeout(_timeout));

  Future<BodyArtApiResult<dynamic>> _send(
      Future<http.Response> Function() call) async {
    try {
      final res = await call();
      dynamic json;
      try {
        json = res.body.isEmpty ? null : jsonDecode(res.body);
      } catch (_) {
        json = null;
      }

      if (res.statusCode == 401) {
        return const BodyArtApiResult.failure(
            'Session expired. Please log in again.');
      }
      if (res.statusCode < 200 || res.statusCode >= 300) {
        return BodyArtApiResult.failure(
            _message(json) ?? 'Server error (${res.statusCode}).');
      }
      if (json is Map && json['status'] == false) {
        return BodyArtApiResult.failure(_message(json) ?? 'Request failed.');
      }
      return BodyArtApiResult.success(json);
    } on SocketException {
      return const BodyArtApiResult.failure('No internet connection.');
    } on TimeoutException {
      return const BodyArtApiResult.failure('The server took too long.');
    } catch (e) {
      debugPrint('❌ Body Art API error: $e');
      return BodyArtApiResult.failure('Request failed: $e');
    }
  }

  static String? _message(dynamic json) {
    if (json is! Map) return null;
    final m = json['message'] ?? json['error'];
    if (m is String && m.trim().isNotEmpty) return m;
    final errors = json['errors'];
    if (errors is Map && errors.isNotEmpty) {
      final first = errors.values.first;
      return first is List && first.isNotEmpty ? '${first.first}' : '$first';
    }
    return null;
  }
}

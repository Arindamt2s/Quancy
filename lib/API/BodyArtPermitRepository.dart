import 'package:flutter/foundation.dart';


import 'package:quincy/API/BodyArtApiClient.dart';
import 'package:quincy/HTTPS/apiConstants.dart';
import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtPermitModel.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtSubmitModels.dart';

/// Body Art permits: API (/body-art/get-permit-list-by-pagination)
/// + offline copy in the body_art_permits table.
class BodyArtPermitRepository {
  BodyArtPermitRepository({BodyArtApiClient? api, DBManager? db})
      : _api = api ?? BodyArtApiClient(),
        _db = db ?? DBManager.instance;

  final BodyArtApiClient _api;
  final DBManager _db;

  /// Safety stop for the page loop.
  static const _maxPages = 100;

  // ---------------- API ----------------

  /// Downloads every page of permits.
  /// The loop stops when a page is empty or only repeats permits already
  /// received (so it also works if the server ignores "page").
  Future<BodyArtApiResult<List<BodyArtPermitModel>>> fetchAll({
    required String token,
  }) async {
    final byId = <int, BodyArtPermitModel>{};

    for (var page = 1; page <= _maxPages; page++) {
      final res = await _api.get(
        URLConstants.nursingBodyArtPermitList,
        token: token,
        query: {'page': '$page'},
      );
      if (!res.isSuccess) {
        // First page failed → real error. Later page failed → keep what we have.
        if (page == 1) return BodyArtApiResult.failure(res.error);
        break;
      }

      final list = parse(res.data);
      final before = byId.length;
      for (final p in list) {
        if (p.id > 0) byId[p.id] = p;
      }
      debugPrint('📥 Body Art permits page $page: ${list.length} '
          '(new ${byId.length - before})');

      if (list.isEmpty || byId.length == before || !_hasMorePages(res.data, page)) {
        break;
      }
    }

    final permits = byId.values.where((p) => !p.isDeleted).toList()
      ..sort((a, b) => (a.facilityName ?? '')
          .toLowerCase()
          .compareTo((b.facilityName ?? '').toLowerCase()));
    return BodyArtApiResult.success(permits);
  }

  /// Reads "permits" (or data / data.data) from the response.
  static List<BodyArtPermitModel> parse(dynamic json) {
    dynamic list;
    if (json is Map) {
      list = json['permits'] ?? json['data'];
      if (list is Map) list = list['data'] ?? list['permits'];
    } else if (json is List) {
      list = json;
    }
    if (list is! List) return [];
    return list
        .whereType<Map>()
        .map((m) => BodyArtPermitModel.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }

  /// Laravel paginator fields, when the server sends them.
  static bool _hasMorePages(dynamic json, int page) {
    if (json is! Map) return true;
    final meta = json['data'] is Map ? json['data'] as Map : json;
    final last = int.tryParse('${meta['last_page'] ?? ''}');
    if (last != null) return page < last;
    if (meta.containsKey('next_page_url')) return meta['next_page_url'] != null;
    return true; // unknown → the "no new permits" check stops the loop
  }

  // ---------------- Database ----------------

  Future<List<BodyArtPermitModel>> loadSaved() => _db.getBodyArtPermits();

  Future<void> save(List<BodyArtPermitModel> permits) =>
      _db.saveBodyArtPermits(permits);

  Future<BodyArtPermitModel?> byId(int id) => _db.getBodyArtPermitById(id);
}

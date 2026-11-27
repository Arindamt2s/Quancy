
import 'package:quincy/API/BodyArtApiClient.dart';
import 'package:quincy/HTTPS/apiConstants.dart';
import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtItemModel.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtSubmitModels.dart';

/// Body Art checklist items: API (/body-art/items-list)
/// + offline copy in the body_art_items table. No sections.
class BodyArtItemRepository {
  BodyArtItemRepository({BodyArtApiClient? api, DBManager? db})
      : _api = api ?? BodyArtApiClient(),
        _db = db ?? DBManager.instance;

  final BodyArtApiClient _api;
  final DBManager _db;

  Future<BodyArtApiResult<List<BodyArtItemModel>>> fetch({
    required String token,
  }) async {
    final res =
        await _api.get(URLConstants.nursingBodyArtItemList, token: token);
    if (!res.isSuccess) return BodyArtApiResult.failure(res.error);
    return BodyArtApiResult.success(parse(res.data));
  }

  /// Reads "items" (or data) from the response, keeping the API order.
  static List<BodyArtItemModel> parse(dynamic json) {
    dynamic list;
    if (json is Map) {
      list = json['items'] ?? json['data'];
      if (list is Map) list = list['items'] ?? list['data'];
    } else if (json is List) {
      list = json;
    }
    if (list is! List) return [];
    final maps = list.whereType<Map>().toList();
    return [
      for (var i = 0; i < maps.length; i++)
        BodyArtItemModel.fromJson(Map<String, dynamic>.from(maps[i]), sort: i),
    ].where((i) => i.id > 0 && i.name.isNotEmpty).toList();
  }

  Future<List<BodyArtItemModel>> loadSaved() => _db.getBodyArtItems();

  Future<void> save(List<BodyArtItemModel> items) => _db.saveBodyArtItems(items);
}

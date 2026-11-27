
import 'package:quincy/API/BodyArtApiClient.dart';
import 'package:quincy/HTTPS/apiConstants.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtSubmitModels.dart';

/// POST /body-art/inspection
class BodyArtInspectionSubmitRepository {
  BodyArtInspectionSubmitRepository({BodyArtApiClient? api})
      : _api = api ?? BodyArtApiClient();

  final BodyArtApiClient _api;

  Future<BodyArtApiResult<BodyArtInspectionResponse>> submitInspection(
    BodyArtInspectionRequest request, {
    required String token,
  }) async {
    final res = await _api.post(
      URLConstants.nursingBodyArtInspection,
      token: token,
      body: request.toJson(),
    );
    if (!res.isSuccess) return BodyArtApiResult.failure(res.error);

    final json = res.data;
    if (json is! Map) {
      return const BodyArtApiResult.failure('Unexpected server response.');
    }
    final parsed =
        BodyArtInspectionResponse.fromJson(Map<String, dynamic>.from(json));
    if (parsed.inspectionId == null) {
      return BodyArtApiResult.failure(
          parsed.message ?? 'Server did not return an inspection ID.');
    }
    return BodyArtApiResult.success(parsed);
  }
}

/// POST /body-art/inspection-item (array body)
///
/// Response: { "status": true, "Id": 11 } → [BodyArtInspectionItemResponse]
/// Success = HTTP 2xx and status != false (checked in BodyArtApiClient).
class BodyArtInspectionItemSubmitRepository {
  BodyArtInspectionItemSubmitRepository({BodyArtApiClient? api})
      : _api = api ?? BodyArtApiClient();

  final BodyArtApiClient _api;

  static List<Map<String, dynamic>> buildBody(
          List<BodyArtInspectionItemRequest> items) =>
      items.map((e) => e.toJson()).toList();

  Future<BodyArtApiResult<BodyArtInspectionItemResponse>> submitItems({
    required List<BodyArtInspectionItemRequest> items,
    required String token,
  }) async {
    // Nothing answered → nothing to send, still a success.
    if (items.isEmpty) {
      return const BodyArtApiResult.success(
          BodyArtInspectionItemResponse(status: true));
    }
    final res = await _api.post(
      URLConstants.nursingBodyArtItemListSubmit,
      token: token,
      body: buildBody(items),
    );
    if (!res.isSuccess) return BodyArtApiResult.failure(res.error);

    final json = res.data;
    if (json is! Map) {
      return const BodyArtApiResult.failure('Unexpected server response.');
    }
    final parsed =
        BodyArtInspectionItemResponse.fromJson(Map<String, dynamic>.from(json));
    if (!parsed.status) {
      return BodyArtApiResult.failure(
          parsed.message ?? 'Inspection items were not saved.');
    }
    return BodyArtApiResult.success(parsed);
  }
}
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;
import 'package:quincy/API/CampApiRepository.dart';
import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/Camp/Database/CampDB.dart';
import 'package:quincy/Inspections/Camp/Model/CampAnswerModel.dart';
import 'package:quincy/Inspections/Camp/Model/CampInspectionModel.dart';
import 'package:quincy/Inspections/Camp/Model/CampPermitModel.dart';
import 'package:quincy/Inspections/Camp/Model/CampSubmitModel.dart';

/// Image upload settings: the DB keeps the original files,
/// only the copy sent to the server is compressed + base64 encoded.
const _kUploadPhotoMaxSide = 1024;
const _kUploadPhotoQuality = 55;
const _kUploadSignWidth = 600;
const _kUploadSignHeight = 300;

/// What happened on Submit.
class CampSubmitOutcome {
  final bool success;
  final String message;

  /// Inspection created on the server but the items call failed.
  final bool partial;

  const CampSubmitOutcome(this.success, this.message, {this.partial = false});
}

/// Camp inspections stored on the device:
/// * Incomplete list (search, progress, delete)
/// * Establishment / answers / signature save & load
/// * Photo + signature files
/// * Submit (POST /camp/inspection → POST /camp/inspection-item)
class CampInspectionViewModel extends ChangeNotifier {
  final DBManager _db;
  final CampApiRepository _api;

  CampInspectionViewModel({DBManager? db, CampApiRepository? api})
      : _db = db ?? DBManager.instance,
        _api = api ?? CampApiRepository();

  // ================================================================
  // Incomplete list
  // ================================================================

  List<CampInspectionModel> _all = [];
  Map<String, int> _answered = {};
  String _query = '';
  bool _isLoading = false;
  bool _disposed = false;

  List<CampInspectionModel> get incomplete => _query.isEmpty
      ? _all
      : _all.where((i) => i.matches(_query)).toList();
  bool get isLoading => _isLoading;
  bool get hasData => _all.isNotEmpty;
  int get totalCount => _all.length;

  int answeredCount(String inspectionId) => _answered[inspectionId] ?? 0;

  void setQuery(String q) {
    _query = q.trim().toLowerCase();
    _notify();
  }

  Future<int?> getLoggedInUserId() => _db.getLoggedInUserId();

  Future<void> loadIncomplete(int userId) async {
    _isLoading = true;
    _notify();
    try {
      _all = await _db.getIncompleteCampInspections(userId);
      _answered = await _db.getCampAnsweredCounts(userId);
    } catch (e) {
      debugPrint('❌ Load camp incomplete error: $e');
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  /// Deletes the inspection, its answers, signature and files.
  Future<void> delete(String inspectionId) async {
    await _db.deleteCampInspection(inspectionId);
    _all.removeWhere((i) => i.inspectionId == inspectionId);
    _answered.remove(inspectionId);
    _notify();
  }

  // ================================================================
  // Local data used by the inspection screen
  // ================================================================

  Future<CampPermitModel?> getPermitById(int id) => _db.getCampPermitById(id);

  Future<CampInspectionModel?> getById(String id) =>
      _db.getCampInspectionById(id);

  Future<void> saveEstablishment(CampInspectionModel i) =>
      _db.saveCampInspection(i);

  Future<void> updateStep(String id, int step) =>
      _db.updateCampInspectionStep(id, step);

  Future<Map<int, CampAnswerModel>> loadAnswers(String inspectionId) async {
    final list = await _db.getCampAnswers(inspectionId);
    return {for (final a in list) a.itemId: a};
  }

  Future<void> saveAnswers(List<CampAnswerModel> answers) =>
      _db.saveCampAnswers(answers);

  Future<CampFinalModel?> loadFinal(String inspectionId) =>
      _db.getCampFinal(inspectionId);

  Future<void> saveFinal(CampFinalModel data) => _db.saveCampFinal(data);

  /// Schedule closest to the inspection date for this permit (or null).
  Future<int?> scheduleIdForPermit(int? permitId, String date) =>
      _db.getCampScheduleIdForPermit(permitId, date);

  // ================================================================
  // Files (DB stores paths RELATIVE to the camp files folder)
  // ================================================================

  Future<String?> resolveFile(String? relPath) => _db.resolveCampFile(relPath);

  Future<Directory> _inspectionDir(String inspectionId) async {
    final dir =
        Directory(p.join(await _db.campInspectionFileBaseDir(), inspectionId));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Copies a picked photo into the app folder; returns its RELATIVE path.
  Future<String> storePhoto({
    required String inspectionId,
    required int itemId,
    required int slot,
    required String sourcePath,
  }) async {
    final dir = await _inspectionDir(inspectionId);
    final ext = p.extension(sourcePath).isEmpty ? '.jpg' : p.extension(sourcePath);
    final name =
        'item_${itemId}_${slot}_${DateTime.now().millisecondsSinceEpoch}$ext';
    await File(sourcePath).copy(p.join(dir.path, name));
    return p.join(inspectionId, name);
  }

  /// Saves a signature PNG; returns its RELATIVE path.
  Future<String> storeSignature({
    required String inspectionId,
    required Uint8List bytes,
  }) async {
    final dir = await _inspectionDir(inspectionId);
    final name = 'signature_${DateTime.now().millisecondsSinceEpoch}.png';
    await File(p.join(dir.path, name)).writeAsBytes(bytes, flush: true);
    return p.join(inspectionId, name);
  }

  Future<void> deleteFile(String? relPath) async {
    final full = await resolveFile(relPath);
    if (full == null) return;
    try {
      await File(full).delete();
    } catch (e) {
      debugPrint('⚠️ Delete camp file error: $e');
    }
  }

  Future<Uint8List?> readFile(String? relPath) async {
    final full = await resolveFile(relPath);
    if (full == null) return null;
    try {
      return await File(full).readAsBytes();
    } catch (_) {
      return null;
    }
  }

  // ================================================================
  // Submit
  // ================================================================

  /// 1. POST /camp/inspection (skipped if it already succeeded earlier)
  /// 2. POST /camp/inspection-item (answers + compressed base64 photos)
  /// 3. Everything on the server → delete the local inspection
  ///
  /// [log] receives each request body (for the debug console).
  Future<CampSubmitOutcome> submit(
    String inspectionId, {
    void Function(String title, Object? body)? log,
  }) async {
    final token = await _db.getAccessToken();
    if (token == null || token.isEmpty) {
      return const CampSubmitOutcome(
          false, 'Session expired. Please log in again.');
    }

    final inspection = await _db.getCampInspectionById(inspectionId);
    final fin = await _db.getCampFinal(inspectionId);
    if (inspection == null) {
      return const CampSubmitOutcome(false, 'Saved inspection not found.');
    }
    final answers = await _db.getCampAnswers(inspectionId);

    // ---- 1. Inspection ----
    int serverId;
    final savedServerId = inspection.serverInspectionId;
    if (savedServerId != null && savedServerId > 0) {
      serverId = savedServerId; // created on an earlier try
    } else {
      final scheduleId = inspection.scheduleId > 0
          ? inspection.scheduleId
          : (await scheduleIdForPermit(
                  inspection.permitId, inspection.inspectionDate) ??
              0);

      final request = CampInspectionRequest(
        campPermitId: inspection.permitId ?? 0,
        permitNumber: inspection.permitNumber,
        estName: inspection.campName,
        address: inspection.address,
        owner: inspection.ownerOperator,
        offSeasonAddress: inspection.offSeasonAddress,
        campDirector: inspection.campDirector,
        phone: inspection.phone,
        typeOfCamp: inspection.campType,
        waterSource: inspection.waterSource,
        camperCapacity: int.tryParse(inspection.camperCapacity.trim()),
        inspectionDateTime: apiDate(inspection.inspectionDate), // m-d-Y
        inspectorId: inspection.inspectorId ?? inspection.userId,
        signature: await _signatureBase64(fin?.signature),
        scheduleId: scheduleId,
      );
      log?.call('POST /camp/inspection', request.toJson());

      final result = await _api.submitInspection(request, token: token);
      if (!result.isSuccess) {
        return CampSubmitOutcome(false, result.error ?? 'Submission failed.');
      }
      serverId = result.data!;
      await _db.setCampServerInspectionId(inspectionId, serverId);
      debugPrint('✅ Camp inspection submitted. Server id: $serverId');
    }

    // ---- 2. Items ----
    final items = <CampInspectionItemRequest>[];
    for (final a in answers) {
      final req = CampInspectionItemRequest.fromAnswer(
        a,
        serverId,
        imagesBase64: [
          for (var i = 0; i < CampInspectionItemRequest.imageKeys.length; i++)
            await _photoBase64(i < a.photos.length ? a.photos[i] : null),
        ],
      );
      if (req.hasData) items.add(req);
    }
    log?.call('POST /camp/inspection-item (${items.length} items)',
        CampApiRepository.buildItemsBody(items));

    final itemResult = await _api.submitItems(
      serverInspectionId: serverId,
      items: items,
      token: token,
    );
    if (!itemResult.isSuccess) {
      return CampSubmitOutcome(
        false,
        'Inspection saved, but items failed: ${itemResult.error}. '
        'Tap Submit to retry.',
        partial: true,
      );
    }

    // ---- 3. Done → remove from Incomplete ----
    try {
      await _db.deleteCampInspection(inspectionId);
    } catch (e) {
      debugPrint('❌ Delete local camp inspection error: $e');
    }
    return const CampSubmitOutcome(true, 'Inspection submitted successfully.');
  }

  /// yyyy-MM-dd → MM-dd-yyyy
  static String apiDate(String db) {
    final d = DateTime.tryParse(db);
    if (d == null) return db;
    return '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}-${d.year}';
  }

  Future<String> _photoBase64(String? relPath) async {
    final path = await resolveFile(relPath);
    if (path == null) return '';
    try {
      final bytes = await FlutterImageCompress.compressWithFile(
        path,
        minWidth: _kUploadPhotoMaxSide,
        minHeight: _kUploadPhotoMaxSide,
        quality: _kUploadPhotoQuality,
        format: CompressFormat.jpeg,
        keepExif: false,
      );
      if (bytes != null && bytes.isNotEmpty) return base64Encode(bytes);
    } catch (e) {
      debugPrint('❌ Compress camp photo error: $e');
    }
    return base64Encode(await File(path).readAsBytes());
  }

  Future<String> _signatureBase64(String? relPath) async {
    final path = await resolveFile(relPath);
    if (path == null) return '';
    try {
      final bytes = await FlutterImageCompress.compressWithFile(
        path,
        minWidth: _kUploadSignWidth,
        minHeight: _kUploadSignHeight,
        format: CompressFormat.png,
      );
      if (bytes != null && bytes.isNotEmpty) return base64Encode(bytes);
    } catch (e) {
      debugPrint('❌ Compress camp signature error: $e');
    }
    return base64Encode(await File(path).readAsBytes());
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

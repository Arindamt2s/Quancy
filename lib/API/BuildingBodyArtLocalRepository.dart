import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtAnswerModel.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtPermitModel.dart';
import 'package:quincy/Inspections/BodyArtBuilding/Model/BuildingBodyArtInspectionModel.dart';
import 'package:quincy/Inspections/BodyArtBuilding/Model/BuildingBodyArtModels.dart';

/// Offline storage for Body Art **Building**, on top of [DBManager]
/// (tables body_art_building_* / BodyArtBuilding*, DB version 24).
///
/// Photos and signatures are files under
/// [DBManager.bodyArtBuildingInspectionFileBaseDir]/<inspectionId>/.
/// The tables store their paths RELATIVE to that folder; this class turns
/// them into full paths when loading (and back when saving), so they
/// survive the app folder moving (iOS app updates).
class BuildingBodyArtLocalRepository {
  BuildingBodyArtLocalRepository({DBManager? db})
      : _db = db ?? DBManager.instance;

  final DBManager _db;

  /// Send signatures as "data:image/png;base64,..." instead of plain base64.
  static const signatureAsDataUri = false;

  static String? _baseDir;

  Future<String> _base() async =>
      _baseDir ??= await _db.bodyArtBuildingInspectionFileBaseDir();

  // ---------------- Path helpers ----------------

  /// Full path → path relative to the base folder (for the tables).
  Future<String?> _toRelative(String? path) async {
    if (path == null || path.isEmpty) return path;
    final base = await _base();
    return p.isWithin(base, path) ? p.relative(path, from: base) : path;
  }

  /// Stored path → full path. Relative paths are joined to the base folder;
  /// an old absolute path that no longer exists is looked up by file name.
  Future<String?> _toAbsolute(String? path, String inspectionId) async {
    if (path == null || path.isEmpty) return path;
    final base = await _base();
    if (!p.isAbsolute(path)) return p.join(base, path);
    if (File(path).existsSync()) return path;
    final moved = p.join(base, _safe(inspectionId), p.basename(path));
    return File(moved).existsSync() ? moved : path;
  }

  static String _safe(String id) => id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');

  Future<Directory> _dir(String inspectionId) async {
    final d = Directory(p.join(await _base(), _safe(inspectionId)));
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  // ===================== Permits =====================

  Future<void> savePermits(List<BodyArtPermitModel> list) =>
      _db.saveBodyArtBuildingPermits(list);

  Future<List<BodyArtPermitModel>> loadPermits() =>
      _db.getBodyArtBuildingPermits();

  Future<BodyArtPermitModel?> permitById(int id) =>
      _db.getBodyArtBuildingPermitById(id);

  // ===================== Sections / Items =====================

  Future<void> saveSections(List<BuildingBodyArtSectionModel> list) =>
      _db.saveBodyArtBuildingSections(list);

  Future<List<BuildingBodyArtSectionModel>> loadSections() =>
      _db.getBodyArtBuildingSections();

  Future<void> saveItems(List<BuildingBodyArtItemModel> list) =>
      _db.saveBodyArtBuildingItems(list);

  Future<List<BuildingBodyArtItemModel>> loadItems() =>
      _db.getBodyArtBuildingItems();

  Future<int> itemCount() => _db.countActiveBodyArtBuildingItems();

  // ===================== Schedules =====================

  Future<void> saveSchedules(List<BuildingBodyArtScheduleModel> list) =>
      _db.saveBodyArtBuildingSchedules(list);

  Future<List<BuildingBodyArtScheduleModel>> loadSchedules({int? inspectorId}) =>
      _db.getBodyArtBuildingSchedules(inspectorId: inspectorId);

  // ===================== Inspections =====================

  Future<void> saveInspection(BuildingBodyArtInspectionModel m) async {
    await _db.saveBodyArtBuildingInspection(m.copyWithPaths(
      operatorSignPath: await _toRelative(m.operatorSignPath),
      healthSignPath: await _toRelative(m.healthSignPath),
      documentPath: await _toRelative(m.documentPath),
    ));
  }

  Future<BuildingBodyArtInspectionModel?> getInspection(String id) async {
    final m = await _db.getBodyArtBuildingInspectionById(id);
    if (m == null) return null;
    return m.copyWithPaths(
      operatorSignPath: await _toAbsolute(m.operatorSignPath, id),
      healthSignPath: await _toAbsolute(m.healthSignPath, id),
      documentPath: await _toAbsolute(m.documentPath, id),
    );
  }

  Future<List<BuildingBodyArtInspectionModel>> getIncomplete(int userId) =>
      _db.getIncompleteBodyArtBuildingInspections(userId);

  Future<void> updateStep(String id, int step) =>
      _db.updateBodyArtBuildingInspectionStep(id, step);

  Future<void> setServerInspectionId(String id, int? serverId) =>
      _db.setBodyArtBuildingServerInspectionId(id, serverId);

  Future<int?> getServerInspectionId(String id) =>
      _db.getBodyArtBuildingServerInspectionId(id);

  /// Removes the inspection, its answers and its photo / signature files.
  Future<void> deleteInspection(String id) =>
      _db.deleteBodyArtBuildingInspection(id);

  Future<Map<String, int>> answeredCounts(int userId) =>
      _db.getBodyArtBuildingAnsweredCounts(userId);

  // ===================== Answers =====================

  /// itemId → answer, with full photo paths.
  Future<Map<int, BodyArtAnswerModel>> loadAnswers(String inspectionId) async {
    final list = await _db.getBodyArtBuildingAnswers(inspectionId);
    final map = <int, BodyArtAnswerModel>{};
    for (final a in list) {
      for (var i = 0; i < a.photos.length; i++) {
        a.photos[i] = await _toAbsolute(a.photos[i], inspectionId);
      }
      map[a.itemId] = a;
    }
    return map;
  }

  /// Saves answers (relative photo paths); empty answers delete their row.
  Future<void> saveAnswers(List<BodyArtAnswerModel> answers) async {
    if (answers.isEmpty) return;
    final rows = <BodyArtAnswerModel>[];
    for (final a in answers) {
      rows.add(BodyArtAnswerModel(
        inspectionId: a.inspectionId,
        itemId: a.itemId,
        status: a.status,
        comment: a.comment,
        photos: [for (final ph in a.photos) await _toRelative(ph)],
      ));
    }
    await _db.saveBodyArtBuildingAnswers(rows);
  }

  // ===================== Files =====================

  Future<String> storePhoto({
    required String inspectionId,
    required int itemId,
    required int slot,
    required String sourcePath,
  }) async {
    final d = await _dir(inspectionId);
    final ext = p.extension(sourcePath).isEmpty ? '.jpg' : p.extension(sourcePath);
    final target = p.join(d.path,
        'item_${itemId}_${slot}_${DateTime.now().millisecondsSinceEpoch}$ext');
    await File(sourcePath).copy(target);
    return target;
  }

  Future<String> storeSignature({
    required String inspectionId,
    required String who,
    required Uint8List bytes,
  }) async {
    final d = await _dir(inspectionId);
    final target = p.join(
        d.path, 'sign_${who}_${DateTime.now().millisecondsSinceEpoch}.png');
    await File(target).writeAsBytes(bytes, flush: true);
    return target;
  }

  /// Copies the browsed document into the inspection folder
  /// ("document_<millis>.<ext>") and returns its full path.
  Future<String> storeDocument({
    required String inspectionId,
    required String sourcePath,
  }) async {
    final d = await _dir(inspectionId);
    final target = p.join(d.path,
        'document_${DateTime.now().millisecondsSinceEpoch}${p.extension(sourcePath)}');
    await File(sourcePath).copy(target);
    return target;
  }

  Future<void> deleteFile(String? path) async {
    if (path == null || path.isEmpty) return;
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (e) {
      debugPrint('❌ Delete file error: $e');
    }
  }

  static bool fileExists(String? path) =>
      path != null && path.isNotEmpty && File(path).existsSync();

  Future<Uint8List?> readFile(String? path) async {
    if (!fileExists(path)) return null;
    try {
      return await File(path!).readAsBytes();
    } catch (_) {
      return null;
    }
  }

  /// '' when there is no photo (empty slot in the API request).
  Future<String> photoBase64(String? path) async {
    final b = await readFile(path);
    return b == null ? '' : base64Encode(b);
  }

  /// "document" field: plain base64 of the file ('' = no document).
  Future<String> documentBase64(String? path) async {
    final b = await readFile(path);
    return b == null ? '' : base64Encode(b);
  }

  Future<String> signatureBase64(String? path) async {
    final b = await readFile(path);
    if (b == null) return '';
    final data = base64Encode(b);
    return signatureAsDataUri ? 'data:image/png;base64,$data' : data;
  }
}

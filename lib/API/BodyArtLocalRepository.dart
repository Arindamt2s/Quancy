import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;

import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtAnswerModel.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtInspectionModel.dart';

/// Everything a Body Art inspection keeps on the device until it is
/// submitted: the inspection row, item answers, photo and signature files.
///
/// The DATABASE stores file paths. Only the copy sent to the server is
/// compressed + base64 encoded ([photoBase64] / [signatureBase64]).
class BodyArtLocalRepository {
  BodyArtLocalRepository({DBManager? db}) : _db = db ?? DBManager.instance;

  final DBManager _db;

  // Upload settings
  static const uploadPhotoMaxSide = 1024;
  static const uploadPhotoQuality = 55;
  static const uploadSignWidth = 600;
  static const uploadSignHeight = 300;

  // ---------------- Inspection ----------------

  Future<void> saveInspection(BodyArtInspectionModel m) =>
      _db.saveBodyArtInspection(m);

  Future<BodyArtInspectionModel?> getInspection(String id) =>
      _db.getBodyArtInspectionById(id);

  Future<List<BodyArtInspectionModel>> getIncomplete(int userId) =>
      _db.getIncompleteBodyArtInspections(userId);

  Future<Map<String, int>> answeredCounts(int userId) =>
      _db.getBodyArtAnsweredCounts(userId);

  Future<void> updateStep(String id, int step) =>
      _db.updateBodyArtInspectionStep(id, step);

  /// Removes the rows AND the photo / signature files.
  Future<void> deleteInspection(String id) => _db.deleteBodyArtInspection(id);

  // ---------------- Answers ----------------

  Future<void> saveAnswers(List<BodyArtAnswerModel> answers) =>
      _db.saveBodyArtAnswers(answers);

  /// itemId → answer
  Future<Map<int, BodyArtAnswerModel>> loadAnswers(String id) async {
    final list = await _db.getBodyArtAnswers(id);
    return {for (final a in list) a.itemId: a};
  }

  // ---------------- Files ----------------

  /// <databases>/body_art_inspection_files/<inspection_id>/
  /// (same folder DBManager.deleteBodyArtInspection removes).
  Future<Directory> _inspectionDir(String id) async {
    final base = await _db.bodyArtInspectionFileBaseDir();
    final dir = Directory(p.join(base, id));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Copies a picked photo into the inspection folder (picker files are
  /// temporary) and returns the new path.
  Future<String> storePhoto({
    required String inspectionId,
    required int itemId,
    required int slot,
    required String sourcePath,
  }) async {
    final dir = await _inspectionDir(inspectionId);
    final ext = p.extension(sourcePath).isEmpty ? '.jpg' : p.extension(sourcePath);
    final target = p.join(dir.path,
        'item_${itemId}_${slot}_${DateTime.now().millisecondsSinceEpoch}$ext');
    await File(sourcePath).copy(target);
    return target;
  }

  /// Saves a signature PNG and returns its path.
  Future<String> storeSignature({
    required String inspectionId,
    required String who, // operator / health
    required Uint8List bytes,
  }) async {
    final dir = await _inspectionDir(inspectionId);
    final target = p.join(
        dir.path, 'sign_${who}_${DateTime.now().millisecondsSinceEpoch}.png');
    await File(target).writeAsBytes(bytes, flush: true);
    return target;
  }

  Future<void> deleteFile(String? path) async {
    if (path == null || path.isEmpty) return;
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (_) {}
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

  // ---------------- Base64 for the server ----------------

  /// Item photo → resized JPEG → base64. '' if missing.
  Future<String> photoBase64(String? path) async {
    if (!fileExists(path)) return '';
    try {
      final bytes = await FlutterImageCompress.compressWithFile(
        path!,
        minWidth: uploadPhotoMaxSide,
        minHeight: uploadPhotoMaxSide,
        quality: uploadPhotoQuality,
        format: CompressFormat.jpeg,
        keepExif: false,
      );
      if (bytes != null && bytes.isNotEmpty) return base64Encode(bytes);
    } catch (e) {
      debugPrint('❌ Compress photo error: $e');
    }
    final raw = await readFile(path);
    return raw == null ? '' : base64Encode(raw);
  }

  /// Signature → smaller PNG (sharp lines) → base64. '' if missing.
  Future<String> signatureBase64(String? path) async {
    if (!fileExists(path)) return '';
    try {
      final bytes = await FlutterImageCompress.compressWithFile(
        path!,
        minWidth: uploadSignWidth,
        minHeight: uploadSignHeight,
        format: CompressFormat.png,
      );
      if (bytes != null && bytes.isNotEmpty) return base64Encode(bytes);
    } catch (e) {
      debugPrint('❌ Compress signature error: $e');
    }
    final raw = await readFile(path);
    return raw == null ? '' : base64Encode(raw);
  }
}

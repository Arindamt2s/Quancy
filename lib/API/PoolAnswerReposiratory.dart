import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/Pool/Model/PoolFinalSubmitModel.dart';
import 'package:quincy/Inspections/Pool/Model/PoolInspectionAnswerModel.dart';

/// Local storage for the Inspection Form and Final Submit tabs.
///
/// The database keeps paths relative to the Pool files folder, because the
/// app's absolute folder can change after an iOS update.
class PoolAnswerRepository {
  final DBManager _db = DBManager.instance;

  Future<String> get _baseDir => _db.poolInspectionFileBaseDir();

  Future<String?> _toRelative(String? path) async {
    if (path == null || path.isEmpty) return null;
    if (!p.isAbsolute(path)) return path;
    return p.relative(path, from: await _baseDir);
  }

  Future<String?> _toAbsolute(String? path) async {
    if (path == null || path.isEmpty) return null;
    return p.isAbsolute(path) ? path : p.join(await _baseDir, path);
  }

  Future<PoolInspectionAnswerModel> _forDb(PoolInspectionAnswerModel a) async =>
      a.withPhotos([for (final x in a.photos) await _toRelative(x)]);

  Future<void> saveAnswer(PoolInspectionAnswerModel answer) =>
      saveAnswers([answer]);

  Future<void> saveAnswers(List<PoolInspectionAnswerModel> answers) async {
    await _db.savePoolAnswers([for (final a in answers) await _forDb(a)]);
  }

  /// item id → answer, with absolute photo paths.
  Future<Map<int, PoolInspectionAnswerModel>> loadAnswers(
      String inspectionId) async {
    final rows = await _db.getPoolAnswers(inspectionId);
    final result = <int, PoolInspectionAnswerModel>{};
    for (final a in rows) {
      result[a.itemId] =
          a.withPhotos([for (final x in a.photos) await _toAbsolute(x)]);
    }
    return result;
  }

  Future<void> saveFinalSubmit(PoolFinalSubmitModel data) async {
    await _db.savePoolFinalSubmit(data.withSignatures(
      operatorPath: await _toRelative(data.operatorSignature),
      inspectorPath: await _toRelative(data.inspectorSignature),
    ));
  }

  Future<PoolFinalSubmitModel?> loadFinalSubmit(String inspectionId) async {
    final f = await _db.getPoolFinalSubmit(inspectionId);
    if (f == null) return null;
    return f.withSignatures(
      operatorPath: await _toAbsolute(f.operatorSignature),
      inspectorPath: await _toAbsolute(f.inspectorSignature),
    );
  }

  Future<Directory> _inspectionDir(String inspectionId) async {
    final dir = Directory(p.join(await _baseDir, inspectionId));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Copies a picked photo into the app folder and returns its path.
  Future<String> storePhoto({
    required String inspectionId,
    required int itemId,
    required int slot,
    required String sourcePath,
  }) async {
    final dir = await _inspectionDir(inspectionId);
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final target = p.join(dir.path, 'item_${itemId}_${slot}_$stamp.jpg');
    await File(sourcePath).copy(target);
    return target;
  }

  Future<String> storeSignature({
    required String inspectionId,
    required String who,
    required Uint8List bytes,
  }) async {
    final dir = await _inspectionDir(inspectionId);
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final file = File(p.join(dir.path, 'sign_${who}_$stamp.png'));
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  Future<void> deletePhoto(String? path) async {
    if (path == null || path.isEmpty) return;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {
      // A leftover file does no harm.
    }
  }
}

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/Hotel/Model/HotelModels.dart';

/// Offline storage for Hotel, on top of [DBManager] (DB version 26).
///
/// Photos and signatures are files under
/// [DBManager.hotelInspectionFileBaseDir]/<inspectionId>/. The tables store
/// their paths RELATIVE to that folder; this class returns full paths.
class HotelLocalRepository {
  HotelLocalRepository({DBManager? db}) : _db = db ?? DBManager.instance;

  final DBManager _db;

  /// Send signatures as "data:image/png;base64,..." instead of plain base64.
  static const signatureAsDataUri = false;

  static String? _baseDir;
  Future<String> _base() async =>
      _baseDir ??= await _db.hotelInspectionFileBaseDir();

  // ---------------- Path helpers ----------------

  Future<String?> _toRelative(String? path) async {
    if (path == null || path.isEmpty) return path;
    final base = await _base();
    return p.isWithin(base, path) ? p.relative(path, from: base) : path;
  }

  Future<String?> _toAbsolute(String? path, String inspectionId) async {
    if (path == null || path.isEmpty) return path;
    final base = await _base();
    if (!p.isAbsolute(path)) return p.join(base, path);
    if (File(path).existsSync()) return path;
    final moved = p.join(base, inspectionId, p.basename(path));
    return File(moved).existsSync() ? moved : path;
  }

  Future<Directory> _dir(String inspectionId) async {
    final d = Directory(p.join(await _base(), inspectionId));
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  // ===================== Permits / checklist / schedules =====================

  Future<void> savePermits(List<HotelPermitModel> list) => _db.saveHotelPermits(list);
  Future<List<HotelPermitModel>> loadPermits() => _db.getHotelPermits();
  Future<HotelPermitModel?> permitById(int id) => _db.getHotelPermitById(id);

  Future<void> saveSections(List<HotelSectionModel> list) => _db.saveHotelSections(list);
  Future<List<HotelSectionModel>> loadSections() => _db.getHotelSections();

  Future<void> saveItems(List<HotelItemModel> list) => _db.saveHotelItems(list);
  Future<List<HotelItemModel>> loadItems() => _db.getHotelItems();
  Future<int> itemCount() => _db.countActiveHotelItems();

  /// Items answered once per inspection ([general]) and once per room
  /// ([perRoom]), split by section parent_id like the form.
  Future<({int general, int perRoom})> itemCounts() async {
    final c = HotelChecklist(await loadSections(), await loadItems());
    return (general: c.generalItems.length, perRoom: c.roomItems.length);
  }

  Future<void> saveSchedules(List<HotelScheduleModel> list) =>
      _db.saveHotelSchedules(list);
  Future<List<HotelScheduleModel>> loadSchedules() => _db.getHotelSchedules();

  // ===================== Inspections =====================

  Future<void> saveInspection(HotelInspectionModel m) async {
    await _db.saveHotelInspection(m.withSignPaths(
      inspectorSignPath: await _toRelative(m.inspectorSignPath),
      representativeSignPath: await _toRelative(m.representativeSignPath),
    ));
  }

  Future<HotelInspectionModel?> getInspection(String id) async {
    final m = await _db.getHotelInspectionById(id);
    if (m == null) return null;
    return m.withSignPaths(
      inspectorSignPath: await _toAbsolute(m.inspectorSignPath, id),
      representativeSignPath: await _toAbsolute(m.representativeSignPath, id),
    );
  }

  Future<List<HotelInspectionModel>> getIncomplete(int userId) =>
      _db.getIncompleteHotelInspections(userId);

  Future<void> updateStep(String id, int step) =>
      _db.updateHotelInspectionStep(id, step);

  Future<void> setServerInspectionId(String id, int? serverId) =>
      _db.setHotelServerInspectionId(id, serverId);

  Future<int?> getServerInspectionId(String id) =>
      _db.getHotelServerInspectionId(id);

  Future<void> deleteInspection(String id) => _db.deleteHotelInspection(id);

  Future<Map<String, int>> answeredCounts(int userId) =>
      _db.getHotelAnsweredCounts(userId);

  Future<Map<String, int>> roomCounts(int userId) =>
      _db.getHotelRoomCounts(userId);

  // ===================== Rooms =====================

  Future<void> saveRooms(String inspectionId, List<HotelRoomModel> rooms) =>
      _db.saveHotelRooms(inspectionId, rooms);

  Future<List<HotelRoomModel>> loadRooms(String inspectionId) =>
      _db.getHotelRooms(inspectionId);

  Future<void> deleteRoomAnswers(String inspectionId, int loopingId) =>
      _db.deleteHotelAnswersForRoom(inspectionId, loopingId);

  // ===================== Answers =====================

  /// "<looping_id>:<item_id>" → answer, with full photo paths.
  Future<Map<String, HotelAnswerModel>> loadAnswers(String inspectionId) async {
    final list = await _db.getHotelAnswers(inspectionId);
    final map = <String, HotelAnswerModel>{};
    for (final a in list) {
      for (var i = 0; i < a.photos.length; i++) {
        a.photos[i] = await _toAbsolute(a.photos[i], inspectionId);
      }
      map[a.key] = a;
    }
    return map;
  }

  Future<void> saveAnswers(List<HotelAnswerModel> answers) async {
    if (answers.isEmpty) return;
    final rows = <HotelAnswerModel>[];
    for (final a in answers) {
      rows.add(a.copyWith(
        photos: [for (final ph in a.photos) await _toRelative(ph)],
      ));
    }
    await _db.saveHotelAnswers(rows);
  }

  // ===================== Files =====================

  Future<String> storePhoto({
    required String inspectionId,
    required int loopingId,
    required int itemId,
    required int slot,
    required String sourcePath,
  }) async {
    final d = await _dir(inspectionId);
    final ext = p.extension(sourcePath).isEmpty ? '.jpg' : p.extension(sourcePath);
    final target = p.join(d.path,
        'r${loopingId}_item_${itemId}_${slot}_${DateTime.now().millisecondsSinceEpoch}$ext');
    await File(sourcePath).copy(target);
    return target;
  }

  Future<String> storeSignature({
    required String inspectionId,
    required String who,
    required Uint8List bytes,
  }) async {
    final d = await _dir(inspectionId);
    final target =
        p.join(d.path, 'sign_${who}_${DateTime.now().millisecondsSinceEpoch}.png');
    await File(target).writeAsBytes(bytes, flush: true);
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

  Future<String> photoBase64(String? path) async {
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
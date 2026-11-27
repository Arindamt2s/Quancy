import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/Rodent/Model/RodentModels.dart';

/// Rodent tables and queries (same idea as CampDB): DBManager only creates
/// the tables (v31) and clears the session tables on logout.
///
/// Files (photos + signature) are stored as RELATIVE paths under
/// [fileBaseDir]/<inspection_id>/.
class RodentDB {
  RodentDB._();

  static const String tableComplaint = 'rodent_complaints';
  static const String tableSchedule = 'rodent_schedules';
  static const String tableSection = 'rodent_sections';
  static const String tableItem = 'rodent_items';
  static const String tableInspection = 'RodentInspection';
  static const String tableAnswer = 'RodentInspectionAnswer';

  static Future<Database> get _db => DBManager.instance.database;

  // =====================================================================
  // Tables
  // =====================================================================

  static Future<void> createTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableComplaint (
        id INTEGER PRIMARY KEY,
        complaint_number TEXT,
        date_received TEXT,
        status INTEGER,
        deleted_at TEXT,
        raw_json TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableSchedule (
        id INTEGER PRIMARY KEY,
        complaint_id INTEGER,
        inspector_id INTEGER,
        schedule_date TEXT,
        status INTEGER,
        deleted_at TEXT,
        raw_json TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_rodent_sched_complaint
      ON $tableSchedule (complaint_id)
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableSection (
        id INTEGER PRIMARY KEY,
        name TEXT,
        status INTEGER,
        sort_order INTEGER
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableItem (
        id INTEGER PRIMARY KEY,
        section_id INTEGER,
        code TEXT,
        name TEXT,
        status INTEGER,
        sort_order INTEGER
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableInspection (
        inspection_id TEXT PRIMARY KEY,
        user_id INTEGER NOT NULL,
        with_complaint INTEGER DEFAULT 1,
        complaint_id INTEGER,
        schedule_id INTEGER,
        server_inspection_id INTEGER,
        complaint_number TEXT,
        establishment_type TEXT,
        establishment_address TEXT,
        date_of_complaint TEXT,
        nature_of_complaint TEXT,
        date_of_inspection TEXT,
        inspector_id INTEGER,
        inspector_name TEXT,
        complainant_name TEXT,
        phone TEXT,
        total_ars_score TEXT,
        notes TEXT,
        lat TEXT,
        long TEXT,
        baiting TEXT,
        inspector_sign_path TEXT,
        status TEXT NOT NULL DEFAULT 'incomplete',
        current_step INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_rodent_ins_user_status
      ON $tableInspection (user_id, status)
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableAnswer (
        inspection_id TEXT NOT NULL,
        section_id INTEGER,
        item_id INTEGER NOT NULL,
        status TEXT,
        comment TEXT,
        photo TEXT,
        uploaded INTEGER DEFAULT 0,
        updated_at TEXT,
        PRIMARY KEY (inspection_id, item_id)
      )
    ''');
  }

  /// Called from DBManager.clearSession (complaints / schedules belong to
  /// the logged-in account; inspections stay, filtered by user_id).
  static Future<void> clearSessionTables(DatabaseExecutor txn) async {
    await txn.delete(tableComplaint);
    await txn.delete(tableSchedule);
  }

  static Future<void> _replaceAll(
      String table, List<Map<String, dynamic>> rows) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.delete(table);
      final batch = txn.batch();
      for (final r in rows) {
        batch.insert(table, r, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }

  // =====================================================================
  // Complaints
  // =====================================================================

  static Future<void> saveComplaints(List<RodentComplaintModel> list) =>
      _replaceAll(tableComplaint, list.map((e) => e.toDb()).toList());

  /// Not deleted, newest complaint number first (CR-000021, CR-000020 …).
  static Future<List<RodentComplaintModel>> getComplaints() async {
    final db = await _db;
    final rows = await db.query(
      tableComplaint,
      where: "IFNULL(deleted_at, '') = '' AND IFNULL(status, 1) != 0",
      orderBy: 'id DESC',
    );
    return rows.map(RodentComplaintModel.fromDb).toList();
  }

  static Future<RodentComplaintModel?> getComplaintById(int id) async {
    final db = await _db;
    final rows =
        await db.query(tableComplaint, where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : RodentComplaintModel.fromDb(rows.first);
  }

  // =====================================================================
  // Schedules
  // =====================================================================

  static Future<void> saveSchedules(List<RodentScheduleModel> list) =>
      _replaceAll(tableSchedule, list.map((e) => e.toDb()).toList());

  /// All active schedules, newest schedule date first (Schedule list).
  static Future<List<RodentScheduleModel>> getSchedules() async {
    final db = await _db;
    final rows = await db.query(
      tableSchedule,
      where: "IFNULL(deleted_at, '') = '' AND IFNULL(status, 1) != 0",
      orderBy: "IFNULL(schedule_date, '') DESC, id DESC",
    );
    return rows.map(RodentScheduleModel.fromDb).toList();
  }

  static Future<RodentScheduleModel?> getScheduleById(int id) async {
    final db = await _db;
    final rows =
        await db.query(tableSchedule, where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : RodentScheduleModel.fromDb(rows.first);
  }

  /// The schedule of [complaintId] (newest when there are several).
  static Future<RodentScheduleModel?> getScheduleForComplaint(
      int complaintId) async {
    final db = await _db;
    final rows = await db.query(
      tableSchedule,
      where: "complaint_id = ? AND IFNULL(deleted_at, '') = '' "
          'AND IFNULL(status, 1) != 0',
      whereArgs: [complaintId],
      orderBy: 'id DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : RodentScheduleModel.fromDb(rows.first);
  }

  // =====================================================================
  // Checklist
  // =====================================================================

  static Future<void> saveChecklist(
    List<RodentSectionModel> sections,
    List<RodentItemModel> items,
  ) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.delete(tableSection);
      await txn.delete(tableItem);
      final batch = txn.batch();
      for (var i = 0; i < sections.length; i++) {
        batch.insert(tableSection, sections[i].toDb(sortOrder: i),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (var i = 0; i < items.length; i++) {
        batch.insert(tableItem, items[i].toDb(sortOrder: i),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }

  /// Active sections in API order with their active items (empty sections
  /// are left out).
  static Future<List<RodentSectionModel>> getChecklist() async {
    final db = await _db;
    final sRows = await db.query(tableSection,
        where: 'IFNULL(status, 1) = 1', orderBy: 'sort_order ASC, id ASC');
    final iRows = await db.query(tableItem,
        where: 'IFNULL(status, 1) = 1', orderBy: 'sort_order ASC, id ASC');
    final bySection = <int, List<RodentItemModel>>{};
    for (final r in iRows) {
      final item = RodentItemModel.fromJson(r);
      bySection.putIfAbsent(item.sectionId, () => []).add(item);
    }
    final sections = sRows
        .map(RodentSectionModel.fromJson)
        .where((s) => (bySection[s.id] ?? const []).isNotEmpty)
        .map((s) => s.withItems(bySection[s.id]!))
        .toList();

    // Items whose parent_id is not in sections-list (or whose section is
    // inactive) still show, under their own heading, so nothing is lost.
    final known = sections.map((s) => s.id).toSet();
    final allSectionIds = sRows.map((r) => r['id']).toSet();
    for (final e in bySection.entries) {
      if (known.contains(e.key) || allSectionIds.contains(e.key)) continue;
      sections.add(RodentSectionModel(id: e.key, name: 'Section ${e.key}')
          .withItems(e.value));
    }
    return sections;
  }

  static Future<int> countActiveItems() async {
    final db = await _db;
    final r = await db.rawQuery(
        'SELECT COUNT(*) AS c FROM $tableItem WHERE IFNULL(status, 1) = 1');
    return Sqflite.firstIntValue(r) ?? 0;
  }

  // =====================================================================
  // Inspections
  // =====================================================================

  static Future<void> saveInspection(RodentInspectionModel i) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final values = {...i.toEstablishmentMap(), 'updated_at': now};
    final n = await db.update(tableInspection, values,
        where: 'inspection_id = ?', whereArgs: [i.inspectionId]);
    if (n == 0) {
      await db.insert(tableInspection, {...values, 'created_at': now});
    }
  }

  static Future<void> _update(
      String inspectionId, Map<String, Object?> values) async {
    final db = await _db;
    await db.update(
      tableInspection,
      {...values, 'updated_at': DateTime.now().toIso8601String()},
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
    );
  }

  static Future<void> updateStep(String inspectionId, int step) =>
      _update(inspectionId, {'current_step': step});

  static Future<void> saveInspector(
          String inspectionId, int? inspectorId, String name) =>
      _update(inspectionId, {'inspector_id': inspectorId, 'inspector_name': name});

  static Future<void> setServerInspectionId(String inspectionId, int id) =>
      _update(inspectionId, {'server_inspection_id': id});

  static Future<void> saveFinalSubmit(
    String inspectionId, {
    required String totalArsScore,
    required String notes,
    required String lat,
    required String long,
    required String baiting,
    required String? inspectorSignPath,
  }) =>
      _update(inspectionId, {
        'total_ars_score': totalArsScore,
        'notes': notes,
        'lat': lat,
        'long': long,
        'baiting': baiting,
        'inspector_sign_path': inspectorSignPath,
      });

  static Future<RodentInspectionModel?> getInspectionById(
      String inspectionId) async {
    final db = await _db;
    final rows = await db.query(tableInspection,
        where: 'inspection_id = ?', whereArgs: [inspectionId], limit: 1);
    return rows.isEmpty ? null : RodentInspectionModel.fromMap(rows.first);
  }

  static Future<List<RodentInspectionModel>> getIncompleteInspections(
      int userId) async {
    final db = await _db;
    final rows = await db.query(
      tableInspection,
      where: 'user_id = ? AND status = ?',
      whereArgs: [userId, RodentInspectionModel.statusIncomplete],
      orderBy: 'updated_at DESC',
    );
    return rows.map(RodentInspectionModel.fromMap).toList();
  }

  /// Saved (not submitted) inspection started from [scheduleId], so
  /// tapping the same schedule again continues it.
  static Future<RodentInspectionModel?> getIncompleteForSchedule(
      int userId, int scheduleId) async {
    final db = await _db;
    final rows = await db.query(
      tableInspection,
      where: 'user_id = ? AND status = ? AND schedule_id = ?',
      whereArgs: [userId, RodentInspectionModel.statusIncomplete, scheduleId],
      orderBy: 'updated_at DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : RodentInspectionModel.fromMap(rows.first);
  }

  /// inspection_id → number of items answered ✓ / ✗.
  static Future<Map<String, int>> getAnsweredCounts(int userId) async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT a.inspection_id AS id, COUNT(*) AS c
      FROM $tableAnswer a
      INNER JOIN $tableInspection i ON i.inspection_id = a.inspection_id
      WHERE i.user_id = ? AND IFNULL(a.status, '') != ''
      GROUP BY a.inspection_id
    ''', [userId]);
    return {
      for (final r in rows) r['id'].toString(): (r['c'] as num?)?.toInt() ?? 0,
    };
  }

  /// Deletes an inspection, its answers and its files.
  static Future<void> deleteInspection(String inspectionId) async {
    final db = await _db;
    await db.transaction((txn) async {
      for (final t in [tableAnswer, tableInspection]) {
        await txn.delete(t, where: 'inspection_id = ?', whereArgs: [inspectionId]);
      }
    });
    try {
      final dir = Directory(join(await fileBaseDir(), inspectionId));
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (e) {
      debugPrint('⚠️ Delete rodent inspection files error: $e');
    }
  }

  // =====================================================================
  // Answers
  // =====================================================================

  /// Empty answers (no ✓/✗, no comment, no photo) delete their row.
  static Future<void> saveAnswers(List<RodentAnswerModel> answers) async {
    if (answers.isEmpty) return;
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      for (final a in answers) {
        if (a.isEmpty) {
          await txn.delete(tableAnswer,
              where: 'inspection_id = ? AND item_id = ?',
              whereArgs: [a.inspectionId, a.itemId]);
        } else {
          await txn.insert(tableAnswer, {...a.toDb(), 'updated_at': now},
              conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
    });
  }

  static Future<List<RodentAnswerModel>> getAnswers(String inspectionId) async {
    final db = await _db;
    final rows = await db.query(tableAnswer,
        where: 'inspection_id = ?', whereArgs: [inspectionId]);
    return rows.map(RodentAnswerModel.fromDb).toList();
  }

  /// Marks answers as sent to /rodent/inspection-item (not sent again on a
  /// retry).
  static Future<void> markAnswersUploaded(
      String inspectionId, List<int> itemIds) async {
    if (itemIds.isEmpty) return;
    final db = await _db;
    await db.transaction((txn) async {
      for (final id in itemIds) {
        await txn.update(tableAnswer, {'uploaded': 1},
            where: 'inspection_id = ? AND item_id = ?',
            whereArgs: [inspectionId, id]);
      }
    });
  }

  // =====================================================================
  // Files (photos + signature)
  // =====================================================================

  static Future<String> fileBaseDir() async =>
      join(await getDatabasesPath(), 'rodent_inspection_files');

  static Future<String> _newFile(String inspectionId, String name) async {
    final dir = Directory(join(await fileBaseDir(), inspectionId));
    if (!await dir.exists()) await dir.create(recursive: true);
    return join(inspectionId, name);
  }

  /// Copies a picked photo into the inspection folder → RELATIVE path.
  static Future<String> storePhoto({
    required String inspectionId,
    required int itemId,
    required String sourcePath,
  }) async {
    final dot = sourcePath.lastIndexOf('.');
    final ext = (dot >= 0 && dot > sourcePath.lastIndexOf('/'))
        ? sourcePath.substring(dot)
        : '.jpg';
    final rel = await _newFile(inspectionId,
        'item_${itemId}_${DateTime.now().millisecondsSinceEpoch}$ext');
    await File(sourcePath).copy(join(await fileBaseDir(), rel));
    return rel;
  }

  /// Saves a signature PNG → RELATIVE path.
  static Future<String> storeSignature({
    required String inspectionId,
    required Uint8List bytes,
    String prefix = 'inspector_sign',
  }) async {
    final rel = await _newFile(
        inspectionId, '${prefix}_${DateTime.now().millisecondsSinceEpoch}.png');
    await File(join(await fileBaseDir(), rel)).writeAsBytes(bytes);
    return rel;
  }

  static Future<void> deleteFile(String? relative) async {
    if (relative == null || relative.trim().isEmpty) return;
    final full =
        isAbsolute(relative) ? relative : join(await fileBaseDir(), relative);
    try {
      final f = File(full);
      if (await f.exists()) await f.delete();
    } catch (e) {
      debugPrint('⚠️ Delete rodent file error: $e');
    }
  }
}

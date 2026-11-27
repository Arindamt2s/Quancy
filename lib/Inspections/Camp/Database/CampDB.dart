import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/Camp/Model/CampAnswerModel.dart';
import 'package:quincy/Inspections/Camp/Model/CampChecklistModel.dart';
import 'package:quincy/Inspections/Camp/Model/CampInspectionModel.dart';
import 'package:quincy/Inspections/Camp/Model/CampPermitModel.dart';
import 'package:quincy/Inspections/Camp/Schedule/Model/CampInspectionScheduleModel.dart';
import 'package:sqflite/sqflite.dart';

/// Nursing → Camp tables and queries.
///
/// Kept as an extension so DBManager only needs 3 small edits
/// (version 22, create the tables, clear permits/schedules on logout).
/// Use it like any DBManager method: `DBManager.instance.getCampPermits()`.
extension CampDB on DBManager {
  static const String tableCampPermit = 'camp_permits';
  static const String tableCampSection = 'camp_sections';
  static const String tableCampItem = 'camp_items';
  static const String tableCampInspection = 'CampInspection';
  static const String tableCampAnswer = 'CampInspectionAnswer';
  static const String tableCampFinal = 'CampInspectionFinal';
  static const String tableCampSchedules = 'camp_inspection_schedules';

  /// Called from DBManager._onCreate and _onUpgrade (v22).
  static Future<void> createTables(DatabaseExecutor db) async {
    // ---- Permits (GET /camp/get-permit-list-by-pagination) ----
    // Main fields as columns + the full API object in raw_json.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableCampPermit (
        id INTEGER PRIMARY KEY,
        permit_number TEXT,
        camp_name TEXT,
        camp_location TEXT,
        camp_city TEXT,
        camp_state TEXT,
        camp_zip TEXT,
        camp_phone TEXT,
        camp_owner TEXT,
        director_name TEXT,
        day_or_residential INTEGER,
        campers INTEGER,
        status INTEGER,
        isDelete INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT,
        raw_json TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_cp_name ON $tableCampPermit (camp_name)
    ''');

    // ---- Checklist: sections → items (no sub-sections) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableCampSection (
        id INTEGER PRIMARY KEY,
        name TEXT,
        status TEXT,
        deleted_at TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableCampItem (
        id INTEGER PRIMARY KEY,
        camp_section_id INTEGER NOT NULL,
        code TEXT,
        name TEXT,
        item_group_name TEXT,
        status TEXT,
        deleted_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_camp_item_section
      ON $tableCampItem (camp_section_id)
    ''');

    // ---- Establishment tab ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableCampInspection (
        inspection_id TEXT PRIMARY KEY,
        user_id INTEGER NOT NULL,
        permit_id INTEGER,
        schedule_id INTEGER NOT NULL DEFAULT 0,
        server_inspection_id INTEGER,
        camp_name TEXT NOT NULL,
        permit_number TEXT,
        address TEXT,
        owner_operator TEXT,
        off_season_address TEXT,
        camp_director TEXT,
        phone TEXT,
        camp_type TEXT,
        water_source TEXT,
        camper_capacity TEXT,
        inspection_date TEXT NOT NULL,
        inspector TEXT,
        inspector_id INTEGER,
        status TEXT NOT NULL DEFAULT 'incomplete',
        current_step INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_ci_user_status
      ON $tableCampInspection (user_id, status)
    ''');

    // ---- Inspection Form answers (photo_1..4 = relative file paths) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableCampAnswer (
        inspection_id TEXT NOT NULL,
        item_id INTEGER NOT NULL,
        result TEXT,
        comment TEXT,
        photo_1 TEXT,
        photo_2 TEXT,
        photo_3 TEXT,
        photo_4 TEXT,
        updated_at TEXT,
        PRIMARY KEY (inspection_id, item_id)
      )
    ''');

    // ---- Final Submit (signature = relative file path) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableCampFinal (
        inspection_id TEXT PRIMARY KEY,
        signature TEXT,
        updated_at TEXT
      )
    ''');

    // ---- Schedules (GET /camp/get-inspection-shedules-by-pagination) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableCampSchedules (
        id INTEGER PRIMARY KEY,
        camp_permit_id INTEGER,
        inspector_id INTEGER,
        job_code TEXT,
        schedule_date TEXT,
        schedule_time TEXT,
        inspection_status INTEGER,
        status INTEGER,
        inspector_first_name TEXT,
        inspector_last_name TEXT,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_cs_date ON $tableCampSchedules (schedule_date)
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_cs_permit ON $tableCampSchedules (camp_permit_id)
    ''');
  }

  // ---------------------------------------------------------------- files

  /// Camp photos and signatures: <base>/<inspection_id>/…
  /// The DB stores paths RELATIVE to this folder (safe across app updates).
  Future<String> campInspectionFileBaseDir() async =>
      join(await getDatabasesPath(), 'camp_inspection_files');

  /// Relative DB path → absolute path, or null if missing on the device.
  Future<String?> resolveCampFile(String? path) async {
    if (path == null || path.trim().isEmpty) return null;
    final full =
        isAbsolute(path) ? path : join(await campInspectionFileBaseDir(), path);
    return File(full).existsSync() ? full : null;
  }

  // ---------------------------------------------------------------- helpers

  Future<void> _campReplaceAll(
      String table, List<Map<String, Object?>> rows) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(table);
      final batch = txn.batch();
      for (final r in rows) {
        batch.insert(table, r, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }

  int? _campInt(Object? v) => v is int ? v : int.tryParse('${v ?? ''}');

  // ---------------------------------------------------------------- permits

  Future<void> saveCampPermits(List<CampPermitModel> list) =>
      _campReplaceAll(tableCampPermit, list.map((e) => e.toDb()).toList());

  Future<List<CampPermitModel>> getCampPermits() async {
    final db = await database;
    final rows = await db.query(
      tableCampPermit,
      where: "IFNULL(isDelete, 0) = 0 AND IFNULL(deleted_at, '') = ''",
      orderBy: 'camp_name COLLATE NOCASE ASC, id DESC',
    );
    return rows.map(CampPermitModel.fromDb).toList();
  }

  Future<CampPermitModel?> getCampPermitById(int id) async {
    final db = await database;
    final rows = await db.query(tableCampPermit,
        where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isNotEmpty ? CampPermitModel.fromDb(rows.first) : null;
  }

  // ---------------------------------------------------------------- checklist

  /// Replaces sections and items in ONE transaction.
  Future<void> saveCampChecklist(CampChecklistData data) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(tableCampSection);
      await txn.delete(tableCampItem);
      final batch = txn.batch();
      for (final s in data.sections) {
        batch.insert(tableCampSection, s.toDb(),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final i in data.items) {
        batch.insert(tableCampItem, i.toDb(),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }

  /// Active sections with their active items (API order = id).
  Future<List<CampChecklistSectionNode>> getCampChecklistTree() async {
    final db = await database;
    final s = await db.query(tableCampSection, orderBy: 'id');
    final i = await db.query(tableCampItem, orderBy: 'id');
    return CampChecklistData.buildTree(
      s.map(CampSectionModel.fromDb).toList(),
      i.map(CampItemModel.fromDb).toList(),
    );
  }

  // ---------------------------------------------------------------- inspections

  /// Insert or update. An update keeps created_at and server_inspection_id.
  Future<void> saveCampInspection(CampInspectionModel inspection) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final values = {...inspection.toMap(), 'updated_at': now};
    final changed = await db.update(
      tableCampInspection,
      values,
      where: 'inspection_id = ?',
      whereArgs: [inspection.inspectionId],
    );
    if (changed == 0) {
      await db.insert(tableCampInspection, {...values, 'created_at': now});
    }
  }

  Future<void> updateCampInspectionStep(String inspectionId, int step) async {
    final db = await database;
    await db.update(
      tableCampInspection,
      {'current_step': step, 'updated_at': DateTime.now().toIso8601String()},
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
    );
  }

  /// Id returned by POST /camp/inspection, so a retry after a failed
  /// items call does not create the inspection twice.
  Future<void> setCampServerInspectionId(
      String inspectionId, int serverId) async {
    final db = await database;
    await db.update(
      tableCampInspection,
      {'server_inspection_id': serverId},
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
    );
  }

  Future<CampInspectionModel?> getCampInspectionById(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableCampInspection,
        where: 'inspection_id = ?', whereArgs: [inspectionId], limit: 1);
    return rows.isNotEmpty ? CampInspectionModel.fromMap(rows.first) : null;
  }

  Future<List<CampInspectionModel>> getIncompleteCampInspections(
      int userId) async {
    final db = await database;
    final rows = await db.query(
      tableCampInspection,
      where: 'user_id = ? AND status = ?',
      whereArgs: [userId, CampInspectionModel.statusIncomplete],
      orderBy: 'updated_at DESC',
    );
    return rows.map(CampInspectionModel.fromMap).toList();
  }

  /// inspection_id → number of answered items.
  Future<Map<String, int>> getCampAnsweredCounts(int userId) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT a.inspection_id AS id, COUNT(*) AS c
      FROM $tableCampAnswer a
      INNER JOIN $tableCampInspection i ON i.inspection_id = a.inspection_id
      WHERE i.user_id = ? AND IFNULL(a.result, '') != ''
      GROUP BY a.inspection_id
    ''', [userId]);
    return {
      for (final r in rows) r['id'].toString(): (r['c'] as num?)?.toInt() ?? 0,
    };
  }

  // ---------------------------------------------------------------- answers

  /// Empty answers delete their row.
  Future<void> saveCampAnswers(List<CampAnswerModel> answers) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      for (final a in answers) {
        if (a.isEmpty) {
          await txn.delete(
            tableCampAnswer,
            where: 'inspection_id = ? AND item_id = ?',
            whereArgs: [a.inspectionId, a.itemId],
          );
        } else {
          await txn.insert(
            tableCampAnswer,
            {...a.toMap(), 'updated_at': now},
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
    });
  }

  Future<List<CampAnswerModel>> getCampAnswers(String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableCampAnswer,
        where: 'inspection_id = ?', whereArgs: [inspectionId]);
    return rows.map(CampAnswerModel.fromMap).toList();
  }

  // ---------------------------------------------------------------- final

  Future<void> saveCampFinal(CampFinalModel data) async {
    final db = await database;
    await db.insert(
      tableCampFinal,
      {...data.toMap(), 'updated_at': DateTime.now().toIso8601String()},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<CampFinalModel?> getCampFinal(String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableCampFinal,
        where: 'inspection_id = ?', whereArgs: [inspectionId], limit: 1);
    return rows.isNotEmpty ? CampFinalModel.fromMap(rows.first) : null;
  }

  /// Deletes a Camp inspection, its answers, final row and files.
  Future<void> deleteCampInspection(String inspectionId) async {
    final db = await database;
    await db.transaction((txn) async {
      for (final t in [tableCampAnswer, tableCampFinal, tableCampInspection]) {
        await txn.delete(t,
            where: 'inspection_id = ?', whereArgs: [inspectionId]);
      }
    });
    try {
      final dir =
          Directory(join(await campInspectionFileBaseDir(), inspectionId));
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (e) {
      debugPrint('⚠️ Delete camp inspection files error: $e');
    }
  }

  // ---------------------------------------------------------------- schedules

  Future<void> saveCampInspectionSchedules(
          List<CampInspectionScheduleModel> list) =>
      _campReplaceAll(tableCampSchedules, list.map((e) => e.toDb()).toList());

  Future<List<CampInspectionScheduleModel>> getCampInspectionSchedules({
    int? inspectorId,
    bool activeOnly = true,
  }) async {
    final db = await database;
    final where = <String>[];
    final args = <Object?>[];
    if (activeOnly) {
      where.add("IFNULL(s.deleted_at, '') = '' AND IFNULL(s.status, 1) != 0");
    }
    if (inspectorId != null) {
      where.add('s.inspector_id = ?');
      args.add(inspectorId);
    }
    final rows = await db.rawQuery('''
      SELECT
        s.*,
        p.camp_name       AS permit_camp_name,
        p.permit_number   AS permit_permit_number,
        p.camp_location   AS permit_camp_location,
        p.camp_city       AS permit_camp_city,
        p.camp_state      AS permit_camp_state,
        p.camp_zip        AS permit_camp_zip,
        u.first_name      AS insp_first_name,
        u.last_name       AS insp_last_name
      FROM $tableCampSchedules s
      LEFT JOIN $tableCampPermit p ON p.id = s.camp_permit_id
      LEFT JOIN ${DBManager.tableInspector} u ON u.id = s.inspector_id
      ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'}
      ORDER BY
        CASE WHEN IFNULL(s.schedule_date, '') = '' THEN 1 ELSE 0 END ASC,
        s.schedule_date ASC,
        s.schedule_time ASC,
        s.id ASC
    ''', args);
    return rows.map(CampInspectionScheduleModel.fromDb).toList();
  }

  /// The schedule of [permitId] closest to [inspectionDate] (yyyy-MM-dd);
  /// null when the permit has no schedule.
  Future<int?> getCampScheduleIdForPermit(
      int? permitId, String inspectionDate) async {
    if (permitId == null || permitId <= 0) return null;
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT id FROM $tableCampSchedules
      WHERE camp_permit_id = ?
        AND IFNULL(deleted_at, '') = ''
        AND IFNULL(status, 1) != 0
      ORDER BY
        ABS(julianday(IFNULL(NULLIF(substr(schedule_date, 1, 10), ''), '9999-12-31'))
            - julianday(?)) ASC,
        id DESC
      LIMIT 1
    ''', [permitId, inspectionDate]);
    if (rows.isEmpty) return null;
    final id = _campInt(rows.first['id']);
    return (id != null && id > 0) ? id : null;
  }

  // ---------------------------------------------------------------- logout

  /// Called from DBManager.clearSession (inside its transaction).
  static Future<void> clearSessionTables(DatabaseExecutor txn) async {
    await txn.delete(tableCampPermit);
    await txn.delete(tableCampSchedules);
  }
}

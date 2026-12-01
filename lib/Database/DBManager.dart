import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart';


import 'package:quincy/Inspections/Camp/Database/CampDB.dart';
import 'package:quincy/Inspections/Rodent/Database/RodentDB.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtAnswerModel.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtInspectionModel.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtItemModel.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtPermitModel.dart';
import 'package:quincy/Inspections/BodyArtBuilding/Model/BuildingBodyArtInspectionModel.dart';
import 'package:quincy/Inspections/BodyArtBuilding/Model/BuildingBodyArtModels.dart';
import 'package:quincy/Inspections/Hotel/Model/HotelModels.dart';
import 'package:quincy/Inspections/MobileFood/Model/MobileFoodFinalSubmitModel.dart';
import 'package:quincy/Inspections/Pool/Model/PoolFinalSubmitModel.dart';
import 'package:quincy/Inspections/Pool/Model/PoolInspectionAnswerModel.dart';
import 'package:quincy/Inspections/Pool/Model/PoolInspectionModel.dart';
import 'package:quincy/Inspections/Pool/Model/PoolItemModel.dart';
import 'package:quincy/Inspections/Pool/Model/PoolPermitModel.dart';
import 'package:quincy/Inspections/Pool/Schedule/Model/PoolInspectionScheduleModel.dart';
import 'package:quincy/Inspections/MobileFood/Model/MobileFoodInspectionAnswerModel.dart';
import 'package:quincy/Inspections/MobileFood/Model/MobileFoodInspectionModel.dart';
import 'package:quincy/Inspections/Food/Model/FoodPermitModel.dart';
import 'package:quincy/Inspections/Food/Model/FoodInspectionModel.dart';
import 'package:quincy/Inspections/Food/Model/FoodSectionModel.dart';
import 'package:quincy/Inspections/Food/Schedule/Model/FoodInspectionScheduleModel.dart';
import 'package:quincy/Inspections/TempFood/Model/TempFoodInspectionModel.dart';
import 'package:quincy/Inspections/TempFood/Model/TempFoodPermitModel.dart';
import 'package:quincy/Inspections/TempFood/Model/TempFoodSectionModel.dart';
import 'package:quincy/Inspections/TempFood/Schedule/Model/TempFoodInspectionScheduleModel.dart';
import 'package:quincy/Inspections/Tobacco/Model/TobaccoInspectionModel.dart';
import 'package:quincy/Inspections/Tobacco/Model/TobaccoPermitModel.dart';
import 'package:quincy/Inspections/Tobacco/Model/TobaccoSectionModel.dart';
import 'package:quincy/Inspections/Tobacco/Schedule/Model/TobaccoInspectionScheduleModel.dart';
import 'package:quincy/Inspections/Vacancy/Model/VacancyAnswerModel.dart';
import 'package:quincy/Inspections/Vacancy/Model/VacancyChecklistModels.dart';
import 'package:quincy/Inspections/Vacancy/Model/VacancyInspectionModel.dart';
import 'package:quincy/Inspections/Vacancy/Model/VacancyPermitModel.dart';
import 'package:quincy/Inspections/Vacancy/Schedule/Model/VacancyInspectionScheduleModel.dart';
import 'package:quincy/Inspections/Rooming/Model/RoomingAnswerModel.dart';
import 'package:quincy/Inspections/Rooming/Model/RoomingChecklistModels.dart';
import 'package:quincy/Inspections/Rooming/Model/RoomingInspectionModel.dart';
import 'package:quincy/Inspections/Rooming/Model/RoomingPermitModel.dart';
import 'package:quincy/Inspections/Rooming/Schedule/Model/RoomingInspectionScheduleModel.dart';
import 'package:quincy/Inspections/ShortTermRental/Model/ShortTermRentalAnswerModel.dart';
import 'package:quincy/Inspections/ShortTermRental/Model/ShortTermRentalChecklistModels.dart';
import 'package:quincy/Inspections/ShortTermRental/Model/ShortTermRentalInspectionModel.dart';
import 'package:quincy/Inspections/ShortTermRental/Model/ShortTermRentalPermitModel.dart';
import 'package:quincy/Inspections/ShortTermRental/Schedule/Model/ShortTermRentalInspectionScheduleModel.dart';
import 'package:quincy/Inspections/IceRink/Model/IceRinkAnswerModel.dart';
import 'package:quincy/Inspections/IceRink/Model/IceRinkChecklistModels.dart';
import 'package:quincy/Inspections/IceRink/Model/IceRinkInspectionModel.dart';
import 'package:quincy/Inspections/IceRink/Model/IceRinkPermitModel.dart';
import 'package:quincy/Inspections/Tanning/Model/TanningAnswerModel.dart';
import 'package:quincy/Inspections/Tanning/Model/TanningChecklistModels.dart';
import 'package:quincy/Inspections/Tanning/Model/TanningInspectionModel.dart';
import 'package:quincy/Inspections/Tanning/Model/TanningPermitModel.dart';
import 'package:quincy/Inspections/Tanning/Schedule/Model/TanningInspectionScheduleModel.dart';
import 'package:quincy/Inspections/Housing/Model/HousingAnswerModel.dart';
import 'package:quincy/Inspections/Housing/Model/HousingChecklistModels.dart';
import 'package:quincy/Inspections/Housing/Model/HousingInspectionModel.dart';
import 'package:quincy/Inspections/Housing/Model/HousingPermitModel.dart';
import 'package:quincy/Inspections/Housing/Schedule/Model/HousingInspectionScheduleModel.dart';
import 'package:quincy/Inspections/MobileFood/Model/MobileFoodOperationTypeModel.dart';
import 'package:quincy/Inspections/MobileFood/Model/MobileFoodPermitModel.dart';
import 'package:quincy/Inspections/MobileFood/Model/MobileFoodSectionModel.dart';
import 'package:quincy/Inspections/MobileFood/Model/MobileFoodTemperatureModel.dart';
import 'package:quincy/Inspections/MobileFood/Schedule/Model/MobileFoodInspectionscheduleModel.dart';
import 'package:quincy/InspectionPurpose/Model/InspectionPurposeModel.dart';
import 'package:quincy/Inspector/Model/InspectorModel.dart';
import 'package:quincy/Login/Model/LoginModel.dart';
import 'package:sqflite/sqflite.dart';

class DBManager {
  DBManager._internal();
  static final DBManager instance = DBManager._internal();

  static const String _dbName = 'quincy_auth.db';

  // v2: app_mode, v3: mobile_food_permits, v4: MobileFoodInspection,
  // v5: mobile food sections / section parts / items,
  // v6: MobileFoodInspectionAnswer (checklist answers + photo paths),
  // v7: MobileFoodTemperature (temperature observation rows),
  // v8: mobile_food_operation_types,
  // v9: MobileFoodInspectionFinal (Final Submit tab + signatures),
  // v10: inspectors (GET /inspector),
  // v11: mobile_food_inspection_schedules (GET /mobile-food/get-inspection-shedules)
  // v12: mobile_food_inspection_schedules.previous_inspection_id
  // v13: food_permits (GET /food/get-permit-list)
  // v14: Food checklist (food_sections / food_section_parts / food_items)
  //      + FoodInspection, FoodInspectionAnswer, FoodTemperature,
  //        FoodInspectionFinal
  // v15: food_inspection_schedules (GET /food/get-inspection-shedules)
  // v16: FoodInspection.inspector_id (selected inspector's id)
  // v17: Temporary Food – temp_food_permits, temp_food_sections /
  //      _section_parts / _items, TempFoodInspection (+ inspector_id),
  //      TempFoodInspectionAnswer, TempFoodTemperature,
  //      TempFoodInspectionFinal, temp_food_inspection_schedules
  // v18: Tobacco – tobacco_permits, tobacco_sections / _sub_sections /
  //      _items, TobaccoInspection (+ schedule_id), TobaccoInspectionAnswer,
  //      TobaccoInspectionFinal, tobacco_inspection_schedules
  // v19: TobaccoInspectionFinal.operation_type_id / operation_type_name
  // v20: TobaccoInspection.server_inspection_id (id from /tobacco/inspection)
  // v21: Pool – pool_permits, pool_items, PoolInspection,
  //      PoolInspectionAnswer, PoolInspectionFinal, pool_inspection_schedules
  // v22: Nursing → Camp – camp_permits, camp_sections, camp_items,
  //      CampInspection, CampInspectionAnswer, CampInspectionFinal,
  //      camp_inspection_schedules (see Inspections/Camp/Database/CampDB.dart)
  // v23: Nursing → Body Art – body_art_permits, body_art_items,
  //      BodyArtInspection (Establishment + Final Submit),
  //      BodyArtInspectionAnswer
  // v24: Building → Body Art – body_art_building_permits,
  //      body_art_building_sections, body_art_building_items,
  //      BodyArtBuildingInspection (+ schedule_id, server_inspection_id),
  //      BodyArtBuildingInspectionAnswer,
  //      body_art_building_inspection_schedules
  // v25: BodyArtBuildingInspection.document_path / document_name
  //      (Final Submit → Browse document, sent as "document")
  // v26: Hotel – hotel_permits, hotel_sections, hotel_items,
  //      HotelInspection (Establishment + Final Submit), HotelInspectionRoom
  //      (looping_id / room_no), HotelInspectionAnswer (per room + item),
  //      hotel_inspection_schedules
  // v27: Vacancy – vacancy_permits, vacancy_sections, vacancy_items,
  //      VacancyInspection (Establishment + Final Submit + section copies),
  //      VacancyInspectionAnswer (per section copy / looping_id + item),
  //      vacancy_inspection_schedules
  // v28: Housing – housing_permits, housing_sections, housing_items,
  //      HousingInspection, HousingInspectionAnswer,
  //      housing_inspection_schedules (same layout as Vacancy)
  // v29: housing_permits – complaint_id, inspector_id, job_code,
  //      schedule_date, inspection_status (new permit list response)
  // v30: HousingInspection – person_incharge_name, person_incharge_sign_path,
  //      person_incharge_sign_date (Final Submit)
  // v31: Rodent – rodent_complaints, rodent_schedules, rodent_sections,
  //      rodent_items, RodentInspection, RodentInspectionAnswer
  //      (see Inspections/Rodent/Database/RodentDB.dart)
  // v32: Rooming – rooming_permits, rooming_sections, rooming_items,
  //      RoomingInspection (Establishment + Final Submit + section copies),
  //      RoomingInspectionAnswer (per section copy / looping_id + item),
  //      rooming_inspection_schedules
  // v33: Short Term Rental – short_term_rental_permits,
  //      short_term_rental_sections, short_term_rental_items,
  //      ShortTermRentalInspection, ShortTermRentalInspectionAnswer,
  //      short_term_rental_inspection_schedules (same layout as Vacancy)
  // v34: Tanning – tanning_permits, tanning_items (no sections),
  //      TanningInspection (Establishment + Final Submit),
  //      TanningInspectionAnswer (per item), tanning_inspection_schedules
  // v35: Ice Rink – ice_rink_permits, ice_rink_sections, ice_rink_items,
  //      IceRinkInspection (Establishment + Air Test + Final Submit),
  //      IceRinkInspectionAnswer (per item; no schedules)
  // v36: inspection_purposes (GET /<type>/inspection-purpose, one list per
  //      inspection type) + IceRinkInspection.purpose_id
  static const int _dbVersion = 36;

  static const String tableUser = 'users';
  static const String tableAuth = 'auth_session';
  static const String tableMobileFoodPermit = 'mobile_food_permits';
  static const String tableMobileFoodInspection = 'MobileFoodInspection';
  static const String tableMobileFoodSection = 'mobile_food_sections';
  static const String tableMobileFoodSectionPart = 'mobile_food_section_parts';
  static const String tableMobileFoodItem = 'mobile_food_items';
  static const String tableMobileFoodAnswer = 'MobileFoodInspectionAnswer';
  static const String tableMobileFoodTemperature = 'MobileFoodTemperature';
  static const String tableMobileFoodOperationType =
      'mobile_food_operation_types';
  static const String tableMobileFoodFinal = 'MobileFoodInspectionFinal';
  static const String tableInspector = 'inspectors';

  /// Purpose of Inspection lists of every inspection type
  /// (module = InspectionPurposeModule.key).
  static const String tableInspectionPurpose = 'inspection_purposes';
  static const String tableMobileFoodSchedule =
      'mobile_food_inspection_schedules';
  static const String tableFoodPermit = 'food_permits';

  // ---- Food inspection ----
  static const String tableFoodSection = 'food_sections';
  static const String tableFoodSectionPart = 'food_section_parts';
  static const String tableFoodItem = 'food_items';
  static const String tableFoodInspection = 'FoodInspection';
  static const String tableFoodAnswer = 'FoodInspectionAnswer';
  static const String tableFoodTemperature = 'FoodTemperature';
  static const String tableFoodFinal = 'FoodInspectionFinal';
  static const String tableFoodInspectionSchedules =
      'food_inspection_schedules';

  // ---- Temporary Food inspection ----
  static const String tableTempFoodPermit = 'temp_food_permits';
  static const String tableTempFoodSection = 'temp_food_sections';
  static const String tableTempFoodSectionPart = 'temp_food_section_parts';
  static const String tableTempFoodItem = 'temp_food_items';
  static const String tableTempFoodInspection = 'TempFoodInspection';
  static const String tableTempFoodAnswer = 'TempFoodInspectionAnswer';
  static const String tableTempFoodTemperature = 'TempFoodTemperature';
  static const String tableTempFoodFinal = 'TempFoodInspectionFinal';
  // ---- Tobacco inspection ----
  static const String tableTobaccoPermit = 'tobacco_permits';
  static const String tableTobaccoSection = 'tobacco_sections';
  static const String tableTobaccoSubSection = 'tobacco_sub_sections';
  static const String tableTobaccoItem = 'tobacco_items';
  static const String tableTobaccoInspection = 'TobaccoInspection';
  static const String tableTobaccoAnswer = 'TobaccoInspectionAnswer';
  static const String tableTobaccoFinal = 'TobaccoInspectionFinal';
  static const String tableTobaccoInspectionSchedules =
      'tobacco_inspection_schedules';

  static const String tableTempFoodInspectionSchedules =
      'temp_food_inspection_schedules';

  // ---- Pool inspection ----
  static const String tablePoolPermit = 'pool_permits';
  static const String tablePoolItem = 'pool_items';
  static const String tablePoolInspection = 'PoolInspection';
  static const String tablePoolAnswer = 'PoolInspectionAnswer';
  static const String tablePoolFinal = 'PoolInspectionFinal';
  static const String tablePoolInspectionSchedules =
      'pool_inspection_schedules';

  // ---- Body Art inspection (no sections, no schedules) ----
  static const String tableBodyArtPermit = 'body_art_permits';
  static const String tableBodyArtItem = 'body_art_items';
  static const String tableBodyArtInspection = 'BodyArtInspection';
  static const String tableBodyArtAnswer = 'BodyArtInspectionAnswer';

  // ---- Building → Body Art (sections + schedules) ----
  static const String tableBodyArtBuildingPermit = 'body_art_building_permits';
  static const String tableBodyArtBuildingSection = 'body_art_building_sections';
  static const String tableBodyArtBuildingItem = 'body_art_building_items';
  static const String tableBodyArtBuildingInspection =
      'BodyArtBuildingInspection';
  static const String tableBodyArtBuildingAnswer =
      'BodyArtBuildingInspectionAnswer';
  static const String tableBodyArtBuildingInspectionSchedules =
      'body_art_building_inspection_schedules';

  // ---- Hotel (sections, rooms / looping, schedules) ----
  static const String tableHotelPermit = 'hotel_permits';
  static const String tableHotelSection = 'hotel_sections';
  static const String tableHotelItem = 'hotel_items';
  static const String tableHotelInspection = 'HotelInspection';
  static const String tableHotelRoom = 'HotelInspectionRoom';
  static const String tableHotelAnswer = 'HotelInspectionAnswer';
  static const String tableHotelInspectionSchedules =
      'hotel_inspection_schedules';

  // ---- Vacancy (sections with copies / looping, schedules) ----
  static const String tableVacancyPermit = 'vacancy_permits';
  static const String tableVacancySection = 'vacancy_sections';
  static const String tableVacancyItem = 'vacancy_items';
  static const String tableVacancyInspection = 'VacancyInspection';
  static const String tableVacancyAnswer = 'VacancyInspectionAnswer';
  static const String tableVacancyInspectionSchedules =
      'vacancy_inspection_schedules';

  // ---- Rooming (sections with copies / looping, schedules) ----
  static const String tableRoomingPermit = 'rooming_permits';
  static const String tableRoomingSection = 'rooming_sections';
  static const String tableRoomingItem = 'rooming_items';
  static const String tableRoomingInspection = 'RoomingInspection';
  static const String tableRoomingAnswer = 'RoomingInspectionAnswer';
  static const String tableRoomingInspectionSchedules =
      'rooming_inspection_schedules';

  // ---- ShortTermRental (sections with copies / looping, schedules) ----
  static const String tableShortTermRentalPermit = 'short_term_rental_permits';
  static const String tableShortTermRentalSection = 'short_term_rental_sections';
  static const String tableShortTermRentalItem = 'short_term_rental_items';
  static const String tableShortTermRentalInspection = 'ShortTermRentalInspection';
  static const String tableShortTermRentalAnswer = 'ShortTermRentalInspectionAnswer';
  static const String tableShortTermRentalInspectionSchedules =
      'short_term_rental_inspection_schedules';

  // ---- Tanning (items only, no sections; schedules) ----
  static const String tableTanningPermit = 'tanning_permits';
  static const String tableTanningItem = 'tanning_items';
  static const String tableTanningInspection = 'TanningInspection';
  static const String tableTanningAnswer = 'TanningInspectionAnswer';
  static const String tableTanningInspectionSchedules =
      'tanning_inspection_schedules';

  // ---- Ice Rink (sections + items, no schedules) ----
  static const String tableIceRinkPermit = 'ice_rink_permits';
  static const String tableIceRinkSection = 'ice_rink_sections';
  static const String tableIceRinkItem = 'ice_rink_items';
  static const String tableIceRinkInspection = 'IceRinkInspection';
  static const String tableIceRinkAnswer = 'IceRinkInspectionAnswer';

  // ---- Housing (sections with copies / looping, schedules) ----
  static const String tableHousingPermit = 'housing_permits';
  static const String tableHousingSection = 'housing_sections';
  static const String tableHousingItem = 'housing_items';
  static const String tableHousingInspection = 'HousingInspection';
  static const String tableHousingAnswer = 'HousingInspectionAnswer';
  static const String tableHousingInspectionSchedules =
      'housing_inspection_schedules';

  /// Only active, not-deleted rows
  static const String _activeWhere =
      "LOWER(IFNULL(status, 'active')) = 'active' AND IFNULL(deleted_at, '') = ''";

  Database? _database;

  Future<Database> get database async {
    _database ??= await _initDatabase();
    return _database!;
  }

  Future<String> getDatabasePath() async {
    final path = join(await getDatabasesPath(), _dbName);
    debugPrint('📂 DB path: $path');
    return path;
  }

  /// Folder where inspection item photos are stored as files.
  /// Each inspection gets its own sub-folder: <base>/<inspection_id>/
  Future<String> inspectionPhotoBaseDir() async =>
      join(await getDatabasesPath(), 'inspection_photos');

  /// Same as [inspectionPhotoBaseDir] for Food inspections.
  Future<String> foodInspectionPhotoBaseDir() async =>
      join(await getDatabasesPath(), 'food_inspection_photos');

  /// Same as [inspectionPhotoBaseDir] for Temporary Food inspections.
  Future<String> tempFoodInspectionPhotoBaseDir() async =>
      join(await getDatabasesPath(), 'temp_food_inspection_photos');

  /// Tobacco inspection files (signatures): <base>/<inspection_id>/
  Future<String> tobaccoInspectionFileBaseDir() async =>
      join(await getDatabasesPath(), 'tobacco_inspection_files');

  /// Pool inspection photos and signatures: <base>/<inspection_id>/
  Future<String> poolInspectionFileBaseDir() async =>
      join(await getDatabasesPath(), 'pool_inspection_files');

  /// Body Art inspection photos and signatures: <base>/<inspection_id>/
  Future<String> bodyArtInspectionFileBaseDir() async =>
      join(await getDatabasesPath(), 'body_art_inspection_files');

  /// Body Art Building photos and signatures: <base>/<inspection_id>/
  /// (the tables store paths RELATIVE to this folder).
  Future<String> bodyArtBuildingInspectionFileBaseDir() async =>
      join(await getDatabasesPath(), 'body_art_building_inspection_files');

  /// Hotel photos and signatures: <base>/<inspection_id>/
  /// (the tables store paths RELATIVE to this folder).
  Future<String> hotelInspectionFileBaseDir() async =>
      join(await getDatabasesPath(), 'hotel_inspection_files');

  /// Vacancy photos and signature: <base>/<inspection_id>/
  /// (the tables store paths RELATIVE to this folder).
  Future<String> vacancyInspectionFileBaseDir() async =>
      join(await getDatabasesPath(), 'vacancy_inspection_files');

  /// Housing photos and signature: <base>/<inspection_id>/
  /// (the tables store paths RELATIVE to this folder).
  Future<String> housingInspectionFileBaseDir() async =>
      join(await getDatabasesPath(), 'housing_inspection_files');

  /// Rooming photos and signatures: <base>/<inspection_id>/
  /// (the tables store paths RELATIVE to this folder).
  Future<String> roomingInspectionFileBaseDir() async =>
      join(await getDatabasesPath(), 'rooming_inspection_files');

  /// Short Term Rental photos and signature: <base>/<inspection_id>/
  /// (the tables store paths RELATIVE to this folder).
  Future<String> shortTermRentalInspectionFileBaseDir() async =>
      join(await getDatabasesPath(), 'short_term_rental_inspection_files');

  /// Tanning photos and signatures: <base>/<inspection_id>/
  /// (the tables store paths RELATIVE to this folder).
  Future<String> tanningInspectionFileBaseDir() async =>
      join(await getDatabasesPath(), 'tanning_inspection_files');

  /// Ice Rink photos and signatures: <base>/<inspection_id>/
  /// (the tables store paths RELATIVE to this folder).
  Future<String> iceRinkInspectionFileBaseDir() async =>
      join(await getDatabasesPath(), 'ice_rink_inspection_files');

  Future<Database> _initDatabase() async {
    final path = await getDatabasePath();
    return openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $tableUser (
        id INTEGER PRIMARY KEY,
        first_name TEXT,
        last_name TEXT,
        email TEXT,
        email_verified_at TEXT,
        role_id INTEGER,
        status INTEGER,
        profile_photo TEXT,
        deleted_at TEXT,
        created_at TEXT,
        updated_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE $tableAuth (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        user_id INTEGER NOT NULL,
        access_token TEXT NOT NULL,
        logged_in_at TEXT NOT NULL,
        app_mode TEXT
      )
    ''');

    await _createMobileFoodPermitTable(db);
    await _createMobileFoodInspectionTable(db);
    await _createMobileFoodChecklistTables(db);
    await _createMobileFoodAnswerTable(db);
    await _createMobileFoodTemperatureTable(db);
    await _createMobileFoodOperationTypeTable(db);
    await _createMobileFoodFinalTable(db);
    await _createInspectorTable(db);
    await _createMobileFoodScheduleTable(db);
    await _createFoodPermitTable(db);
    await _createFoodInspectionTables(db);
    await _createFoodScheduleTable(db);
    await _createTempFoodTables(db);
    await _createTobaccoTables(db);
    await _createPoolTables(db);
    await CampDB.createTables(db);
    await _createBodyArtTables(db);
    await _createBodyArtBuildingTables(db);
    await _createHotelTables(db);
    await _createVacancyTables(db);
    await _createHousingTables(db);
    await RodentDB.createTables(db);
    await _createRoomingTables(db);
    await _createShortTermRentalTables(db);
    await _createTanningTables(db);
    await _createIceRinkTables(db);
    await _createInspectionPurposeTable(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE $tableAuth ADD COLUMN app_mode TEXT');
    }
    if (oldVersion < 3) {
      await _createMobileFoodPermitTable(db);
    }
    if (oldVersion < 4) {
      await _createMobileFoodInspectionTable(db);
    }
    if (oldVersion < 5) {
      await _createMobileFoodChecklistTables(db);
    }
    if (oldVersion < 6) {
      await _createMobileFoodAnswerTable(db);
    }
    if (oldVersion < 7) {
      await _createMobileFoodTemperatureTable(db);
    }
    if (oldVersion < 8) {
      await _createMobileFoodOperationTypeTable(db);
    }
    if (oldVersion < 9) {
      await _createMobileFoodFinalTable(db);
    }
    if (oldVersion < 10) {
      await _createInspectorTable(db);
    }
    if (oldVersion < 11) {
      // New table already includes previous_inspection_id.
      await _createMobileFoodScheduleTable(db);
    } else if (oldVersion < 12) {
      // v11 table existed without the column → add it.
      await db.execute('ALTER TABLE $tableMobileFoodSchedule '
          'ADD COLUMN previous_inspection_id INTEGER');
    }
    if (oldVersion < 13) {
      await _createFoodPermitTable(db);
    }
    if (oldVersion < 14) {
      await _createFoodInspectionTables(db);
    }
    if (oldVersion < 15) {
      await _createFoodScheduleTable(db);
    }
    if (oldVersion < 16) {
      await _addColumnIfMissing(
          db, tableFoodInspection, 'inspector_id', 'INTEGER');
    }
    if (oldVersion < 17) {
      await _createTempFoodTables(db);
    }
    if (oldVersion < 18) {
      await _createTobaccoTables(db);
    }
    if (oldVersion < 19) {
      await _addColumnIfMissing(
          db, tableTobaccoFinal, 'operation_type_id', 'INTEGER');
      await _addColumnIfMissing(
          db, tableTobaccoFinal, 'operation_type_name', 'TEXT');
    }
    // After v18 so the table exists when upgrading from an older version.
    if (oldVersion < 20) {
      await _addColumnIfMissing(
          db, tableTobaccoInspection, 'server_inspection_id', 'INTEGER');
    }
    if (oldVersion < 21) {
      await _createPoolTables(db);
    }
    if (oldVersion < 22) {
      await CampDB.createTables(db);
    }
    if (oldVersion < 23) {
      await _createBodyArtTables(db);
    }
    if (oldVersion < 24) {
      await _createBodyArtBuildingTables(db);
    }
    // After v24 so the table exists when upgrading from an older version.
    if (oldVersion < 25) {
      await _addColumnIfMissing(
          db, tableBodyArtBuildingInspection, 'document_path', 'TEXT');
      await _addColumnIfMissing(
          db, tableBodyArtBuildingInspection, 'document_name', 'TEXT');
    }
    if (oldVersion < 26) {
      await _createHotelTables(db);
    }
    if (oldVersion < 27) {
      await _createVacancyTables(db);
    }
    if (oldVersion < 28) {
      await _createHousingTables(db);
    }
    if (oldVersion < 29) {
      // New Housing permit list response (complaint / job code / date).
      for (final col in const [
        ['complaint_id', 'INTEGER'],
        ['inspector_id', 'INTEGER'],
        ['job_code', 'TEXT'],
        ['schedule_date', 'TEXT'],
        ['inspection_status', 'INTEGER'],
      ]) {
        await _addColumnIfMissing(db, tableHousingPermit, col[0], col[1]);
      }
    }
    if (oldVersion < 30) {
      // Housing Final Submit – person in charge.
      for (final col in const [
        'person_incharge_name',
        'person_incharge_sign_path',
        'person_incharge_sign_date',
      ]) {
        await _addColumnIfMissing(db, tableHousingInspection, col, 'TEXT');
      }
    }
    if (oldVersion < 31) {
      await RodentDB.createTables(db);
    }
    if (oldVersion < 32) {
      await _createRoomingTables(db);
    }
    if (oldVersion < 33) {
      await _createShortTermRentalTables(db);
    }
    if (oldVersion < 34) {
      await _createTanningTables(db);
    }
    if (oldVersion < 35) {
      await _createIceRinkTables(db);
    }
    if (oldVersion < 36) {
      await _createInspectionPurposeTable(db);
      await _addColumnIfMissing(
          db, tableIceRinkInspection, 'purpose_id', 'INTEGER');
    }
  }

  /// ALTER TABLE … ADD COLUMN only when the column is not there yet
  /// (tables created by a newer CREATE already have it).
  Future<void> _addColumnIfMissing(
      DatabaseExecutor db, String table, String column, String type) async {
    final cols = await db.rawQuery('PRAGMA table_info($table)');
    if (cols.any((c) => c['name'] == column)) return;
    await db.execute('ALTER TABLE $table ADD COLUMN $column $type');
  }

  /// Pool: permits, questions, inspection tables and schedules.
  Future<void> _createPoolTables(DatabaseExecutor db) async {
    // ---- Permits (GET /pool/get-permit-list-by-pagination) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tablePoolPermit (
        id INTEGER PRIMARY KEY,
        permit_number TEXT,
        establishment_name TEXT,
        location TEXT,
        owner TEXT,
        type_of_pool TEXT,
        status TEXT,
        isDelete INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT,
        raw_json TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_pp_name
      ON $tablePoolPermit (establishment_name)
    ''');

    // ---- Questions (GET /pool/items-list), children have parent_id ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tablePoolItem (
        id INTEGER PRIMARY KEY,
        parent_id INTEGER,
        code TEXT,
        name TEXT,
        status TEXT,
        sort_order INTEGER,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_pool_item_parent
      ON $tablePoolItem (parent_id)
    ''');

    // ---- Establishment tab ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tablePoolInspection (
        inspection_id TEXT PRIMARY KEY,
        user_id INTEGER NOT NULL,
        permit_id INTEGER,
        server_inspection_id INTEGER,
        business_name TEXT NOT NULL,
        address TEXT,
        permit_number TEXT,
        pool_type TEXT,
        owner_name TEXT,
        owner_address TEXT,
        inspection_date TEXT NOT NULL,
        pool_capacity TEXT,
        treatment_method TEXT,
        bather_load TEXT,
        lifeguards TEXT,
        water_source TEXT,
        inspector TEXT,
        inspector_id INTEGER,
        status TEXT NOT NULL DEFAULT 'incomplete',
        current_step INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_pi_user_status
      ON $tablePoolInspection (user_id, status)
    ''');

    // ---- Inspection Form answers (photo_1..4 = relative file paths) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tablePoolAnswer (
        inspection_id TEXT NOT NULL,
        item_id INTEGER NOT NULL,
        result TEXT,
        comment TEXT,
        reading TEXT,
        photo_1 TEXT,
        photo_2 TEXT,
        photo_3 TEXT,
        photo_4 TEXT,
        updated_at TEXT,
        PRIMARY KEY (inspection_id, item_id)
      )
    ''');

    // ---- Final Submit (signature columns = relative file paths) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tablePoolFinal (
        inspection_id TEXT PRIMARY KEY,
        operator_signature TEXT,
        operator_name TEXT,
        inspector_signature TEXT,
        inspector_name TEXT,
        final_comment TEXT,
        updated_at TEXT
      )
    ''');

    // ---- Schedules (GET /pool/get-inspection-shedules-by-pagination) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tablePoolInspectionSchedules (
        id INTEGER PRIMARY KEY,
        pool_permit_id INTEGER,
        previous_inspection_id INTEGER,
        inspector_id INTEGER,
        job_code TEXT,
        schedule_date TEXT,
        inspection_status INTEGER,
        status INTEGER,
        inspector_first_name TEXT,
        inspector_last_name TEXT,
        inspector_nick_name TEXT,
        inspector_email TEXT,
        inspector_phone TEXT,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_ps_date
      ON $tablePoolInspectionSchedules (schedule_date)
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_ps_permit
      ON $tablePoolInspectionSchedules (pool_permit_id)
    ''');
  }

  /// Body Art: permits, checklist items, inspection + answers.
  Future<void> _createBodyArtTables(DatabaseExecutor db) async {
    // ---- Permits (GET /body-art/get-permit-list-by-pagination) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableBodyArtPermit (
        id INTEGER PRIMARY KEY,
        date TEXT,
        permit_number TEXT,
        facility_name TEXT,
        facility_address TEXT,
        city TEXT,
        state TEXT,
        zip TEXT,
        status TEXT,
        isDelete INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT,
        raw_json TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_bap_name
      ON $tableBodyArtPermit (facility_name)
    ''');

    // ---- Checklist (GET /body-art/items-list) – no sections ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableBodyArtItem (
        id INTEGER PRIMARY KEY,
        code TEXT,
        name TEXT,
        status INTEGER,
        answer_type TEXT,
        sort_order INTEGER
      )
    ''');

    // ---- Establishment + Final Submit (signature columns = file paths) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableBodyArtInspection (
        inspection_id TEXT PRIMARY KEY,
        user_id INTEGER NOT NULL,
        permit_id INTEGER,
        facility_name TEXT,
        permit_number TEXT,
        address TEXT,
        person_in_charge TEXT,
        body_piercing INTEGER DEFAULT 0,
        scarification INTEGER DEFAULT 0,
        tattooing INTEGER DEFAULT 0,
        branding INTEGER DEFAULT 0,
        inspection_type TEXT,
        inspection_date TEXT,
        inspector_id INTEGER,
        inspector_name TEXT,
        operator_sign_path TEXT,
        operator_sign_date TEXT,
        health_sign_path TEXT,
        health_sign_date TEXT,
        status TEXT NOT NULL DEFAULT 'incomplete',
        current_step INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_bai_user_status
      ON $tableBodyArtInspection (user_id, status)
    ''');

    // ---- Inspection Items answers (image..image3 = file paths) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableBodyArtAnswer (
        inspection_id TEXT NOT NULL,
        item_id INTEGER NOT NULL,
        status TEXT,
        comment TEXT,
        image TEXT,
        image1 TEXT,
        image2 TEXT,
        image3 TEXT,
        updated_at TEXT,
        PRIMARY KEY (inspection_id, item_id)
      )
    ''');
  }

  /// Building → Body Art: permits, sections, items, inspection + answers,
  /// schedules. Same shape as the Body Art (Nursing) tables, plus sections,
  /// schedules, schedule_id and server_inspection_id.
  Future<void> _createBodyArtBuildingTables(DatabaseExecutor db) async {
    // ---- Permits (GET /body-art/get-permit-list-by-pagination) ----
    // Same columns as body_art_permits → BodyArtPermitModel.toDb() fits.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableBodyArtBuildingPermit (
        id INTEGER PRIMARY KEY,
        date TEXT,
        permit_number TEXT,
        facility_name TEXT,
        facility_address TEXT,
        city TEXT,
        state TEXT,
        zip TEXT,
        status TEXT,
        isDelete INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT,
        raw_json TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_babp_name
      ON $tableBodyArtBuildingPermit (facility_name)
    ''');

    // ---- Sections (GET /body-art/sections-list) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableBodyArtBuildingSection (
        id INTEGER PRIMARY KEY,
        name TEXT,
        status INTEGER,
        sort_order INTEGER,
        raw_json TEXT
      )
    ''');

    // ---- Items (GET /body-art/items-list) → section_id ----
    // Same keys as BuildingBodyArtItemModel.toDb().
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableBodyArtBuildingItem (
        id INTEGER PRIMARY KEY,
        section_id INTEGER,
        code TEXT,
        name TEXT,
        status INTEGER,
        answer_type TEXT,
        sort_order INTEGER
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_babi_section
      ON $tableBodyArtBuildingItem (section_id)
    ''');

    // ---- Establishment + Final Submit (signature / document columns =
    //      relative file paths) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableBodyArtBuildingInspection (
        inspection_id TEXT PRIMARY KEY,
        user_id INTEGER NOT NULL,
        permit_id INTEGER,
        schedule_id INTEGER,
        server_inspection_id INTEGER,
        facility_name TEXT,
        permit_number TEXT,
        address TEXT,
        person_in_charge TEXT,
        body_piercing INTEGER DEFAULT 0,
        scarification INTEGER DEFAULT 0,
        tattooing INTEGER DEFAULT 0,
        branding INTEGER DEFAULT 0,
        inspection_type TEXT,
        inspection_date TEXT,
        inspector_id INTEGER,
        inspector_name TEXT,
        operator_sign_path TEXT,
        operator_sign_date TEXT,
        health_sign_path TEXT,
        health_sign_date TEXT,
        document_path TEXT,
        document_name TEXT,
        status TEXT NOT NULL DEFAULT 'incomplete',
        current_step INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_babins_user_status
      ON $tableBodyArtBuildingInspection (user_id, status)
    ''');

    // ---- Inspection Items answers (image..image3 = relative paths) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableBodyArtBuildingAnswer (
        inspection_id TEXT NOT NULL,
        item_id INTEGER NOT NULL,
        status TEXT,
        comment TEXT,
        image TEXT,
        image1 TEXT,
        image2 TEXT,
        image3 TEXT,
        updated_at TEXT,
        PRIMARY KEY (inspection_id, item_id)
      )
    ''');

    // ---- Schedules (GET /body-art/get-inspection-shedules-by-pagination) ----
    // Key columns for filtering / joining + the full API object.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableBodyArtBuildingInspectionSchedules (
        id INTEGER PRIMARY KEY,
        body_art_permit_id INTEGER,
        inspector_id INTEGER,
        schedule_date TEXT,
        status TEXT,
        deleted_at TEXT,
        raw_json TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_babs_date
      ON $tableBodyArtBuildingInspectionSchedules (schedule_date)
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_babs_inspector
      ON $tableBodyArtBuildingInspectionSchedules (inspector_id)
    ''');
  }

  /// Vacancy: permits, sections, items, inspection (Establishment + Final
  /// Submit + section copies), answers (per section copy / looping_id),
  /// schedules.
  Future<void> _createVacancyTables(DatabaseExecutor db) async {
    // ---- Permits (GET /vacancy/get-permit-list-by-pagination) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableVacancyPermit (
        id INTEGER PRIMARY KEY,
        permit_number TEXT,
        owner_name TEXT,
        owner_address TEXT,
        owner_phone TEXT,
        rental_address TEXT,
        assigned_to INTEGER,
        status TEXT,
        isDelete INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT,
        raw_json TEXT
      )
    ''');

    // ---- Sections (GET /vacancy/sections-list), max = copies allowed ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableVacancySection (
        id INTEGER PRIMARY KEY,
        name TEXT,
        notes TEXT,
        max INTEGER DEFAULT 1,
        status INTEGER,
        sort_order INTEGER,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT
      )
    ''');

    // ---- Items (GET /vacancy/items-list) → section_id ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableVacancyItem (
        id INTEGER PRIMARY KEY,
        section_id INTEGER,
        code TEXT,
        name TEXT,
        notes TEXT,
        status INTEGER,
        sort_order INTEGER
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_vi_section
      ON $tableVacancyItem (section_id)
    ''');

    // ---- Establishment + Final Submit (sign path = relative) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableVacancyInspection (
        inspection_id TEXT PRIMARY KEY,
        user_id INTEGER NOT NULL,
        permit_id INTEGER,
        schedule_id INTEGER,
        server_inspection_id INTEGER,
        permit_number TEXT,
        complainant TEXT,
        address TEXT,
        phone TEXT,
        floors TEXT,
        apartment_number TEXT,
        occupants TEXT,
        children_under_six TEXT,
        lead_performed INTEGER DEFAULT 0,
        to_be_performed_date TEXT,
        inspection_date TEXT NOT NULL,
        property_owner TEXT,
        owner_phone TEXT,
        owner_address TEXT,
        habitable_rooms TEXT,
        sleeping_rooms TEXT,
        stories TEXT,
        dwelling_units TEXT,
        rooming_units TEXT,
        building_department TEXT,
        plumbing_department TEXT,
        wire_inspector TEXT,
        fire_department TEXT,
        housing_rehabilitation TEXT,
        lead_paint_inspector TEXT,
        other1 TEXT,
        other2 TEXT,
        inspector TEXT,
        inspector_id INTEGER,
        section_loops_json TEXT,
        one_or_more_violations TEXT,
        inspector_sign_path TEXT,
        sign_date TEXT,
        status TEXT NOT NULL DEFAULT 'incomplete',
        current_step INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_vins_user_status
      ON $tableVacancyInspection (user_id, status)
    ''');

    // ---- Answers: per section copy (looping_id) + item; photos = relative ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableVacancyAnswer (
        inspection_id TEXT NOT NULL,
        section_id INTEGER NOT NULL,
        looping_id INTEGER NOT NULL,
        item_id INTEGER NOT NULL,
        status TEXT,
        comment TEXT,
        photo_1 TEXT,
        photo_2 TEXT,
        photo_3 TEXT,
        photo_4 TEXT,
        uploaded INTEGER DEFAULT 0,
        updated_at TEXT,
        PRIMARY KEY (inspection_id, looping_id, item_id)
      )
    ''');

    // ---- Schedules (GET /vacancy/get-inspection-shedules-by-pagination) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableVacancyInspectionSchedules (
        id INTEGER PRIMARY KEY,
        permit_id INTEGER,
        previous_inspection_id INTEGER,
        inspector_id INTEGER,
        job_code TEXT,
        schedule_date TEXT,
        inspection_status INTEGER,
        status INTEGER,
        inspector_first_name TEXT,
        inspector_last_name TEXT,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT,
        raw_json TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_vs_date
      ON $tableVacancyInspectionSchedules (schedule_date)
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_vs_permit
      ON $tableVacancyInspectionSchedules (permit_id)
    ''');
  }

  /// Rooming: permits, sections, items, inspection (Establishment + Final
  /// Submit + section copies), answers (per section copy / looping_id),
  /// schedules.
  Future<void> _createRoomingTables(DatabaseExecutor db) async {
    // ---- Permits (GET /rooming/get-permit-list-by-pagination) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableRoomingPermit (
        id INTEGER PRIMARY KEY,
        permit_number TEXT,
        establishment_name TEXT,
        business_address TEXT,
        owner_name TEXT,
        telephone TEXT,
        status TEXT,
        isDelete INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT,
        raw_json TEXT
      )
    ''');

    // ---- Sections (GET /rooming/section-list), max = copies allowed ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableRoomingSection (
        id INTEGER PRIMARY KEY,
        name TEXT,
        notes TEXT,
        max INTEGER DEFAULT 1,
        status INTEGER,
        sort_order INTEGER,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT
      )
    ''');

    // ---- Items (GET /rooming/items-list) → section_id ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableRoomingItem (
        id INTEGER PRIMARY KEY,
        section_id INTEGER,
        code TEXT,
        name TEXT,
        notes TEXT,
        status INTEGER,
        sort_order INTEGER
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_ri_section
      ON $tableRoomingItem (section_id)
    ''');

    // ---- Establishment + Final Submit (sign paths = relative) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableRoomingInspection (
        inspection_id TEXT PRIMARY KEY,
        user_id INTEGER NOT NULL,
        permit_id INTEGER,
        schedule_id INTEGER,
        server_inspection_id INTEGER,
        permit_number TEXT,
        establishment_name TEXT,
        address TEXT,
        phone TEXT,
        floors TEXT,
        apartment_number TEXT,
        occupants TEXT,
        lo_mod_income TEXT,
        race TEXT,
        female_head_of_household TEXT,
        number_of_occupants TEXT,
        children_under_six TEXT,
        lead_performed INTEGER DEFAULT 0,
        to_be_performed_date TEXT,
        inspection_date TEXT NOT NULL,
        property_owner TEXT,
        owner_address TEXT,
        owner_phone TEXT,
        habitable_rooms TEXT,
        sleeping_rooms TEXT,
        stories TEXT,
        dwelling_units TEXT,
        rooming_units TEXT,
        building_department TEXT,
        plumbing_department TEXT,
        wire_inspector TEXT,
        fire_department TEXT,
        other1 TEXT,
        other2 TEXT,
        inspector TEXT,
        inspector_id INTEGER,
        section_loops_json TEXT,
        one_or_more_violations TEXT,
        inspector_sign_path TEXT,
        sign_date TEXT,
        receiver_name TEXT,
        receiver_sign_path TEXT,
        status TEXT NOT NULL DEFAULT 'incomplete',
        current_step INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_rins_user_status
      ON $tableRoomingInspection (user_id, status)
    ''');

    // ---- Answers: per section copy (looping_id) + item; photos = relative ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableRoomingAnswer (
        inspection_id TEXT NOT NULL,
        section_id INTEGER NOT NULL,
        looping_id INTEGER NOT NULL,
        item_id INTEGER NOT NULL,
        status TEXT,
        comment TEXT,
        photo_1 TEXT,
        photo_2 TEXT,
        photo_3 TEXT,
        photo_4 TEXT,
        uploaded INTEGER DEFAULT 0,
        updated_at TEXT,
        PRIMARY KEY (inspection_id, looping_id, item_id)
      )
    ''');

    // ---- Schedules (GET /rooming/get-inspection-shedules-by-pagination) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableRoomingInspectionSchedules (
        id INTEGER PRIMARY KEY,
        permit_id INTEGER,
        previous_inspection_id INTEGER,
        inspector_id INTEGER,
        job_code TEXT,
        schedule_date TEXT,
        inspection_status INTEGER,
        status INTEGER,
        inspector_first_name TEXT,
        inspector_last_name TEXT,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT,
        raw_json TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_rs_date
      ON $tableRoomingInspectionSchedules (schedule_date)
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_rs_permit
      ON $tableRoomingInspectionSchedules (permit_id)
    ''');
  }

  /// ShortTermRental: permits, sections, items, inspection (Establishment + Final
  /// Submit + section copies), answers (per section copy / looping_id),
  /// schedules.
  Future<void> _createShortTermRentalTables(DatabaseExecutor db) async {
    // ---- Permits (GET /short-term-rental/get-permit-list-by-pagination) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableShortTermRentalPermit (
        id INTEGER PRIMARY KEY,
        permit_number TEXT,
        owner_name TEXT,
        owner_address TEXT,
        owner_phone TEXT,
        rental_address TEXT,
        assigned_to INTEGER,
        status TEXT,
        isDelete INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT,
        raw_json TEXT
      )
    ''');

    // ---- Sections (GET /short-term-rental/sections-list), max = copies allowed ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableShortTermRentalSection (
        id INTEGER PRIMARY KEY,
        name TEXT,
        notes TEXT,
        max INTEGER DEFAULT 1,
        status INTEGER,
        sort_order INTEGER,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT
      )
    ''');

    // ---- Items (GET /short-term-rental/items-list) → section_id ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableShortTermRentalItem (
        id INTEGER PRIMARY KEY,
        section_id INTEGER,
        code TEXT,
        name TEXT,
        notes TEXT,
        status INTEGER,
        sort_order INTEGER
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_stri_section
      ON $tableShortTermRentalItem (section_id)
    ''');

    // ---- Establishment + Final Submit (sign path = relative) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableShortTermRentalInspection (
        inspection_id TEXT PRIMARY KEY,
        user_id INTEGER NOT NULL,
        permit_id INTEGER,
        schedule_id INTEGER,
        server_inspection_id INTEGER,
        permit_number TEXT,
        complainant TEXT,
        address TEXT,
        phone TEXT,
        floors TEXT,
        apartment_number TEXT,
        occupants TEXT,
        children_under_six TEXT,
        lead_performed INTEGER DEFAULT 0,
        to_be_performed_date TEXT,
        inspection_date TEXT NOT NULL,
        property_owner TEXT,
        owner_phone TEXT,
        owner_address TEXT,
        habitable_rooms TEXT,
        sleeping_rooms TEXT,
        stories TEXT,
        dwelling_units TEXT,
        rooming_units TEXT,
        building_department TEXT,
        plumbing_department TEXT,
        wire_inspector TEXT,
        fire_department TEXT,
        housing_rehabilitation TEXT,
        lead_paint_inspector TEXT,
        other1 TEXT,
        other2 TEXT,
        inspector TEXT,
        inspector_id INTEGER,
        section_loops_json TEXT,
        one_or_more_violations TEXT,
        inspector_sign_path TEXT,
        sign_date TEXT,
        status TEXT NOT NULL DEFAULT 'incomplete',
        current_step INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_strins_user_status
      ON $tableShortTermRentalInspection (user_id, status)
    ''');

    // ---- Answers: per section copy (looping_id) + item; photos = relative ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableShortTermRentalAnswer (
        inspection_id TEXT NOT NULL,
        section_id INTEGER NOT NULL,
        looping_id INTEGER NOT NULL,
        item_id INTEGER NOT NULL,
        status TEXT,
        comment TEXT,
        photo_1 TEXT,
        photo_2 TEXT,
        photo_3 TEXT,
        photo_4 TEXT,
        uploaded INTEGER DEFAULT 0,
        updated_at TEXT,
        PRIMARY KEY (inspection_id, looping_id, item_id)
      )
    ''');

    // ---- Schedules (GET /short-term-rental/get-inspection-shedules-by-pagination) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableShortTermRentalInspectionSchedules (
        id INTEGER PRIMARY KEY,
        permit_id INTEGER,
        previous_inspection_id INTEGER,
        inspector_id INTEGER,
        job_code TEXT,
        schedule_date TEXT,
        inspection_status INTEGER,
        status INTEGER,
        inspector_first_name TEXT,
        inspector_last_name TEXT,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT,
        raw_json TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_strs_date
      ON $tableShortTermRentalInspectionSchedules (schedule_date)
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_strs_permit
      ON $tableShortTermRentalInspectionSchedules (permit_id)
    ''');
  }

  /// Tanning: permits, items (no sections), inspection (Establishment +
  /// Final Submit), answers (one per item), schedules.
  Future<void> _createTanningTables(DatabaseExecutor db) async {
    // ---- Permits (GET /tanning/get-permit-list-by-pagination) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableTanningPermit (
        id INTEGER PRIMARY KEY,
        permit_number TEXT,
        establishment_name TEXT,
        business_address TEXT,
        owner_name TEXT,
        manager_name TEXT,
        total_tanning_devices INTEGER,
        status TEXT,
        isDelete INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT,
        raw_json TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_tnp_name
      ON $tableTanningPermit (establishment_name)
    ''');

    // ---- Items (GET /tanning/items-list) – one flat list ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableTanningItem (
        id INTEGER PRIMARY KEY,
        name TEXT,
        status TEXT,
        sort_order INTEGER,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT
      )
    ''');

    // ---- Establishment + Final Submit (sign paths = relative) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableTanningInspection (
        inspection_id TEXT PRIMARY KEY,
        user_id INTEGER NOT NULL,
        permit_id INTEGER,
        schedule_id INTEGER,
        server_inspection_id INTEGER,
        permit_number TEXT,
        establishment_name TEXT,
        address TEXT,
        person_in_charge TEXT,
        phone TEXT,
        inspection_date TEXT NOT NULL,
        tanning_devices TEXT,
        inspector TEXT,
        inspector_id INTEGER,
        purpose_id INTEGER,
        reinspection_date TEXT,
        sign_date TEXT,
        inspector_sign_path TEXT,
        pic_sign_path TEXT,
        status TEXT NOT NULL DEFAULT 'incomplete',
        current_step INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_tnins_user_status
      ON $tableTanningInspection (user_id, status)
    ''');

    // ---- Answers: one row per item; photos = relative paths ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableTanningAnswer (
        inspection_id TEXT NOT NULL,
        item_id INTEGER NOT NULL,
        status TEXT,
        comment TEXT,
        photo_1 TEXT,
        photo_2 TEXT,
        photo_3 TEXT,
        photo_4 TEXT,
        uploaded INTEGER DEFAULT 0,
        updated_at TEXT,
        PRIMARY KEY (inspection_id, item_id)
      )
    ''');

    // ---- Schedules (GET /tanning/get-inspection-shedules-by-pagination) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableTanningInspectionSchedules (
        id INTEGER PRIMARY KEY,
        permit_id INTEGER,
        previous_inspection_id INTEGER,
        inspector_id INTEGER,
        job_code TEXT,
        schedule_date TEXT,
        inspection_status INTEGER,
        status INTEGER,
        inspector_first_name TEXT,
        inspector_last_name TEXT,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT,
        raw_json TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_tns_date
      ON $tableTanningInspectionSchedules (schedule_date)
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_tns_permit
      ON $tableTanningInspectionSchedules (permit_id)
    ''');
  }

  /// Ice Rink: permits, sections, items, inspection (Establishment + Air
  /// Test + Final Submit), answers (one per item). No schedules.
  Future<void> _createIceRinkTables(DatabaseExecutor db) async {
    // ---- Permits (GET /ice-rink/get-permit-list-by-pagination) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableIceRinkPermit (
        id INTEGER PRIMARY KEY,
        permit_number TEXT,
        name_of_rink TEXT,
        street TEXT,
        city TEXT,
        name_of_owner TEXT,
        status INTEGER,
        isDelete INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT,
        raw_json TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_irp_name
      ON $tableIceRinkPermit (name_of_rink)
    ''');

    // ---- Sections (GET /ice-rink/sections-list) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableIceRinkSection (
        id INTEGER PRIMARY KEY,
        name TEXT,
        status TEXT,
        sort_order INTEGER,
        deleted_at TEXT
      )
    ''');

    // ---- Items (GET /ice-rink/items-list) → section_id ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableIceRinkItem (
        id INTEGER PRIMARY KEY,
        section_id INTEGER,
        name TEXT,
        answer_type TEXT,
        status TEXT,
        sort_order INTEGER,
        deleted_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_iri_section
      ON $tableIceRinkItem (section_id)
    ''');

    // ---- Establishment + Air Test + Final Submit ----
    // weekdays_json  = {"monday": "6", …} (checked days only)
    // air_samples_json = {"outSide20min": {date, time, …}, …}
    // sign paths are RELATIVE file paths.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableIceRinkInspection (
        inspection_id TEXT PRIMARY KEY,
        user_id INTEGER NOT NULL,
        permit_id INTEGER,
        server_inspection_id INTEGER,
        inspection_date TEXT NOT NULL,
        inspection_time TEXT,
        inspector TEXT,
        inspector_id INTEGER,
        permit_number TEXT,
        name_of_rink TEXT,
        street TEXT,
        city TEXT,
        state TEXT,
        zip TEXT,
        contact TEXT,
        telephone_number TEXT,
        fax_number TEXT,
        resurfacing_prior TEXT,
        resurfacing_per_day TEXT,
        weekdays_json TEXT,
        supply TEXT,
        supply_capacity TEXT,
        exhaust TEXT,
        exhaust_capacity TEXT,
        square_feet TEXT,
        ceiling_height TEXT,
        air_samples_json TEXT,
        reinspection_date TEXT,
        purpose_id INTEGER,
        final_comment TEXT,
        inspector_sign_path TEXT,
        inspector_sign_date TEXT,
        pic_name TEXT,
        pic_sign_path TEXT,
        pic_sign_date TEXT,
        status TEXT NOT NULL DEFAULT 'incomplete',
        current_step INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_irins_user_status
      ON $tableIceRinkInspection (user_id, status)
    ''');

    // ---- Answers: one row per item; photos = relative paths ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableIceRinkAnswer (
        inspection_id TEXT NOT NULL,
        item_id INTEGER NOT NULL,
        section_id INTEGER,
        status TEXT,
        comment TEXT,
        photo_1 TEXT,
        photo_2 TEXT,
        photo_3 TEXT,
        photo_4 TEXT,
        uploaded INTEGER DEFAULT 0,
        updated_at TEXT,
        PRIMARY KEY (inspection_id, item_id)
      )
    ''');
  }

  /// Housing: permits, sections, items, inspection (Establishment + Final
  /// Submit + section copies), answers (per section copy / looping_id),
  /// schedules.
  Future<void> _createHousingTables(DatabaseExecutor db) async {
    // ---- Permits (GET /housing/get-permit-list-by-pagination) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableHousingPermit (
        id INTEGER PRIMARY KEY,
        complaint_id INTEGER,
        inspector_id INTEGER,
        job_code TEXT,
        schedule_date TEXT,
        inspection_status INTEGER,
        permit_number TEXT,
        owner_name TEXT,
        owner_address TEXT,
        owner_phone TEXT,
        rental_address TEXT,
        assigned_to INTEGER,
        status TEXT,
        isDelete INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT,
        raw_json TEXT
      )
    ''');

    // ---- Sections (GET /housing/sections-list), max = copies allowed ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableHousingSection (
        id INTEGER PRIMARY KEY,
        name TEXT,
        notes TEXT,
        max INTEGER DEFAULT 1,
        status INTEGER,
        sort_order INTEGER,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT
      )
    ''');

    // ---- Items (GET /housing/items-list) → section_id ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableHousingItem (
        id INTEGER PRIMARY KEY,
        section_id INTEGER,
        code TEXT,
        name TEXT,
        notes TEXT,
        status INTEGER,
        sort_order INTEGER
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_hsg_item_section
      ON $tableHousingItem (section_id)
    ''');

    // ---- Establishment + Final Submit (sign path = relative) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableHousingInspection (
        inspection_id TEXT PRIMARY KEY,
        user_id INTEGER NOT NULL,
        permit_id INTEGER,
        schedule_id INTEGER,
        server_inspection_id INTEGER,
        permit_number TEXT,
        complainant TEXT,
        address TEXT,
        phone TEXT,
        floors TEXT,
        apartment_number TEXT,
        occupants TEXT,
        children_under_six TEXT,
        lead_performed INTEGER DEFAULT 0,
        to_be_performed_date TEXT,
        inspection_date TEXT NOT NULL,
        property_owner TEXT,
        owner_phone TEXT,
        owner_address TEXT,
        habitable_rooms TEXT,
        sleeping_rooms TEXT,
        stories TEXT,
        dwelling_units TEXT,
        rooming_units TEXT,
        building_department TEXT,
        plumbing_department TEXT,
        wire_inspector TEXT,
        fire_department TEXT,
        housing_rehabilitation TEXT,
        lead_paint_inspector TEXT,
        other1 TEXT,
        other2 TEXT,
        inspector TEXT,
        inspector_id INTEGER,
        section_loops_json TEXT,
        one_or_more_violations TEXT,
        inspector_sign_path TEXT,
        sign_date TEXT,
        person_incharge_name TEXT,
        person_incharge_sign_path TEXT,
        person_incharge_sign_date TEXT,
        status TEXT NOT NULL DEFAULT 'incomplete',
        current_step INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_hsg_ins_user_status
      ON $tableHousingInspection (user_id, status)
    ''');

    // ---- Answers: per section copy (looping_id) + item; photos = relative ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableHousingAnswer (
        inspection_id TEXT NOT NULL,
        section_id INTEGER NOT NULL,
        looping_id INTEGER NOT NULL,
        item_id INTEGER NOT NULL,
        status TEXT,
        comment TEXT,
        photo_1 TEXT,
        photo_2 TEXT,
        photo_3 TEXT,
        photo_4 TEXT,
        uploaded INTEGER DEFAULT 0,
        updated_at TEXT,
        PRIMARY KEY (inspection_id, looping_id, item_id)
      )
    ''');

    // ---- Schedules (GET /housing/get-inspection-shedules-by-pagination) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableHousingInspectionSchedules (
        id INTEGER PRIMARY KEY,
        permit_id INTEGER,
        previous_inspection_id INTEGER,
        inspector_id INTEGER,
        job_code TEXT,
        schedule_date TEXT,
        inspection_status INTEGER,
        status INTEGER,
        inspector_first_name TEXT,
        inspector_last_name TEXT,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT,
        raw_json TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_hsg_sched_date
      ON $tableHousingInspectionSchedules (schedule_date)
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_hsg_sched_permit
      ON $tableHousingInspectionSchedules (permit_id)
    ''');
  }

  /// Hotel: permits, sections, items, inspection, rooms (looping), answers,
  /// schedules.
  Future<void> _createHotelTables(DatabaseExecutor db) async {
    // ---- Permits (GET /hotel/get-permit-list-by-pagination) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableHotelPermit (
        id INTEGER PRIMARY KEY,
        permit_number TEXT,
        establishment_name TEXT,
        address TEXT,
        status TEXT,
        isDelete INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT,
        raw_json TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_hp_name
      ON $tableHotelPermit (establishment_name)
    ''');

    // ---- Sections (GET /hotel/sections-list) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableHotelSection (
        id INTEGER PRIMARY KEY,
        name TEXT,
        status INTEGER,
        sort_order INTEGER,
        raw_json TEXT
      )
    ''');

    // ---- Items (GET /hotel/items-list) → section_id ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableHotelItem (
        id INTEGER PRIMARY KEY,
        section_id INTEGER,
        code TEXT,
        name TEXT,
        status INTEGER,
        answer_type TEXT,
        sort_order INTEGER
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_hi_section
      ON $tableHotelItem (section_id)
    ''');

    // ---- Establishment + Final Submit (signature columns = relative paths) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableHotelInspection (
        inspection_id TEXT PRIMARY KEY,
        user_id INTEGER NOT NULL,
        permit_id INTEGER,
        schedule_id INTEGER,
        server_inspection_id INTEGER,
        establishment_name TEXT,
        permit_number TEXT,
        address TEXT,
        floors TEXT,
        rooms TEXT,
        property_owner TEXT,
        owner_address TEXT,
        phone TEXT,
        inspection_date TEXT,
        referrals_json TEXT,
        violations TEXT,
        inspector_name TEXT,
        inspector_sign_path TEXT,
        inspector_sign_date TEXT,
        representative_name TEXT,
        representative_sign_path TEXT,
        representative_sign_date TEXT,
        status TEXT NOT NULL DEFAULT 'incomplete',
        current_step INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_hins_user_status
      ON $tableHotelInspection (user_id, status)
    ''');

    // ---- Rooms: one row per looping_id (room_no typed by the inspector) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableHotelRoom (
        inspection_id TEXT NOT NULL,
        looping_id INTEGER NOT NULL,
        room_no TEXT,
        PRIMARY KEY (inspection_id, looping_id)
      )
    ''');

    // ---- Answers: per room (looping_id) + item; image..image3 = relative ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableHotelAnswer (
        inspection_id TEXT NOT NULL,
        looping_id INTEGER NOT NULL,
        item_id INTEGER NOT NULL,
        section_id INTEGER,
        status TEXT,
        comment TEXT,
        image TEXT,
        image1 TEXT,
        image2 TEXT,
        image3 TEXT,
        updated_at TEXT,
        PRIMARY KEY (inspection_id, looping_id, item_id)
      )
    ''');

    // ---- Schedules (GET /hotel/get-inspection-shedules-by-pagination) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableHotelInspectionSchedules (
        id INTEGER PRIMARY KEY,
        hotel_permit_id INTEGER,
        inspector_id INTEGER,
        schedule_date TEXT,
        status TEXT,
        deleted_at TEXT,
        raw_json TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_hs_date
      ON $tableHotelInspectionSchedules (schedule_date)
    ''');
  }

  /// Food: checklist (sections → parts → items) + inspection tables.
  /// Same columns as the Mobile Food tables.
  Future<void> _createFoodInspectionTables(DatabaseExecutor db) async {
    // ---- Checklist from the API ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableFoodSection (
        id INTEGER PRIMARY KEY,
        name TEXT,
        points TEXT,
        status TEXT,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableFoodSectionPart (
        id INTEGER PRIMARY KEY,
        food_section_id INTEGER NOT NULL,
        name TEXT,
        status TEXT,
        display_order TEXT,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_food_part_section
      ON $tableFoodSectionPart (food_section_id)
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableFoodItem (
        id INTEGER PRIMARY KEY,
        serial_number INTEGER,
        food_section_part_id INTEGER NOT NULL,
        name TEXT,
        point TEXT,
        status TEXT,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_food_item_part
      ON $tableFoodItem (food_section_part_id)
    ''');

    // ---- Establishment tab ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableFoodInspection (
        inspection_id TEXT PRIMARY KEY,
        user_id INTEGER NOT NULL,
        permit_id INTEGER,
        business_name TEXT NOT NULL,
        applicant_name TEXT,
        permit_number TEXT,
        address TEXT,
        telephone TEXT,
        owner TEXT,
        person_in_charge TEXT,
        inspection_date TEXT NOT NULL,
        time_in TEXT NOT NULL,
        time_out TEXT NOT NULL,
        inspector TEXT,
        inspector_id INTEGER,
        status TEXT NOT NULL DEFAULT 'incomplete',
        current_step INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_fi_user_status
      ON $tableFoodInspection (user_id, status)
    ''');

    // ---- Inspection Form answers (photo_1..4 = file paths) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableFoodAnswer (
        inspection_id TEXT NOT NULL,
        item_id INTEGER NOT NULL,
        result TEXT,
        cos INTEGER NOT NULL DEFAULT 0,
        repeat_violation INTEGER NOT NULL DEFAULT 0,
        comment TEXT,
        photo_1 TEXT,
        photo_2 TEXT,
        photo_3 TEXT,
        photo_4 TEXT,
        updated_at TEXT,
        PRIMARY KEY (inspection_id, item_id)
      )
    ''');

    // ---- Temperature Observations ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableFoodTemperature (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        inspection_id TEXT NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        item_location TEXT,
        temperature INTEGER,
        updated_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_ft_inspection
      ON $tableFoodTemperature (inspection_id)
    ''');

    // ---- Final Submit (signature columns = file paths) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableFoodFinal (
        inspection_id TEXT PRIMARY KEY,
        reinspection_date TEXT,
        purpose TEXT,
        operation_type_id INTEGER,
        operation_type_name TEXT,
        discussion TEXT,
        other_information TEXT,
        pic_signature TEXT,
        pic_sign_date TEXT,
        pic_name TEXT,
        inspector_signature TEXT,
        inspector_sign_date TEXT,
        inspector_name TEXT,
        updated_at TEXT
      )
    ''');
  }

  /// Temporary Food: permits, checklist, inspection tables and schedules.
  /// Same columns as the Food tables.
  Future<void> _createTempFoodTables(DatabaseExecutor db) async {
    // ---- Permits (GET /temp-food/get-permit-list) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableTempFoodPermit (
        id INTEGER PRIMARY KEY,
        permit_number TEXT,
        business_name TEXT,
        business_address TEXT,
        city TEXT,
        state TEXT,
        zip TEXT,
        phone TEXT,
        email TEXT,
        owner_name TEXT,
        establishment_type TEXT,
        inspection_date TEXT,
        status INTEGER,
        isDelete INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT,
        raw_json TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_tfp_name
      ON $tableTempFoodPermit (business_name)
    ''');

    // ---- Checklist (sections / section parts / items) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableTempFoodSection (
        id INTEGER PRIMARY KEY,
        name TEXT,
        points TEXT,
        status TEXT,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableTempFoodSectionPart (
        id INTEGER PRIMARY KEY,
        food_section_id INTEGER NOT NULL,
        name TEXT,
        status TEXT,
        display_order TEXT,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_tf_part_section
      ON $tableTempFoodSectionPart (food_section_id)
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableTempFoodItem (
        id INTEGER PRIMARY KEY,
        serial_number INTEGER,
        food_section_part_id INTEGER NOT NULL,
        name TEXT,
        point TEXT,
        status TEXT,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_tf_item_part
      ON $tableTempFoodItem (food_section_part_id)
    ''');

    // ---- Establishment tab ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableTempFoodInspection (
        inspection_id TEXT PRIMARY KEY,
        user_id INTEGER NOT NULL,
        permit_id INTEGER,
        business_name TEXT NOT NULL,
        applicant_name TEXT,
        permit_number TEXT,
        address TEXT,
        telephone TEXT,
        owner TEXT,
        person_in_charge TEXT,
        inspection_date TEXT NOT NULL,
        time_in TEXT NOT NULL,
        time_out TEXT NOT NULL,
        inspector TEXT,
        inspector_id INTEGER,
        status TEXT NOT NULL DEFAULT 'incomplete',
        current_step INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_tfi_user_status
      ON $tableTempFoodInspection (user_id, status)
    ''');

    // ---- Inspection Form answers (photo_1..4 = file paths) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableTempFoodAnswer (
        inspection_id TEXT NOT NULL,
        item_id INTEGER NOT NULL,
        result TEXT,
        cos INTEGER NOT NULL DEFAULT 0,
        repeat_violation INTEGER NOT NULL DEFAULT 0,
        comment TEXT,
        photo_1 TEXT,
        photo_2 TEXT,
        photo_3 TEXT,
        photo_4 TEXT,
        updated_at TEXT,
        PRIMARY KEY (inspection_id, item_id)
      )
    ''');

    // ---- Temperature Observations ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableTempFoodTemperature (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        inspection_id TEXT NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        item_location TEXT,
        temperature INTEGER,
        updated_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_tft_inspection
      ON $tableTempFoodTemperature (inspection_id)
    ''');

    // ---- Final Submit (signature columns = file paths) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableTempFoodFinal (
        inspection_id TEXT PRIMARY KEY,
        reinspection_date TEXT,
        purpose TEXT,
        operation_type_id INTEGER,
        operation_type_name TEXT,
        discussion TEXT,
        other_information TEXT,
        pic_signature TEXT,
        pic_sign_date TEXT,
        pic_name TEXT,
        inspector_signature TEXT,
        inspector_sign_date TEXT,
        inspector_name TEXT,
        updated_at TEXT
      )
    ''');

    // ---- Schedules (GET /temp-food/get-inspection-shedules-by-pagination) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableTempFoodInspectionSchedules (
        id INTEGER PRIMARY KEY,
        temp_food_permit_id INTEGER,
        previous_inspection_id INTEGER,
        inspector_id INTEGER,
        job_code TEXT,
        schedule_date TEXT,
        inspection_status INTEGER,
        status INTEGER,
        inspector_first_name TEXT,
        inspector_last_name TEXT,
        inspector_nick_name TEXT,
        inspector_email TEXT,
        inspector_phone TEXT,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_tfs_date
      ON $tableTempFoodInspectionSchedules (schedule_date)
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_tfs_inspector
      ON $tableTempFoodInspectionSchedules (inspector_id)
    ''');
  }

  /// Tobacco: permits, checklist, inspection tables and schedules.
  Future<void> _createTobaccoTables(DatabaseExecutor db) async {
    // ---- Permits (GET /tobacco/get-permit-list-by-pagination) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableTobaccoPermit (
        id INTEGER PRIMARY KEY,
        date TEXT,
        permit_number TEXT,
        establishment_name TEXT,
        business_address TEXT,
        city TEXT,
        state TEXT,
        zip TEXT,
        phone TEXT,
        permit_email TEXT,
        applicant_name TEXT,
        owner_name TEXT,
        inspection_date TEXT,
        status TEXT,
        isDelete INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT,
        raw_json TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_tbp_name
      ON $tableTobaccoPermit (establishment_name)
    ''');

    // ---- Checklist (GET /tobacco/get-section-details) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableTobaccoSection (
        id INTEGER PRIMARY KEY,
        name TEXT,
        status INTEGER,
        sort_order INTEGER,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableTobaccoSubSection (
        id INTEGER PRIMARY KEY,
        section_id INTEGER,
        name TEXT,
        status INTEGER,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableTobaccoItem (
        id INTEGER PRIMARY KEY,
        section_id INTEGER NOT NULL,
        sub_section_id INTEGER,
        item_label TEXT,
        parent_id INTEGER,
        name TEXT,
        answer_type TEXT,
        status INTEGER,
        sort_order INTEGER,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_tbi_section
      ON $tableTobaccoItem (section_id)
    ''');

    // ---- Establishment tab ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableTobaccoInspection (
        inspection_id TEXT PRIMARY KEY,
        user_id INTEGER NOT NULL,
        permit_id INTEGER,
        schedule_id INTEGER NOT NULL DEFAULT 0,
        server_inspection_id INTEGER,
        business_name TEXT NOT NULL,
        contact_name TEXT,
        permit_number TEXT,
        address TEXT,
        telephone TEXT,
        owner TEXT,
        person_in_charge TEXT,
        inspection_date TEXT NOT NULL,
        time_in TEXT,
        time_out TEXT,
        inspector TEXT,
        inspector_id INTEGER,
        status TEXT NOT NULL DEFAULT 'incomplete',
        current_step INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_tbins_user_status
      ON $tableTobaccoInspection (user_id, status)
    ''');

    // ---- Inspection Form answers ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableTobaccoAnswer (
        inspection_id TEXT NOT NULL,
        item_id INTEGER NOT NULL,
        answer TEXT,
        selected_ids TEXT,
        text_value TEXT,
        updated_at TEXT,
        PRIMARY KEY (inspection_id, item_id)
      )
    ''');

    // ---- Final Submit (signature columns = relative file paths) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableTobaccoFinal (
        inspection_id TEXT PRIMARY KEY,
        reinspection_date TEXT,
        purpose TEXT,
        operation_type_id INTEGER,
        operation_type_name TEXT,
        discussion TEXT,
        other_information TEXT,
        pic_signature TEXT,
        pic_sign_date TEXT,
        pic_name TEXT,
        inspector_signature TEXT,
        inspector_sign_date TEXT,
        inspector_name TEXT,
        updated_at TEXT
      )
    ''');

    // ---- Schedules (GET /tobacco/get-inspection-schedules-by-pagination) ----
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableTobaccoInspectionSchedules (
        id INTEGER PRIMARY KEY,
        tobacco_permit_id INTEGER,
        previous_inspection_id INTEGER,
        inspector_id INTEGER,
        job_code TEXT,
        schedule_date TEXT,
        inspection_status INTEGER,
        status INTEGER,
        inspector_first_name TEXT,
        inspector_last_name TEXT,
        inspector_nick_name TEXT,
        inspector_email TEXT,
        inspector_phone TEXT,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_tbs_date
      ON $tableTobaccoInspectionSchedules (schedule_date)
    ''');
  }

  /// Food permits from GET /food/get-permit-list.
  /// Main fields as columns (for search / sort) + the full API object in
  /// raw_json, so no field is lost.
  Future<void> _createFoodPermitTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableFoodPermit (
        id INTEGER PRIMARY KEY,
        permit_number TEXT,
        business_name TEXT,
        business_address TEXT,
        city TEXT,
        state TEXT,
        zip TEXT,
        phone TEXT,
        email TEXT,
        owner_name TEXT,
        establishment_type TEXT,
        inspection_date TEXT,
        status INTEGER,
        isDelete INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT,
        raw_json TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_fp_name
      ON $tableFoodPermit (business_name)
    ''');
  }

  /// Food inspection schedules from GET /food/get-inspection-shedules.
  /// The nested "inspector" object is flattened into inspector_* columns.
  Future<void> _createFoodScheduleTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableFoodInspectionSchedules (
        id INTEGER PRIMARY KEY,
        food_permit_id INTEGER,
        previous_inspection_id INTEGER,
        inspector_id INTEGER,
        job_code TEXT,
        schedule_date TEXT,
        inspection_status INTEGER,
        status INTEGER,
        inspector_first_name TEXT,
        inspector_last_name TEXT,
        inspector_nick_name TEXT,
        inspector_email TEXT,
        inspector_phone TEXT,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_fs_date
      ON $tableFoodInspectionSchedules (schedule_date)
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_fs_inspector
      ON $tableFoodInspectionSchedules (inspector_id)
    ''');
  }

  /// Inspection schedules from GET /mobile-food/get-inspection-shedules.
  /// The nested "inspector" object is flattened into inspector_* columns.
  Future<void> _createMobileFoodScheduleTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableMobileFoodSchedule (
        id INTEGER PRIMARY KEY,
        mobile_food_permit_id INTEGER,
        previous_inspection_id INTEGER,
        inspector_id INTEGER,
        job_code TEXT,
        schedule_date TEXT,
        inspection_status INTEGER,
        status INTEGER,
        inspector_first_name TEXT,
        inspector_last_name TEXT,
        inspector_nick_name TEXT,
        inspector_email TEXT,
        inspector_phone TEXT,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_mfs_date
      ON $tableMobileFoodSchedule (schedule_date)
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_mfs_inspector
      ON $tableMobileFoodSchedule (inspector_id)
    ''');
  }

  /// Purpose of Inspection lists (one per inspection type).
  Future<void> _createInspectionPurposeTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableInspectionPurpose (
        module TEXT NOT NULL,
        id INTEGER NOT NULL,
        name TEXT,
        display_order INTEGER,
        status INTEGER DEFAULT 1,
        sort_order INTEGER,
        PRIMARY KEY (module, id)
      )
    ''');
  }

  /// Inspectors from GET /inspector (same column names as the API).
  Future<void> _createInspectorTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableInspector (
        id INTEGER PRIMARY KEY,
        first_name TEXT,
        last_name TEXT,
        nick_name TEXT,
        email TEXT,
        phone TEXT,
        email_verified_at TEXT,
        role_id INTEGER,
        status INTEGER,
        profile_photo TEXT,
        deleted_at TEXT,
        created_at TEXT,
        updated_at TEXT
      )
    ''');
  }

  /// Final Submit tab: one row per inspection.
  /// Signatures are PNG files; the columns hold their paths.
  Future<void> _createMobileFoodFinalTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableMobileFoodFinal (
        inspection_id TEXT PRIMARY KEY,
        reinspection_date TEXT,
        purpose TEXT,
        operation_type_id INTEGER,
        operation_type_name TEXT,
        discussion TEXT,
        other_information TEXT,
        pic_signature TEXT,
        pic_sign_date TEXT,
        pic_name TEXT,
        inspector_signature TEXT,
        inspector_sign_date TEXT,
        inspector_name TEXT,
        updated_at TEXT
      )
    ''');
  }

  /// Operation types from /mobile-food/operation-types
  Future<void> _createMobileFoodOperationTypeTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableMobileFoodOperationType (
        id INTEGER PRIMARY KEY,
        name TEXT,
        status INTEGER DEFAULT 1,
        created_at TEXT,
        updated_at TEXT
      )
    ''');
  }

  /// Temperature Observations rows, one row per Item/Location.
  Future<void> _createMobileFoodTemperatureTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableMobileFoodTemperature (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        inspection_id TEXT NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        item_location TEXT,
        temperature INTEGER,
        updated_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_mft_inspection
      ON $tableMobileFoodTemperature (inspection_id)
    ''');
  }

  Future<void> _createMobileFoodChecklistTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableMobileFoodSection (
        id INTEGER PRIMARY KEY,
        name TEXT,
        points TEXT,
        status TEXT,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableMobileFoodSectionPart (
        id INTEGER PRIMARY KEY,
        food_section_id INTEGER NOT NULL,
        name TEXT,
        status TEXT,
        display_order TEXT,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_mf_part_section
      ON $tableMobileFoodSectionPart (food_section_id)
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableMobileFoodItem (
        id INTEGER PRIMARY KEY,
        serial_number INTEGER,
        food_section_part_id INTEGER NOT NULL,
        name TEXT,
        point TEXT,
        status TEXT,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_mf_item_part
      ON $tableMobileFoodItem (food_section_part_id)
    ''');
  }

  /// One row per (inspection, checklist item).
  /// photo_1..photo_4 hold file paths (relative to [inspectionPhotoBaseDir]).
  Future<void> _createMobileFoodAnswerTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableMobileFoodAnswer (
        inspection_id TEXT NOT NULL,
        item_id INTEGER NOT NULL,
        result TEXT,
        cos INTEGER NOT NULL DEFAULT 0,
        repeat_violation INTEGER NOT NULL DEFAULT 0,
        comment TEXT,
        photo_1 TEXT,
        photo_2 TEXT,
        photo_3 TEXT,
        photo_4 TEXT,
        updated_at TEXT,
        PRIMARY KEY (inspection_id, item_id)
      )
    ''');
  }

  Future<void> _createMobileFoodPermitTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableMobileFoodPermit (
        id INTEGER PRIMARY KEY,
        date TEXT,
        permit_number TEXT,
        business_name TEXT,
        business_address TEXT,
        city TEXT,
        state TEXT,
        zip TEXT,
        phone TEXT,
        email TEXT,
        applicant_name TEXT,
        applicant_address TEXT,
        applicant_city TEXT,
        applicant_state TEXT,
        applicant_zip TEXT,
        applicant_phone TEXT,
        applicant_email TEXT,
        applicant_signature TEXT,
        applicant_signature_name TEXT,
        individual_signature TEXT,
        individual_signature_name TEXT,
        received_date TEXT,
        inspection_date TEXT,
        approved_by TEXT,
        permit_issued TEXT,
        isDelete INTEGER DEFAULT 0,
        status INTEGER DEFAULT 0,
        total_fees TEXT,
        payment_type TEXT,
        receipt_number TEXT,
        final_comment TEXT,
        created_at TEXT,
        updated_at TEXT,
        deleted_at TEXT
      )
    ''');
  }

  Future<void> _createMobileFoodInspectionTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableMobileFoodInspection (
        inspection_id TEXT PRIMARY KEY,
        user_id INTEGER NOT NULL,
        permit_id INTEGER,
        business_name TEXT NOT NULL,
        applicant_name TEXT,
        permit_number TEXT,
        address TEXT,
        telephone TEXT,
        owner TEXT,
        person_in_charge TEXT,
        inspection_date TEXT NOT NULL,
        time_in TEXT NOT NULL,
        time_out TEXT NOT NULL,
        inspector TEXT,
        status TEXT NOT NULL DEFAULT 'incomplete',
        current_step INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_mfi_user_status
      ON $tableMobileFoodInspection (user_id, status)
    ''');
  }

  // ---------- Save login ----------
  Future<void> saveLogin(UserModel user, String accessToken) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(tableUser);
      await txn.delete(tableAuth);

      await txn.insert(
        tableUser,
        user.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      await txn.insert(
        tableAuth,
        {
          'id': 1,
          'user_id': user.id,
          'access_token': accessToken,
          'logged_in_at': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  // ---------- App mode (ai / normal) ----------
  Future<void> saveAppMode(String mode) async {
    final db = await database;
    await db.update(
      tableAuth,
      {'app_mode': mode},
      where: 'id = ?',
      whereArgs: [1],
    );
  }

  Future<String?> getAppMode() async {
    final db = await database;
    final result = await db.query(tableAuth, columns: ['app_mode'], limit: 1);
    return result.isNotEmpty ? result.first['app_mode'] as String? : null;
  }

  // ---------- Read ----------
  Future<String?> getAccessToken() async {
    final db = await database;
    final result =
        await db.query(tableAuth, columns: ['access_token'], limit: 1);
    return result.isNotEmpty ? result.first['access_token'] as String? : null;
  }

  Future<int?> getLoggedInUserId() async {
    final db = await database;
    final result = await db.query(tableAuth, columns: ['user_id'], limit: 1);
    return result.isNotEmpty ? result.first['user_id'] as int? : null;
  }

  Future<UserModel?> getLoggedInUser() async {
    final db = await database;
    final session = await db.query(tableAuth, limit: 1);
    if (session.isEmpty) return null;

    final userId = session.first['user_id'];
    final result = await db.query(
      tableUser,
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    return result.isNotEmpty ? UserModel.fromJson(result.first) : null;
  }

  Future<bool> isLoggedIn() async {
    final token = await getAccessToken();
    return token != null && token.isNotEmpty;
  }

  // ---------- Mobile Food Permits ----------

  /// Replaces the local table with the latest list from the server
  /// (so permits deleted on the server also disappear locally).
  Future<void> saveMobileFoodPermits(
      List<MobileFoodPermitModel> permits) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(tableMobileFoodPermit);
      final batch = txn.batch();
      for (final p in permits) {
        batch.insert(
          tableMobileFoodPermit,
          p.toJson(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  /// Insert or update a single permit (e.g. after editing one).
  Future<void> upsertMobileFoodPermit(MobileFoodPermitModel permit) async {
    final db = await database;
    await db.insert(
      tableMobileFoodPermit,
      permit.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<MobileFoodPermitModel>> getMobileFoodPermits() async {
    final db = await database;
    final rows = await db.query(
      tableMobileFoodPermit,
      where: 'isDelete = ?',
      whereArgs: [0],
      orderBy: 'id DESC',
    );
    return rows.map(MobileFoodPermitModel.fromJson).toList();
  }

  Future<MobileFoodPermitModel?> getMobileFoodPermitById(int id) async {
    final db = await database;
    final rows = await db.query(
      tableMobileFoodPermit,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isNotEmpty ? MobileFoodPermitModel.fromJson(rows.first) : null;
  }

  Future<void> clearMobileFoodPermits() async {
    final db = await database;
    await db.delete(tableMobileFoodPermit);
  }

  // ---------- Mobile Food Checklist (sections / parts / items) ----------

  /// Replaces all rows of [table] with [rows] in one transaction.
  Future<void> _replaceAll(
      String table, List<Map<String, dynamic>> rows) async {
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

  Future<void> saveMobileFoodSections(List<MobileFoodSectionModel> list) =>
      _replaceAll(tableMobileFoodSection, list.map((e) => e.toJson()).toList());

  Future<void> saveMobileFoodSectionParts(
          List<MobileFoodSectionPartModel> list) =>
      _replaceAll(
          tableMobileFoodSectionPart, list.map((e) => e.toJson()).toList());

  Future<void> saveMobileFoodItems(List<MobileFoodItemModel> list) =>
      _replaceAll(tableMobileFoodItem, list.map((e) => e.toJson()).toList());

  Future<List<MobileFoodSectionModel>> getMobileFoodSections() async {
    final db = await database;
    final rows = await db.query(
      tableMobileFoodSection,
      where: _activeWhere,
      orderBy: 'id ASC',
    );
    return rows.map(MobileFoodSectionModel.fromJson).toList();
  }

  /// All parts, or only those of [sectionId].
  /// Sorted by display_order (empty last), then id.
  Future<List<MobileFoodSectionPartModel>> getMobileFoodSectionParts(
      {int? sectionId}) async {
    final db = await database;
    final rows = await db.query(
      tableMobileFoodSectionPart,
      where: sectionId == null
          ? _activeWhere
          : '$_activeWhere AND food_section_id = ?',
      whereArgs: sectionId == null ? null : [sectionId],
      orderBy: "CASE WHEN IFNULL(display_order, '') = '' THEN 999999 "
          'ELSE CAST(display_order AS INTEGER) END ASC, id ASC',
    );
    return rows.map(MobileFoodSectionPartModel.fromJson).toList();
  }

  /// All items, or only those of [partId]. Sorted by serial number.
  Future<List<MobileFoodItemModel>> getMobileFoodItems({int? partId}) async {
    final db = await database;
    final rows = await db.query(
      tableMobileFoodItem,
      where: partId == null
          ? _activeWhere
          : '$_activeWhere AND food_section_part_id = ?',
      whereArgs: partId == null ? null : [partId],
      orderBy: 'serial_number ASC, id ASC',
    );
    return rows.map(MobileFoodItemModel.fromJson).toList();
  }

  /// Sections → Section Parts → Items in ONE query.
  ///   sections.id            = section_parts.food_section_id
  ///   section_parts.id       = items.food_section_part_id
  /// Only active rows; ordered section → part display order → serial number.
  Future<List<ChecklistSectionNode>> getMobileFoodChecklistTree() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT
        s.id            AS s_id,
        s.name          AS s_name,
        s.points        AS s_points,
        s.status        AS s_status,
        p.id            AS p_id,
        p.food_section_id AS p_section_id,
        p.name          AS p_name,
        p.status        AS p_status,
        p.display_order AS p_display_order,
        i.id            AS i_id,
        i.serial_number AS i_serial,
        i.food_section_part_id AS i_part_id,
        i.name          AS i_name,
        i.point         AS i_point,
        i.status        AS i_status
      FROM $tableMobileFoodSection s
      INNER JOIN $tableMobileFoodSectionPart p ON p.food_section_id = s.id
      INNER JOIN $tableMobileFoodItem i        ON i.food_section_part_id = p.id
      WHERE LOWER(IFNULL(s.status, 'active')) = 'active' AND IFNULL(s.deleted_at, '') = ''
        AND LOWER(IFNULL(p.status, 'active')) = 'active' AND IFNULL(p.deleted_at, '') = ''
        AND LOWER(IFNULL(i.status, 'active')) = 'active' AND IFNULL(i.deleted_at, '') = ''
      ORDER BY
        s.id ASC,
        CASE WHEN IFNULL(p.display_order, '') = '' THEN 999999
             ELSE CAST(p.display_order AS INTEGER) END ASC,
        p.id ASC,
        i.serial_number ASC,
        i.id ASC
    ''');

    final sections = <int, ChecklistSectionNode>{};
    final parts = <int, ChecklistPartNode>{};

    for (final r in rows) {
      final sId = r['s_id'] as int;
      final pId = r['p_id'] as int;

      final sectionNode = sections.putIfAbsent(
        sId,
        () => ChecklistSectionNode(
          MobileFoodSectionModel.fromJson({
            'id': sId,
            'name': r['s_name'],
            'points': r['s_points'],
            'status': r['s_status'],
          }),
          [],
        ),
      );

      final partNode = parts.putIfAbsent(pId, () {
        final node = ChecklistPartNode(
          MobileFoodSectionPartModel.fromJson({
            'id': pId,
            'food_section_id': r['p_section_id'],
            'name': r['p_name'],
            'status': r['p_status'],
            'display_order': r['p_display_order'],
          }),
          [],
        );
        sectionNode.parts.add(node);
        return node;
      });

      partNode.items.add(MobileFoodItemModel.fromJson({
        'id': r['i_id'],
        'serial_number': r['i_serial'],
        'food_section_part_id': r['i_part_id'],
        'name': r['i_name'],
        'point': r['i_point'],
        'status': r['i_status'],
      }));
    }

    return sections.values.toList();
  }

  // ---------- Mobile Food Operation Types ----------

  /// Replaces the local list with the latest one from the server.
  Future<void> saveMobileFoodOperationTypes(
          List<MobileFoodOperationTypeModel> list) =>
      _replaceAll(
          tableMobileFoodOperationType, list.map((e) => e.toJson()).toList());

  /// Active operation types (status = 1), ordered by id.
  Future<List<MobileFoodOperationTypeModel>> getMobileFoodOperationTypes(
      {bool activeOnly = true}) async {
    final db = await database;
    final rows = await db.query(
      tableMobileFoodOperationType,
      where: activeOnly ? 'IFNULL(status, 1) = 1' : null,
      orderBy: 'id ASC',
    );
    return rows.map(MobileFoodOperationTypeModel.fromJson).toList();
  }

  // ---------- Inspection purposes (Purpose of Inspection dropdowns) ----------

  /// Replaces the saved list of one inspection type (API order kept).
  Future<void> saveInspectionPurposes(
    InspectionPurposeModule module,
    List<InspectionPurposeModel> list,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(tableInspectionPurpose,
          where: 'module = ?', whereArgs: [module.key]);
      final batch = txn.batch();
      for (var i = 0; i < list.length; i++) {
        batch.insert(tableInspectionPurpose, list[i].toDb(module, i),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }

  /// Active purposes of one inspection type, in API order.
  Future<List<InspectionPurposeModel>> getInspectionPurposes(
      InspectionPurposeModule module) async {
    final db = await database;
    final rows = await db.query(
      tableInspectionPurpose,
      where: 'module = ? AND IFNULL(status, 1) != 0',
      whereArgs: [module.key],
      orderBy: 'sort_order ASC, id ASC',
    );
    return rows.map(InspectionPurposeModel.fromDb).toList();
  }

  /// Every saved list (Dashboard sync row).
  Future<Map<InspectionPurposeModule, List<InspectionPurposeModel>>>
      getAllInspectionPurposes() async {
    final out = <InspectionPurposeModule, List<InspectionPurposeModel>>{};
    for (final m in InspectionPurposeModule.values) {
      final list = await getInspectionPurposes(m);
      if (list.isNotEmpty) out[m] = list;
    }
    return out;
  }

  /// Name of a purpose (for PDFs); null when not saved.
  Future<String?> getInspectionPurposeName(
      InspectionPurposeModule module, int? id) async {
    if (id == null || id <= 0) return null;
    final db = await database;
    final rows = await db.query(tableInspectionPurpose,
        columns: ['name'],
        where: 'module = ? AND id = ?',
        whereArgs: [module.key, id],
        limit: 1);
    return rows.isEmpty ? null : rows.first['name']?.toString();
  }

  // ---------- Inspectors ----------

  /// Replaces the local list with the latest one from GET /inspector
  /// (inspectors removed on the server also disappear locally).
  Future<void> saveInspectors(List<InspectorModel> list) =>
      _replaceAll(tableInspector, list.map((e) => e.toDb()).toList());

  /// Inspectors sorted by name.
  /// [activeOnly] skips deleted ones and status 0.
  Future<List<InspectorModel>> getInspectors({bool activeOnly = true}) async {
    final db = await database;
    final rows = await db.query(
      tableInspector,
      where: activeOnly
          ? "IFNULL(deleted_at, '') = '' AND IFNULL(status, 1) != 0"
          : null,
      orderBy: 'first_name COLLATE NOCASE, last_name COLLATE NOCASE',
    );
    return rows.map(InspectorModel.fromDb).toList();
  }

  Future<InspectorModel?> getInspectorById(int id) async {
    final db = await database;
    final rows = await db.query(
      tableInspector,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isNotEmpty ? InspectorModel.fromDb(rows.first) : null;
  }

  // ---------- Mobile Food Inspection Schedules ----------

  /// Replaces the local list with the latest one from the server
  /// (schedules removed on the server also disappear locally).
  Future<void> saveMobileFoodInspectionSchedules(
          List<MobileFoodInspectionScheduleModel> list) =>
      _replaceAll(tableMobileFoodSchedule, list.map((e) => e.toDb()).toList());

  static const String _scheduleSelect = '''
    SELECT
      s.*,
      p.business_name    AS permit_business_name,
      p.permit_number    AS permit_permit_number,
      p.business_address AS permit_business_address
    FROM $tableMobileFoodSchedule s
    LEFT JOIN $tableMobileFoodPermit p ON p.id = s.mobile_food_permit_id
  ''';

  /// Schedules joined with their permit (business name / number / address),
  /// ordered by schedule date. [activeOnly] skips deleted rows and status 0.
  /// [inspectorId] limits to one inspector's schedules.
  Future<List<MobileFoodInspectionScheduleModel>>
      getMobileFoodInspectionSchedules({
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
      $_scheduleSelect
      ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'}
      ORDER BY
        CASE WHEN IFNULL(s.schedule_date, '') = '' THEN 1 ELSE 0 END ASC,
        s.schedule_date ASC,
        s.id ASC
    ''', args);
    return rows.map(MobileFoodInspectionScheduleModel.fromDb).toList();
  }

  Future<MobileFoodInspectionScheduleModel?>
      getMobileFoodInspectionScheduleById(int id) async {
    final db = await database;
    final rows = await db.rawQuery(
      '$_scheduleSelect WHERE s.id = ? LIMIT 1',
      [id],
    );
    return rows.isNotEmpty
        ? MobileFoodInspectionScheduleModel.fromDb(rows.first)
        : null;
  }

  // ---------- Food Permits ----------

  /// Replaces the local list with the latest one from the server
  /// (permits removed on the server also disappear locally).
  Future<void> saveFoodPermits(List<FoodPermitModel> list) =>
      _replaceAll(tableFoodPermit, list.map((e) => e.toDb()).toList());

  /// Not-deleted food permits, sorted by business name.
  Future<List<FoodPermitModel>> getFoodPermits() async {
    final db = await database;
    final rows = await db.query(
      tableFoodPermit,
      where: "IFNULL(isDelete, 0) = 0 AND IFNULL(deleted_at, '') = ''",
      orderBy: 'business_name COLLATE NOCASE ASC, id DESC',
    );
    return rows.map(FoodPermitModel.fromDb).toList();
  }

  Future<FoodPermitModel?> getFoodPermitById(int id) async {
    final db = await database;
    final rows = await db.query(
      tableFoodPermit,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isNotEmpty ? FoodPermitModel.fromDb(rows.first) : null;
  }

  // ---------- Food Inspection Schedules ----------

  /// Replaces the local list with the latest full sync
  /// (schedules removed on the server also disappear locally).
  Future<void> saveFoodInspectionSchedules(
          List<FoodInspectionScheduleModel> list) =>
      _replaceAll(
          tableFoodInspectionSchedules, list.map((e) => e.toDb()).toList());

  static const String _foodScheduleSelect = '''
    SELECT
      s.*,
      p.business_name    AS permit_business_name,
      p.permit_number    AS permit_permit_number,
      p.business_address AS permit_business_address
    FROM $tableFoodInspectionSchedules s
    LEFT JOIN $tableFoodPermit p ON p.id = s.food_permit_id
  ''';

  /// Food schedules joined with their food permit (business name / number /
  /// address), ordered by schedule date. [activeOnly] skips deleted rows and
  /// status 0. [inspectorId] limits to one inspector's schedules.
  Future<List<FoodInspectionScheduleModel>> getFoodInspectionSchedules({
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
      $_foodScheduleSelect
      ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'}
      ORDER BY
        CASE WHEN IFNULL(s.schedule_date, '') = '' THEN 1 ELSE 0 END ASC,
        s.schedule_date ASC,
        s.id ASC
    ''', args);
    return rows.map(FoodInspectionScheduleModel.fromDb).toList();
  }

  Future<FoodInspectionScheduleModel?> getFoodInspectionScheduleById(
      int id) async {
    final db = await database;
    final rows = await db.rawQuery(
      '$_foodScheduleSelect WHERE s.id = ? LIMIT 1',
      [id],
    );
    return rows.isNotEmpty
        ? FoodInspectionScheduleModel.fromDb(rows.first)
        : null;
  }

  Future<int> countRows(String table) async {
    final db = await database;
    final r = await db.rawQuery('SELECT COUNT(*) AS c FROM $table');
    return Sqflite.firstIntValue(r) ?? 0;
  }

  // ---------- Mobile Food Inspection Answers ----------

  /// Inserts / updates one item answer. An empty answer
  /// (nothing selected, no comment, no photos) deletes the row.
  Future<void> saveMobileFoodAnswer(
      MobileFoodInspectionAnswerModel answer) async {
    final db = await database;
    await _writeAnswer(db, answer, DateTime.now().toIso8601String());
  }

  /// Saves many answers in one transaction.
  Future<void> saveMobileFoodAnswers(
      List<MobileFoodInspectionAnswerModel> answers) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      for (final a in answers) {
        await _writeAnswer(txn, a, now);
      }
    });
  }

  Future<void> _writeAnswer(DatabaseExecutor db,
      MobileFoodInspectionAnswerModel a, String now) async {
    if (a.isEmpty) {
      await db.delete(
        tableMobileFoodAnswer,
        where: 'inspection_id = ? AND item_id = ?',
        whereArgs: [a.inspectionId, a.itemId],
      );
      return;
    }
    await db.insert(
      tableMobileFoodAnswer,
      {...a.toMap(), 'updated_at': now},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<MobileFoodInspectionAnswerModel>> getMobileFoodAnswers(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(
      tableMobileFoodAnswer,
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
    );
    return rows.map(MobileFoodInspectionAnswerModel.fromMap).toList();
  }

  // ---------- Mobile Food Temperature Observations ----------

  /// Replaces all temperature rows of [inspectionId] with [rows]
  /// (empty rows are skipped).
  Future<void> saveMobileFoodTemperatures(
      String inspectionId, List<MobileFoodTemperatureModel> rows) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      await txn.delete(
        tableMobileFoodTemperature,
        where: 'inspection_id = ?',
        whereArgs: [inspectionId],
      );
      final batch = txn.batch();
      for (final r in rows.where((r) => !r.isEmpty)) {
        final map = r.toMap()
          ..remove('id')
          ..['updated_at'] = now;
        batch.insert(tableMobileFoodTemperature, map);
      }
      await batch.commit(noResult: true);
    });
  }

  Future<List<MobileFoodTemperatureModel>> getMobileFoodTemperatures(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(
      tableMobileFoodTemperature,
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
      orderBy: 'sort_order ASC, id ASC',
    );
    return rows.map(MobileFoodTemperatureModel.fromMap).toList();
  }

  // ---------- Mobile Food Final Submit ----------

  Future<void> saveMobileFoodFinalSubmit(
      MobileFoodFinalSubmitModel data) async {
    final db = await database;
    await db.insert(
      tableMobileFoodFinal,
      {...data.toMap(), 'updated_at': DateTime.now().toIso8601String()},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<MobileFoodFinalSubmitModel?> getMobileFoodFinalSubmit(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(
      tableMobileFoodFinal,
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
      limit: 1,
    );
    return rows.isNotEmpty
        ? MobileFoodFinalSubmitModel.fromMap(rows.first)
        : null;
  }

  // ---------- Mobile Food Inspections ----------

  /// Inserts a new inspection or updates the existing one with the same id.
  /// Keeps the original created_at on update.
  Future<void> saveMobileFoodInspection(
      MobileFoodInspectionModel inspection) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();

    final existing = await db.query(
      tableMobileFoodInspection,
      columns: ['created_at'],
      where: 'inspection_id = ?',
      whereArgs: [inspection.inspectionId],
      limit: 1,
    );

    final createdAt = existing.isNotEmpty
        ? (existing.first['created_at'] as String? ?? now)
        : now;

    await db.insert(
      tableMobileFoodInspection,
      inspection.copyWith(createdAt: createdAt, updatedAt: now).toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateMobileFoodInspectionStep(
      String inspectionId, int step) async {
    final db = await database;
    await db.update(
      tableMobileFoodInspection,
      {
        'current_step': step,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
    );
  }

  Future<MobileFoodInspectionModel?> getMobileFoodInspectionById(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(
      tableMobileFoodInspection,
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
      limit: 1,
    );
    return rows.isNotEmpty
        ? MobileFoodInspectionModel.fromMap(rows.first)
        : null;
  }

  /// Incomplete inspections of one user, newest first.
  Future<List<MobileFoodInspectionModel>> getIncompleteMobileFoodInspections(
      int userId) async {
    final db = await database;
    final rows = await db.query(
      tableMobileFoodInspection,
      where: 'user_id = ? AND status = ?',
      whereArgs: [userId, MobileFoodInspectionModel.statusIncomplete],
      orderBy: 'updated_at DESC',
    );
    return rows.map(MobileFoodInspectionModel.fromMap).toList();
  }

  /// Deletes the inspection, its answers, temperatures and photo files.
  Future<void> deleteMobileFoodInspection(String inspectionId) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(
        tableMobileFoodAnswer,
        where: 'inspection_id = ?',
        whereArgs: [inspectionId],
      );
      await txn.delete(
        tableMobileFoodTemperature,
        where: 'inspection_id = ?',
        whereArgs: [inspectionId],
      );
      await txn.delete(
        tableMobileFoodFinal,
        where: 'inspection_id = ?',
        whereArgs: [inspectionId],
      );
      await txn.delete(
        tableMobileFoodInspection,
        where: 'inspection_id = ?',
        whereArgs: [inspectionId],
      );
    });

    try {
      final dir = Directory(join(await inspectionPhotoBaseDir(), inspectionId));
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (e) {
      debugPrint('⚠️ Delete inspection photos error: $e');
    }
  }

  // =====================================================================
  // ---------- Food: checklist (sections / parts / items) ----------
  // =====================================================================

  Future<void> saveFoodSections(List<FoodSectionModel> list) =>
      _replaceAll(tableFoodSection, list.map((e) => e.toJson()).toList());

  Future<void> saveFoodSectionParts(List<FoodSectionPartModel> list) =>
      _replaceAll(tableFoodSectionPart, list.map((e) => e.toJson()).toList());

  Future<void> saveFoodItems(List<FoodItemModel> list) =>
      _replaceAll(tableFoodItem, list.map((e) => e.toJson()).toList());

  Future<List<FoodSectionModel>> getFoodSections() async {
    final db = await database;
    final rows = await db.query(tableFoodSection,
        where: _activeWhere, orderBy: 'id ASC');
    return rows.map(FoodSectionModel.fromJson).toList();
  }

  Future<List<FoodSectionPartModel>> getFoodSectionParts(
      {int? sectionId}) async {
    final db = await database;
    final rows = await db.query(
      tableFoodSectionPart,
      where: sectionId == null
          ? _activeWhere
          : '$_activeWhere AND food_section_id = ?',
      whereArgs: sectionId == null ? null : [sectionId],
      orderBy: "CASE WHEN IFNULL(display_order, '') = '' THEN 999999 "
          'ELSE CAST(display_order AS INTEGER) END ASC, id ASC',
    );
    return rows.map(FoodSectionPartModel.fromJson).toList();
  }

  Future<List<FoodItemModel>> getFoodItems({int? partId}) async {
    final db = await database;
    final rows = await db.query(
      tableFoodItem,
      where: partId == null
          ? _activeWhere
          : '$_activeWhere AND food_section_part_id = ?',
      whereArgs: partId == null ? null : [partId],
      orderBy: 'serial_number ASC, id ASC',
    );
    return rows.map(FoodItemModel.fromJson).toList();
  }

  /// Food status: "Active" / "active" / 1 / "1" / "" → active.
  /// Only an explicit "Inactive" / 0 / "0" or a deleted_at hides a row.
  static bool _foodRowActive(Map<String, Object?> r) {
    final s = '${r['status'] ?? ''}'.trim().toLowerCase();
    final deleted = '${r['deleted_at'] ?? ''}'.trim();
    final inactive = s == 'inactive' || s == '0' || s == 'false';
    return !inactive && (deleted.isEmpty || deleted == 'null');
  }

  static int _foodNum(Object? v, [int fallback = 999999]) =>
      v is int ? v : int.tryParse('${v ?? ''}'.replaceAll(RegExp(r'[^0-9]'), '')) ?? fallback;

  /// Sections → Parts → Items (active rows only).
  ///
  /// Built in Dart (not with INNER JOINs) so NO active item is silently
  /// dropped: an item whose sub-category is missing goes to an "Other"
  /// sub-category of its section (or of the last section), and a
  /// sub-category whose section is missing goes to the last section.
  /// Items are ordered by serial number inside each sub-category.
  Future<List<FoodChecklistSectionNode>> getFoodChecklistTree() async {
    final db = await database;
    final sRows = await db.query(tableFoodSection, orderBy: 'id ASC');
    final pRows = await db.query(tableFoodSectionPart);
    final iRows = await db.query(tableFoodItem);

    // ---- sections ----
    final sections = <int, FoodChecklistSectionNode>{};
    for (final r in sRows.where(_foodRowActive)) {
      final id = _foodNum(r['id'], 0);
      sections[id] = FoodChecklistSectionNode(
        FoodSectionModel.fromJson(Map<String, dynamic>.from(r)),
        [],
      );
    }

    // ---- sub-categories (display_order, then id) ----
    final activeParts = pRows.where(_foodRowActive).toList()
      ..sort((a, b) {
        final c = _foodNum(a['display_order'])
            .compareTo(_foodNum(b['display_order']));
        return c != 0 ? c : _foodNum(a['id'], 0).compareTo(_foodNum(b['id'], 0));
      });
    final inactivePartIds = {
      for (final r in pRows.where((r) => !_foodRowActive(r))) _foodNum(r['id'], 0),
    };

    // Sections may arrive empty from the API → create one to hold orphans.
    FoodChecklistSectionNode lastSection() {
      if (sections.isEmpty) {
        sections[0] = FoodChecklistSectionNode(
          FoodSectionModel.fromJson(
              {'id': 0, 'name': 'Other', 'points': '', 'status': 'Active'}),
          [],
        );
      }
      return sections.values.last;
    }

    final parts = <int, FoodChecklistPartNode>{};
    for (final r in activeParts) {
      final id = _foodNum(r['id'], 0);
      final node = FoodChecklistPartNode(
        FoodSectionPartModel.fromJson(Map<String, dynamic>.from(r)),
        [],
      );
      parts[id] = node;
      final sec = sections[_foodNum(r['food_section_id'], -1)];
      if (sec != null) {
        sec.parts.add(node);
      } else {
        debugPrint('⚠️ Food part $id: section ${r['food_section_id']} '
            'not found → shown in the last section');
        lastSection().parts.add(node);
      }
    }

    // ---- items (serial number order) ----
    final activeItems = iRows.where(_foodRowActive).toList()
      ..sort((a, b) {
        final c = _foodNum(a['serial_number'])
            .compareTo(_foodNum(b['serial_number']));
        return c != 0 ? c : _foodNum(a['id'], 0).compareTo(_foodNum(b['id'], 0));
      });

    FoodChecklistPartNode? otherPart;
    var skippedInactivePart = 0;
    var orphans = 0;
    for (final r in activeItems) {
      final partId = _foodNum(r['food_section_part_id'], -1);
      final item = FoodItemModel.fromJson(Map<String, dynamic>.from(r));
      final part = parts[partId];
      if (part != null) {
        part.items.add(item);
        continue;
      }
      if (inactivePartIds.contains(partId)) {
        skippedInactivePart++; // its sub-category is switched off
        continue;
      }
      // Sub-category missing → "Other" at the end, so the item still shows.
      orphans++;
      if (otherPart == null) {
        otherPart = FoodChecklistPartNode(
          FoodSectionPartModel.fromJson({
            'id': -1,
            'food_section_id': lastSection().section.id,
            'name': 'Other',
            'status': 'Active',
            'display_order': '999999',
          }),
          [],
        );
        lastSection().parts.add(otherPart);
      }
      otherPart.items.add(item);
    }

    // Drop empty sub-categories / sections (nothing to answer there).
    for (final s in sections.values) {
      s.parts.removeWhere((p) => p.items.isEmpty);
    }
    final result =
        sections.values.where((s) => s.parts.isNotEmpty).toList();

    final shown = result.fold<int>(
        0, (n, s) => n + s.parts.fold<int>(0, (m, p) => m + p.items.length));
    debugPrint('📋 Food checklist: ${iRows.length} items saved, '
        '${activeItems.length} active, $shown shown'
        '${orphans > 0 ? ', $orphans without a sub-category → "Other"' : ''}'
        '${skippedInactivePart > 0 ? ', $skippedInactivePart in inactive sub-categories (hidden)' : ''}.');
    return result;
  }

  // ---------- Food: inspections (Establishment tab) ----------

  /// Keeps the original created_at and the saved inspector_id on update
  /// (the model's toMap() has no inspector_id, and REPLACE would clear it).
  Future<void> saveFoodInspection(FoodInspectionModel inspection) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final existing = await db.query(
      tableFoodInspection,
      columns: ['created_at', 'inspector_id'],
      where: 'inspection_id = ?',
      whereArgs: [inspection.inspectionId],
      limit: 1,
    );
    final createdAt = existing.isNotEmpty
        ? (existing.first['created_at'] as String? ?? now)
        : now;
    final inspectorId =
        existing.isNotEmpty ? existing.first['inspector_id'] : null;
    await db.insert(
      tableFoodInspection,
      {
        ...inspection.copyWith(createdAt: createdAt, updatedAt: now).toMap(),
        if (inspectorId != null) 'inspector_id': inspectorId,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Saves the selected inspector's id on the Food inspection row.
  Future<void> setFoodInspectionInspectorId(
      String inspectionId, int? inspectorId) async {
    final db = await database;
    await db.update(
      tableFoodInspection,
      {'inspector_id': inspectorId},
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
    );
  }

  /// The inspector id saved for a Food inspection (null if none).
  Future<int?> getFoodInspectionInspectorId(String inspectionId) async {
    final db = await database;
    final rows = await db.query(
      tableFoodInspection,
      columns: ['inspector_id'],
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final v = rows.first['inspector_id'];
    return v is int ? v : int.tryParse('${v ?? ''}');
  }

  Future<void> updateFoodInspectionStep(String inspectionId, int step) async {
    final db = await database;
    await db.update(
      tableFoodInspection,
      {'current_step': step, 'updated_at': DateTime.now().toIso8601String()},
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
    );
  }

  Future<FoodInspectionModel?> getFoodInspectionById(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(
      tableFoodInspection,
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
      limit: 1,
    );
    return rows.isNotEmpty ? FoodInspectionModel.fromMap(rows.first) : null;
  }

  Future<List<FoodInspectionModel>> getIncompleteFoodInspections(
      int userId) async {
    final db = await database;
    final rows = await db.query(
      tableFoodInspection,
      where: 'user_id = ? AND status = ?',
      whereArgs: [userId, FoodInspectionModel.statusIncomplete],
      orderBy: 'updated_at DESC',
    );
    return rows.map(FoodInspectionModel.fromMap).toList();
  }

  /// inspection_id → number of answered checklist items (result set).
  Future<Map<String, int>> getFoodAnsweredCounts(int userId) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT a.inspection_id AS id, COUNT(*) AS c
      FROM $tableFoodAnswer a
      INNER JOIN $tableFoodInspection i ON i.inspection_id = a.inspection_id
      WHERE i.user_id = ? AND IFNULL(a.result, '') != ''
      GROUP BY a.inspection_id
    ''', [userId]);
    return {
      for (final r in rows) r['id'].toString(): (r['c'] as num?)?.toInt() ?? 0,
    };
  }

  // ---------- Food: answers ----------
  // Same row shape as MobileFoodInspectionAnswer → same model is reused.

  Future<void> saveFoodAnswers(
      List<MobileFoodInspectionAnswerModel> answers) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      for (final a in answers) {
        if (a.isEmpty) {
          await txn.delete(
            tableFoodAnswer,
            where: 'inspection_id = ? AND item_id = ?',
            whereArgs: [a.inspectionId, a.itemId],
          );
        } else {
          await txn.insert(
            tableFoodAnswer,
            {...a.toMap(), 'updated_at': now},
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
    });
  }

  Future<List<MobileFoodInspectionAnswerModel>> getFoodAnswers(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableFoodAnswer,
        where: 'inspection_id = ?', whereArgs: [inspectionId]);
    return rows.map(MobileFoodInspectionAnswerModel.fromMap).toList();
  }

  // ---------- Food: temperature observations ----------

  Future<void> saveFoodTemperatures(
      String inspectionId, List<MobileFoodTemperatureModel> rows) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      await txn.delete(tableFoodTemperature,
          where: 'inspection_id = ?', whereArgs: [inspectionId]);
      final batch = txn.batch();
      for (final r in rows.where((r) => !r.isEmpty)) {
        final map = r.toMap()
          ..remove('id')
          ..['updated_at'] = now;
        batch.insert(tableFoodTemperature, map);
      }
      await batch.commit(noResult: true);
    });
  }

  Future<List<MobileFoodTemperatureModel>> getFoodTemperatures(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(
      tableFoodTemperature,
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
      orderBy: 'sort_order ASC, id ASC',
    );
    return rows.map(MobileFoodTemperatureModel.fromMap).toList();
  }

  // ---------- Food: final submit ----------

  Future<void> saveFoodFinalSubmit(MobileFoodFinalSubmitModel data) async {
    final db = await database;
    await db.insert(
      tableFoodFinal,
      {...data.toMap(), 'updated_at': DateTime.now().toIso8601String()},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<MobileFoodFinalSubmitModel?> getFoodFinalSubmit(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableFoodFinal,
        where: 'inspection_id = ?', whereArgs: [inspectionId], limit: 1);
    return rows.isNotEmpty
        ? MobileFoodFinalSubmitModel.fromMap(rows.first)
        : null;
  }

  /// Deletes a Food inspection, its answers, temperatures, final row
  /// and its photo / signature files.
  Future<void> deleteFoodInspection(String inspectionId) async {
    final db = await database;
    await db.transaction((txn) async {
      for (final t in [
        tableFoodAnswer,
        tableFoodTemperature,
        tableFoodFinal,
        tableFoodInspection,
      ]) {
        await txn.delete(t,
            where: 'inspection_id = ?', whereArgs: [inspectionId]);
      }
    });
    try {
      final dir =
          Directory(join(await foodInspectionPhotoBaseDir(), inspectionId));
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (e) {
      debugPrint('⚠️ Delete food inspection photos error: $e');
    }
  }

  // =====================================================================
  // ---------- Temporary Food ----------
  // =====================================================================

  // ---------- Temp Food: permits ----------

  /// Replaces the local list with the latest one from the server.
  Future<void> saveTempFoodPermits(List<TempFoodPermitModel> list) =>
      _replaceAll(tableTempFoodPermit, list.map((e) => e.toDb()).toList());

  /// Not-deleted temp food permits, sorted by business name.
  Future<List<TempFoodPermitModel>> getTempFoodPermits() async {
    final db = await database;
    final rows = await db.query(
      tableTempFoodPermit,
      where: "IFNULL(isDelete, 0) = 0 AND IFNULL(deleted_at, '') = ''",
      orderBy: 'business_name COLLATE NOCASE ASC, id DESC',
    );
    return rows.map(TempFoodPermitModel.fromDb).toList();
  }

  Future<TempFoodPermitModel?> getTempFoodPermitById(int id) async {
    final db = await database;
    final rows = await db.query(
      tableTempFoodPermit,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isNotEmpty ? TempFoodPermitModel.fromDb(rows.first) : null;
  }

  // ---------- Temp Food: checklist ----------

  Future<void> saveTempFoodSections(List<TempFoodSectionModel> list) =>
      _replaceAll(tableTempFoodSection, list.map((e) => e.toJson()).toList());

  Future<void> saveTempFoodSectionParts(List<TempFoodSectionPartModel> list) =>
      _replaceAll(
          tableTempFoodSectionPart, list.map((e) => e.toJson()).toList());

  Future<void> saveTempFoodItems(List<TempFoodItemModel> list) =>
      _replaceAll(tableTempFoodItem, list.map((e) => e.toJson()).toList());

  /// Sections → Parts → Items in ONE JOIN query (active rows only).
  Future<List<TempFoodChecklistSectionNode>> getTempFoodChecklistTree() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT
        s.id AS s_id, s.name AS s_name, s.points AS s_points, s.status AS s_status,
        p.id AS p_id, p.food_section_id AS p_section_id, p.name AS p_name,
        p.status AS p_status, p.display_order AS p_display_order,
        i.id AS i_id, i.serial_number AS i_serial,
        i.food_section_part_id AS i_part_id, i.name AS i_name,
        i.point AS i_point, i.status AS i_status
      FROM $tableTempFoodSection s
      INNER JOIN $tableTempFoodSectionPart p ON p.food_section_id = s.id
      INNER JOIN $tableTempFoodItem i        ON i.food_section_part_id = p.id
      WHERE LOWER(IFNULL(s.status, 'active')) = 'active' AND IFNULL(s.deleted_at, '') = ''
        AND LOWER(IFNULL(p.status, 'active')) = 'active' AND IFNULL(p.deleted_at, '') = ''
        AND LOWER(IFNULL(i.status, 'active')) = 'active' AND IFNULL(i.deleted_at, '') = ''
      ORDER BY
        s.id ASC,
        CASE WHEN IFNULL(p.display_order, '') = '' THEN 999999
             ELSE CAST(p.display_order AS INTEGER) END ASC,
        p.id ASC,
        i.serial_number ASC,
        i.id ASC
    ''');

    final sections = <int, TempFoodChecklistSectionNode>{};
    final parts = <int, TempFoodChecklistPartNode>{};

    for (final r in rows) {
      final sId = r['s_id'] as int;
      final pId = r['p_id'] as int;

      final sectionNode = sections.putIfAbsent(
        sId,
        () => TempFoodChecklistSectionNode(
          TempFoodSectionModel.fromJson({
            'id': sId,
            'name': r['s_name'],
            'points': r['s_points'],
            'status': r['s_status'],
          }),
          [],
        ),
      );

      final partNode = parts.putIfAbsent(pId, () {
        final node = TempFoodChecklistPartNode(
          TempFoodSectionPartModel.fromJson({
            'id': pId,
            'food_section_id': r['p_section_id'],
            'name': r['p_name'],
            'status': r['p_status'],
            'display_order': r['p_display_order'],
          }),
          [],
        );
        sectionNode.parts.add(node);
        return node;
      });

      partNode.items.add(TempFoodItemModel.fromJson({
        'id': r['i_id'],
        'serial_number': r['i_serial'],
        'food_section_part_id': r['i_part_id'],
        'name': r['i_name'],
        'point': r['i_point'],
        'status': r['i_status'],
      }));
    }
    return sections.values.toList();
  }

  // ---------- Temp Food: inspections (Establishment tab) ----------

  /// Keeps the original created_at and the saved inspector_id on update.
  Future<void> saveTempFoodInspection(TempFoodInspectionModel inspection) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final existing = await db.query(
      tableTempFoodInspection,
      columns: ['created_at', 'inspector_id'],
      where: 'inspection_id = ?',
      whereArgs: [inspection.inspectionId],
      limit: 1,
    );
    final createdAt = existing.isNotEmpty
        ? (existing.first['created_at'] as String? ?? now)
        : now;
    final inspectorId =
        existing.isNotEmpty ? existing.first['inspector_id'] : null;
    await db.insert(
      tableTempFoodInspection,
      {
        ...inspection.copyWith(createdAt: createdAt, updatedAt: now).toMap(),
        if (inspectorId != null) 'inspector_id': inspectorId,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> setTempFoodInspectionInspectorId(
      String inspectionId, int? inspectorId) async {
    final db = await database;
    await db.update(
      tableTempFoodInspection,
      {'inspector_id': inspectorId},
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
    );
  }

  Future<int?> getTempFoodInspectionInspectorId(String inspectionId) async {
    final db = await database;
    final rows = await db.query(
      tableTempFoodInspection,
      columns: ['inspector_id'],
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final v = rows.first['inspector_id'];
    return v is int ? v : int.tryParse('${v ?? ''}');
  }

  Future<void> updateTempFoodInspectionStep(
      String inspectionId, int step) async {
    final db = await database;
    await db.update(
      tableTempFoodInspection,
      {'current_step': step, 'updated_at': DateTime.now().toIso8601String()},
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
    );
  }

  Future<TempFoodInspectionModel?> getTempFoodInspectionById(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(
      tableTempFoodInspection,
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
      limit: 1,
    );
    return rows.isNotEmpty ? TempFoodInspectionModel.fromMap(rows.first) : null;
  }

  Future<List<TempFoodInspectionModel>> getIncompleteTempFoodInspections(
      int userId) async {
    final db = await database;
    final rows = await db.query(
      tableTempFoodInspection,
      where: 'user_id = ? AND status = ?',
      whereArgs: [userId, TempFoodInspectionModel.statusIncomplete],
      orderBy: 'updated_at DESC',
    );
    return rows.map(TempFoodInspectionModel.fromMap).toList();
  }

  /// inspection_id → number of answered checklist items.
  Future<Map<String, int>> getTempFoodAnsweredCounts(int userId) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT a.inspection_id AS id, COUNT(*) AS c
      FROM $tableTempFoodAnswer a
      INNER JOIN $tableTempFoodInspection i ON i.inspection_id = a.inspection_id
      WHERE i.user_id = ? AND IFNULL(a.result, '') != ''
      GROUP BY a.inspection_id
    ''', [userId]);
    return {
      for (final r in rows) r['id'].toString(): (r['c'] as num?)?.toInt() ?? 0,
    };
  }

  // ---------- Temp Food: answers ----------

  Future<void> saveTempFoodAnswers(
      List<MobileFoodInspectionAnswerModel> answers) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      for (final a in answers) {
        if (a.isEmpty) {
          await txn.delete(
            tableTempFoodAnswer,
            where: 'inspection_id = ? AND item_id = ?',
            whereArgs: [a.inspectionId, a.itemId],
          );
        } else {
          await txn.insert(
            tableTempFoodAnswer,
            {...a.toMap(), 'updated_at': now},
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
    });
  }

  Future<List<MobileFoodInspectionAnswerModel>> getTempFoodAnswers(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableTempFoodAnswer,
        where: 'inspection_id = ?', whereArgs: [inspectionId]);
    return rows.map(MobileFoodInspectionAnswerModel.fromMap).toList();
  }

  // ---------- Temp Food: temperature observations ----------

  Future<void> saveTempFoodTemperatures(
      String inspectionId, List<MobileFoodTemperatureModel> rows) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      await txn.delete(tableTempFoodTemperature,
          where: 'inspection_id = ?', whereArgs: [inspectionId]);
      final batch = txn.batch();
      for (final r in rows.where((r) => !r.isEmpty)) {
        final map = r.toMap()
          ..remove('id')
          ..['updated_at'] = now;
        batch.insert(tableTempFoodTemperature, map);
      }
      await batch.commit(noResult: true);
    });
  }

  Future<List<MobileFoodTemperatureModel>> getTempFoodTemperatures(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(
      tableTempFoodTemperature,
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
      orderBy: 'sort_order ASC, id ASC',
    );
    return rows.map(MobileFoodTemperatureModel.fromMap).toList();
  }

  // ---------- Temp Food: final submit ----------

  Future<void> saveTempFoodFinalSubmit(MobileFoodFinalSubmitModel data) async {
    final db = await database;
    await db.insert(
      tableTempFoodFinal,
      {...data.toMap(), 'updated_at': DateTime.now().toIso8601String()},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<MobileFoodFinalSubmitModel?> getTempFoodFinalSubmit(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableTempFoodFinal,
        where: 'inspection_id = ?', whereArgs: [inspectionId], limit: 1);
    return rows.isNotEmpty
        ? MobileFoodFinalSubmitModel.fromMap(rows.first)
        : null;
  }

  /// Deletes a Temp Food inspection, its answers, temperatures, final row
  /// and its photo / signature files.
  Future<void> deleteTempFoodInspection(String inspectionId) async {
    final db = await database;
    await db.transaction((txn) async {
      for (final t in [
        tableTempFoodAnswer,
        tableTempFoodTemperature,
        tableTempFoodFinal,
        tableTempFoodInspection,
      ]) {
        await txn.delete(t,
            where: 'inspection_id = ?', whereArgs: [inspectionId]);
      }
    });
    try {
      final dir =
          Directory(join(await tempFoodInspectionPhotoBaseDir(), inspectionId));
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (e) {
      debugPrint('⚠️ Delete temp food inspection photos error: $e');
    }
  }

  // ---------- Temp Food: schedules ----------

  Future<void> saveTempFoodInspectionSchedules(
          List<TempFoodInspectionScheduleModel> list) =>
      _replaceAll(tableTempFoodInspectionSchedules,
          list.map((e) => e.toDb()).toList());

  static const String _tempFoodScheduleSelect = '''
    SELECT
      s.*,
      p.business_name    AS permit_business_name,
      p.permit_number    AS permit_permit_number,
      p.business_address AS permit_business_address
    FROM $tableTempFoodInspectionSchedules s
    LEFT JOIN $tableTempFoodPermit p ON p.id = s.temp_food_permit_id
  ''';

  /// Temp Food schedules joined with their permit, ordered by date.
  Future<List<TempFoodInspectionScheduleModel>> getTempFoodInspectionSchedules({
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
      $_tempFoodScheduleSelect
      ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'}
      ORDER BY
        CASE WHEN IFNULL(s.schedule_date, '') = '' THEN 1 ELSE 0 END ASC,
        s.schedule_date ASC,
        s.id ASC
    ''', args);
    return rows.map(TempFoodInspectionScheduleModel.fromDb).toList();
  }

  Future<TempFoodInspectionScheduleModel?> getTempFoodInspectionScheduleById(
      int id) async {
    final db = await database;
    final rows = await db.rawQuery(
      '$_tempFoodScheduleSelect WHERE s.id = ? LIMIT 1',
      [id],
    );
    return rows.isNotEmpty
        ? TempFoodInspectionScheduleModel.fromDb(rows.first)
        : null;
  }

  // =====================================================================
  // ---------- Tobacco ----------
  // =====================================================================

  // ---------- Tobacco: permits ----------

  /// Replaces the local list with the latest one from the server.
  Future<void> saveTobaccoPermits(List<TobaccoPermitModel> list) =>
      _replaceAll(tableTobaccoPermit, list.map((e) => e.toDb()).toList());

  /// Not-deleted tobacco permits, sorted by establishment name.
  Future<List<TobaccoPermitModel>> getTobaccoPermits() async {
    final db = await database;
    final rows = await db.query(
      tableTobaccoPermit,
      where: "IFNULL(isDelete, 0) = 0 AND IFNULL(deleted_at, '') = ''",
      orderBy: 'establishment_name COLLATE NOCASE ASC, id DESC',
    );
    return rows.map(TobaccoPermitModel.fromDb).toList();
  }

  Future<TobaccoPermitModel?> getTobaccoPermitById(int id) async {
    final db = await database;
    final rows = await db.query(tableTobaccoPermit,
        where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isNotEmpty ? TobaccoPermitModel.fromDb(rows.first) : null;
  }

  // ---------- Tobacco: checklist ----------

  /// Replaces sections, sub-sections and items in ONE transaction.
  Future<void> saveTobaccoChecklist(TobaccoChecklistData data) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(tableTobaccoSection);
      await txn.delete(tableTobaccoSubSection);
      await txn.delete(tableTobaccoItem);
      final batch = txn.batch();
      for (final s in data.sections) {
        batch.insert(tableTobaccoSection, s.toDb(),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final s in data.subSections) {
        batch.insert(tableTobaccoSubSection, s.toDb(),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final i in data.items) {
        batch.insert(tableTobaccoItem, i.toDb(),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }

  /// Sections → items → children (ALL rows; hide status 0 in the UI).
  Future<List<TobaccoSectionModel>> getTobaccoChecklist() async {
    final db = await database;
    final s = await db.query(tableTobaccoSection, orderBy: 'sort_order, id');
    final ss = await db.query(tableTobaccoSubSection, orderBy: 'id');
    final i = await db.query(tableTobaccoItem, orderBy: 'sort_order, id');
    return TobaccoChecklistData.buildTree(
      s.map(TobaccoSectionModel.fromDb).toList(),
      ss.map(TobaccoSubSectionModel.fromDb).toList(),
      i.map(TobaccoItemModel.fromDb).toList(),
    );
  }

  // ---------- Tobacco: operation types (Final Submit dropdown) ----------

  Future<List<TobaccoOperationTypeOption>> getTobaccoOperationTypeOptions()
      async {
    final db = await database;
    final rows = await db.query(
      tableMobileFoodOperationType,
      columns: ['id', 'name'],
      where: 'IFNULL(status, 1) = 1',
      orderBy: 'id ASC',
    );
    return rows.map(TobaccoOperationTypeOption.fromDb).toList();
  }

  // ---------- Tobacco: inspectors (dropdown) ----------

  Future<List<TobaccoInspectorOption>> getTobaccoInspectorOptions() async {
    final db = await database;
    final rows = await db.query(
      tableInspector,
      columns: ['id', 'first_name', 'last_name', 'email'],
      where: "IFNULL(deleted_at, '') = '' AND IFNULL(status, 1) != 0",
      orderBy: 'first_name COLLATE NOCASE, last_name COLLATE NOCASE',
    );
    return rows.map(TobaccoInspectorOption.fromDb).toList();
  }

  // ---------- Tobacco: inspections (Establishment tab) ----------

  /// Inserts or updates; keeps the original created_at.
  Future<void> saveTobaccoInspection(TobaccoInspectionModel inspection) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final existing = await db.query(
      tableTobaccoInspection,
      columns: ['created_at'],
      where: 'inspection_id = ?',
      whereArgs: [inspection.inspectionId],
      limit: 1,
    );
    final createdAt = existing.isNotEmpty
        ? (existing.first['created_at'] as String? ?? now)
        : now;
    await db.insert(
      tableTobaccoInspection,
      inspection.copyWith(createdAt: createdAt, updatedAt: now).toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateTobaccoInspectionStep(
      String inspectionId, int step) async {
    final db = await database;
    await db.update(
      tableTobaccoInspection,
      {'current_step': step, 'updated_at': DateTime.now().toIso8601String()},
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
    );
  }

  /// Id returned by POST /tobacco/inspection (so a failed answers call
  /// can be retried without creating the inspection twice).
  Future<void> setTobaccoServerInspectionId(
      String inspectionId, int? serverId) async {
    final db = await database;
    await db.update(
      tableTobaccoInspection,
      {
        'server_inspection_id': serverId,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
    );
  }

  Future<void> setTobaccoInspectionStatus(
      String inspectionId, String status) async {
    final db = await database;
    await db.update(
      tableTobaccoInspection,
      {'status': status, 'updated_at': DateTime.now().toIso8601String()},
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
    );
  }

  Future<TobaccoInspectionModel?> getTobaccoInspectionById(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableTobaccoInspection,
        where: 'inspection_id = ?', whereArgs: [inspectionId], limit: 1);
    return rows.isNotEmpty ? TobaccoInspectionModel.fromMap(rows.first) : null;
  }

  /// The latest incomplete inspection of [userId] for this permit + schedule
  /// (so re-opening the same permit / schedule resumes instead of duplicating).
  Future<TobaccoInspectionModel?> findIncompleteTobaccoInspection({
    required int userId,
    required int? permitId,
    required int scheduleId,
  }) async {
    if (permitId == null) return null;
    final db = await database;
    final rows = await db.query(
      tableTobaccoInspection,
      where: 'user_id = ? AND permit_id = ? AND schedule_id = ? AND status = ?',
      whereArgs: [
        userId,
        permitId,
        scheduleId,
        TobaccoInspectionModel.statusIncomplete,
      ],
      orderBy: 'updated_at DESC',
      limit: 1,
    );
    return rows.isNotEmpty ? TobaccoInspectionModel.fromMap(rows.first) : null;
  }

  Future<List<TobaccoInspectionModel>> getIncompleteTobaccoInspections(
      int userId) async {
    final db = await database;
    final rows = await db.query(
      tableTobaccoInspection,
      where: 'user_id = ? AND status = ?',
      whereArgs: [userId, TobaccoInspectionModel.statusIncomplete],
      orderBy: 'updated_at DESC',
    );
    return rows.map(TobaccoInspectionModel.fromMap).toList();
  }

  /// inspection_id → number of answered rows (Tobacco incomplete list).
  Future<Map<String, int>> getTobaccoAnsweredCounts(int userId) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT a.inspection_id AS id, COUNT(*) AS c
      FROM $tableTobaccoAnswer a
      INNER JOIN $tableTobaccoInspection i ON i.inspection_id = a.inspection_id
      WHERE i.user_id = ?
      GROUP BY a.inspection_id
    ''', [userId]);
    return {
      for (final r in rows) r['id'].toString(): (r['c'] as num?)?.toInt() ?? 0,
    };
  }

  // ---------- Tobacco: answers ----------

  /// Empty answers delete their row.
  Future<void> saveTobaccoAnswers(
      List<TobaccoInspectionAnswerModel> answers) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      for (final a in answers) {
        if (a.isEmpty) {
          await txn.delete(
            tableTobaccoAnswer,
            where: 'inspection_id = ? AND item_id = ?',
            whereArgs: [a.inspectionId, a.itemId],
          );
        } else {
          await txn.insert(
            tableTobaccoAnswer,
            {...a.toMap(), 'updated_at': now},
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
    });
  }

  Future<List<TobaccoInspectionAnswerModel>> getTobaccoAnswers(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableTobaccoAnswer,
        where: 'inspection_id = ?', whereArgs: [inspectionId]);
    return rows.map(TobaccoInspectionAnswerModel.fromMap).toList();
  }

  // ---------- Tobacco: final submit ----------

  Future<void> saveTobaccoFinalSubmit(TobaccoFinalSubmitModel data) async {
    final db = await database;
    await db.insert(
      tableTobaccoFinal,
      {...data.toMap(), 'updated_at': DateTime.now().toIso8601String()},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<TobaccoFinalSubmitModel?> getTobaccoFinalSubmit(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableTobaccoFinal,
        where: 'inspection_id = ?', whereArgs: [inspectionId], limit: 1);
    return rows.isNotEmpty ? TobaccoFinalSubmitModel.fromMap(rows.first) : null;
  }

  /// Deletes a Tobacco inspection, its answers, final row and files.
  Future<void> deleteTobaccoInspection(String inspectionId) async {
    final db = await database;
    await db.transaction((txn) async {
      for (final t in [
        tableTobaccoAnswer,
        tableTobaccoFinal,
        tableTobaccoInspection,
      ]) {
        await txn.delete(t,
            where: 'inspection_id = ?', whereArgs: [inspectionId]);
      }
    });
    try {
      final dir =
          Directory(join(await tobaccoInspectionFileBaseDir(), inspectionId));
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (e) {
      debugPrint('⚠️ Delete tobacco inspection files error: $e');
    }
  }

  // ---------- Tobacco: schedules ----------

  Future<void> saveTobaccoInspectionSchedules(
          List<TobaccoInspectionScheduleModel> list) =>
      _replaceAll(tableTobaccoInspectionSchedules,
          list.map((e) => e.toDb()).toList());

  static const String _tobaccoScheduleSelect = '''
    SELECT
      s.*,
      p.establishment_name AS permit_business_name,
      p.permit_number      AS permit_permit_number,
      p.business_address   AS permit_business_address,
      p.city               AS permit_city
    FROM $tableTobaccoInspectionSchedules s
    LEFT JOIN $tableTobaccoPermit p ON p.id = s.tobacco_permit_id
  ''';

  /// Tobacco schedules joined with their permit, ordered by date.
  Future<List<TobaccoInspectionScheduleModel>> getTobaccoInspectionSchedules({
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
      $_tobaccoScheduleSelect
      ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'}
      ORDER BY
        CASE WHEN IFNULL(s.schedule_date, '') = '' THEN 1 ELSE 0 END ASC,
        s.schedule_date ASC,
        s.id ASC
    ''', args);
    return rows.map(TobaccoInspectionScheduleModel.fromDb).toList();
  }

  Future<TobaccoInspectionScheduleModel?> getTobaccoInspectionScheduleById(
      int id) async {
    final db = await database;
    final rows = await db.rawQuery(
      '$_tobaccoScheduleSelect WHERE s.id = ? LIMIT 1',
      [id],
    );
    return rows.isNotEmpty
        ? TobaccoInspectionScheduleModel.fromDb(rows.first)
        : null;
  }

  // =====================================================================
  // ---------- Pool ----------
  // =====================================================================

  // ---------- Pool: permits ----------

  Future<void> savePoolPermits(List<PoolPermitModel> list) =>
      _replaceAll(tablePoolPermit, list.map((e) => e.toDb()).toList());

  Future<List<PoolPermitModel>> getPoolPermits() async {
    final db = await database;
    final rows = await db.query(
      tablePoolPermit,
      where: "IFNULL(isDelete, 0) = 0 AND IFNULL(deleted_at, '') = ''",
      orderBy: 'establishment_name COLLATE NOCASE ASC, id DESC',
    );
    return rows.map(PoolPermitModel.fromDb).toList();
  }

  Future<PoolPermitModel?> getPoolPermitById(int id) async {
    final db = await database;
    final rows = await db.query(tablePoolPermit,
        where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isNotEmpty ? PoolPermitModel.fromDb(rows.first) : null;
  }

  // ---------- Pool: questions ----------

  /// Saves parents and children as one flat table, keeping the API order.
  Future<void> savePoolItems(List<PoolItemModel> items) {
    final rows = <Map<String, dynamic>>[];
    var order = 0;
    for (final item in items) {
      rows.add(item.toDb(sortOrder: order++));
      for (final child in item.children) {
        rows.add(child.toDb(sortOrder: order++));
      }
    }
    return _replaceAll(tablePoolItem, rows);
  }

  /// Active questions, each with its active child readings.
  Future<List<PoolItemModel>> getPoolItemTree() async {
    final db = await database;
    final rows = await db.query(
      tablePoolItem,
      where: _activeWhere,
      orderBy: 'sort_order ASC, id ASC',
    );
    final all = rows.map(PoolItemModel.fromJson).toList();
    final childrenOf = <int, List<PoolItemModel>>{};
    for (final item in all) {
      final parent = item.parentId;
      if (parent != null) childrenOf.putIfAbsent(parent, () => []).add(item);
    }
    return [
      for (final item in all)
        if (item.parentId == null)
          item.withChildren(childrenOf[item.id] ?? const []),
    ];
  }

  /// Number of questions that can be ticked (readings are not counted).
  Future<int> countActivePoolItems() async {
    final db = await database;
    final r = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM $tablePoolItem '
      'WHERE parent_id IS NULL AND $_activeWhere',
    );
    return Sqflite.firstIntValue(r) ?? 0;
  }

  // ---------- Pool: inspections (Establishment tab) ----------

  /// Inserts or updates. An update keeps created_at and server_inspection_id.
  Future<void> savePoolInspection(PoolInspectionModel inspection) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final values = {...inspection.toMap(), 'updated_at': now};
    final changed = await db.update(
      tablePoolInspection,
      values,
      where: 'inspection_id = ?',
      whereArgs: [inspection.inspectionId],
    );
    if (changed == 0) {
      await db.insert(tablePoolInspection, {...values, 'created_at': now});
    }
  }

  Future<int?> getPoolInspectionInspectorId(String inspectionId) async {
    final db = await database;
    final rows = await db.query(
      tablePoolInspection,
      columns: ['inspector_id'],
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final v = rows.first['inspector_id'];
    return v is int ? v : int.tryParse('${v ?? ''}');
  }

  Future<void> updatePoolInspectionStep(String inspectionId, int step) async {
    final db = await database;
    await db.update(
      tablePoolInspection,
      {'current_step': step, 'updated_at': DateTime.now().toIso8601String()},
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
    );
  }

  /// Id returned by POST /pool/inspection, so a retry after a failed
  /// items call does not create the inspection twice.
  Future<void> setPoolServerInspectionId(
      String inspectionId, int serverId) async {
    final db = await database;
    await db.update(
      tablePoolInspection,
      {'server_inspection_id': serverId},
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
    );
  }

  Future<PoolInspectionModel?> getPoolInspectionById(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(tablePoolInspection,
        where: 'inspection_id = ?', whereArgs: [inspectionId], limit: 1);
    return rows.isNotEmpty ? PoolInspectionModel.fromMap(rows.first) : null;
  }

  Future<List<PoolInspectionModel>> getIncompletePoolInspections(
      int userId) async {
    final db = await database;
    final rows = await db.query(
      tablePoolInspection,
      where: 'user_id = ? AND status = ?',
      whereArgs: [userId, PoolInspectionModel.statusIncomplete],
      orderBy: 'updated_at DESC',
    );
    return rows.map(PoolInspectionModel.fromMap).toList();
  }

  /// inspection_id → number of answered questions.
  Future<Map<String, int>> getPoolAnsweredCounts(int userId) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT a.inspection_id AS id, COUNT(*) AS c
      FROM $tablePoolAnswer a
      INNER JOIN $tablePoolInspection i ON i.inspection_id = a.inspection_id
      WHERE i.user_id = ? AND IFNULL(a.result, '') != ''
      GROUP BY a.inspection_id
    ''', [userId]);
    return {
      for (final r in rows) r['id'].toString(): (r['c'] as num?)?.toInt() ?? 0,
    };
  }

  // ---------- Pool: answers ----------

  /// Empty answers delete their row.
  Future<void> savePoolAnswers(List<PoolInspectionAnswerModel> answers) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      for (final a in answers) {
        if (a.isEmpty) {
          await txn.delete(
            tablePoolAnswer,
            where: 'inspection_id = ? AND item_id = ?',
            whereArgs: [a.inspectionId, a.itemId],
          );
        } else {
          await txn.insert(
            tablePoolAnswer,
            {...a.toMap(), 'updated_at': now},
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
    });
  }

  Future<List<PoolInspectionAnswerModel>> getPoolAnswers(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(tablePoolAnswer,
        where: 'inspection_id = ?', whereArgs: [inspectionId]);
    return rows.map(PoolInspectionAnswerModel.fromMap).toList();
  }

  // ---------- Pool: final submit ----------

  Future<void> savePoolFinalSubmit(PoolFinalSubmitModel data) async {
    final db = await database;
    await db.insert(
      tablePoolFinal,
      {...data.toMap(), 'updated_at': DateTime.now().toIso8601String()},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<PoolFinalSubmitModel?> getPoolFinalSubmit(String inspectionId) async {
    final db = await database;
    final rows = await db.query(tablePoolFinal,
        where: 'inspection_id = ?', whereArgs: [inspectionId], limit: 1);
    return rows.isNotEmpty ? PoolFinalSubmitModel.fromMap(rows.first) : null;
  }

  /// Deletes a Pool inspection, its answers, final row and files.
  Future<void> deletePoolInspection(String inspectionId) async {
    final db = await database;
    await db.transaction((txn) async {
      for (final t in [
        tablePoolAnswer,
        tablePoolFinal,
        tablePoolInspection,
      ]) {
        await txn.delete(t,
            where: 'inspection_id = ?', whereArgs: [inspectionId]);
      }
    });
    try {
      final dir =
          Directory(join(await poolInspectionFileBaseDir(), inspectionId));
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (e) {
      debugPrint('⚠️ Delete pool inspection files error: $e');
    }
  }

  // ---------- Pool: schedules ----------

  Future<void> savePoolInspectionSchedules(
          List<PoolInspectionScheduleModel> list) =>
      _replaceAll(
          tablePoolInspectionSchedules, list.map((e) => e.toDb()).toList());

  /// Pool schedules joined with their permit, ordered by date.
  Future<List<PoolInspectionScheduleModel>> getPoolInspectionSchedules({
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
        p.establishment_name AS permit_business_name,
        p.permit_number      AS permit_permit_number,
        p.location           AS permit_business_address
      FROM $tablePoolInspectionSchedules s
      LEFT JOIN $tablePoolPermit p ON p.id = s.pool_permit_id
      ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'}
      ORDER BY
        CASE WHEN IFNULL(s.schedule_date, '') = '' THEN 1 ELSE 0 END ASC,
        s.schedule_date ASC,
        s.id ASC
    ''', args);
    return rows.map(PoolInspectionScheduleModel.fromDb).toList();
  }

  /// The schedule of [permitId] closest to [inspectionDate] (yyyy-MM-dd);
  /// null when the permit has no schedule.
  Future<int?> getPoolScheduleIdForPermit(
      int? permitId, String inspectionDate) async {
    if (permitId == null || permitId <= 0) return null;
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT id FROM $tablePoolInspectionSchedules
      WHERE pool_permit_id = ?
        AND IFNULL(deleted_at, '') = ''
        AND IFNULL(status, 1) != 0
      ORDER BY
        ABS(julianday(IFNULL(NULLIF(schedule_date, ''), '9999-12-31'))
            - julianday(?)) ASC,
        id DESC
      LIMIT 1
    ''', [permitId, inspectionDate]);
    if (rows.isEmpty) return null;
    final v = rows.first['id'];
    return v is int ? v : int.tryParse('${v ?? ''}');
  }

  // =====================================================================
  // ---------- Body Art ----------
  // =====================================================================

  // ---------- Body Art: permits ----------

  /// Replaces the local list with the latest one from the server.
  Future<void> saveBodyArtPermits(List<BodyArtPermitModel> list) =>
      _replaceAll(tableBodyArtPermit, list.map((e) => e.toDb()).toList());

  /// Not-deleted Body Art permits, sorted by facility name.
  Future<List<BodyArtPermitModel>> getBodyArtPermits() async {
    final db = await database;
    final rows = await db.query(
      tableBodyArtPermit,
      where: "IFNULL(isDelete, 0) = 0 AND IFNULL(deleted_at, '') = ''",
      orderBy: 'facility_name COLLATE NOCASE ASC, id DESC',
    );
    return rows.map(BodyArtPermitModel.fromDb).toList();
  }

  Future<BodyArtPermitModel?> getBodyArtPermitById(int id) async {
    final db = await database;
    final rows = await db.query(tableBodyArtPermit,
        where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isNotEmpty ? BodyArtPermitModel.fromDb(rows.first) : null;
  }

  // ---------- Body Art: checklist items ----------

  Future<void> saveBodyArtItems(List<BodyArtItemModel> list) =>
      _replaceAll(tableBodyArtItem, list.map((e) => e.toDb()).toList());

  /// Active items in API order.
  Future<List<BodyArtItemModel>> getBodyArtItems() async {
    final db = await database;
    final rows = await db.query(
      tableBodyArtItem,
      where: 'IFNULL(status, 1) = 1',
      orderBy: 'sort_order ASC, id ASC',
    );
    return rows.map(BodyArtItemModel.fromDb).toList();
  }

  // ---------- Body Art: inspections (Establishment + Final Submit) ----------

  /// Inserts or updates; keeps the original created_at.
  Future<void> saveBodyArtInspection(BodyArtInspectionModel inspection) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final existing = await db.query(
      tableBodyArtInspection,
      columns: ['created_at'],
      where: 'inspection_id = ?',
      whereArgs: [inspection.inspectionId],
      limit: 1,
    );
    final createdAt = existing.isNotEmpty
        ? (existing.first['created_at'] as String? ?? now)
        : now;
    await db.insert(
      tableBodyArtInspection,
      {
        ...inspection.toDb(),
        'status': BodyArtInspectionModel.statusIncomplete,
        'created_at': createdAt,
        'updated_at': now,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Moves the step forward only (never back).
  Future<void> updateBodyArtInspectionStep(
      String inspectionId, int step) async {
    final db = await database;
    await db.update(
      tableBodyArtInspection,
      {'current_step': step, 'updated_at': DateTime.now().toIso8601String()},
      where: 'inspection_id = ? AND IFNULL(current_step, 0) < ?',
      whereArgs: [inspectionId, step],
    );
  }

  Future<BodyArtInspectionModel?> getBodyArtInspectionById(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableBodyArtInspection,
        where: 'inspection_id = ?', whereArgs: [inspectionId], limit: 1);
    return rows.isNotEmpty ? BodyArtInspectionModel.fromDb(rows.first) : null;
  }

  Future<List<BodyArtInspectionModel>> getIncompleteBodyArtInspections(
      int userId) async {
    final db = await database;
    final rows = await db.query(
      tableBodyArtInspection,
      where: 'user_id = ? AND status = ?',
      whereArgs: [userId, BodyArtInspectionModel.statusIncomplete],
      orderBy: 'updated_at DESC',
    );
    return rows.map(BodyArtInspectionModel.fromDb).toList();
  }

  /// inspection_id → number of answered items (YES/NO or text filled).
  Future<Map<String, int>> getBodyArtAnsweredCounts(int userId) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT a.inspection_id AS id, COUNT(*) AS c
      FROM $tableBodyArtAnswer a
      INNER JOIN $tableBodyArtInspection i ON i.inspection_id = a.inspection_id
      WHERE i.user_id = ?
        AND (IFNULL(a.status, '') != '' OR TRIM(IFNULL(a.comment, '')) != '')
      GROUP BY a.inspection_id
    ''', [userId]);
    return {
      for (final r in rows) r['id'].toString(): (r['c'] as num?)?.toInt() ?? 0,
    };
  }

  // ---------- Body Art: answers ----------

  /// Empty answers (no YES/NO, no text, no photos) delete their row.
  Future<void> saveBodyArtAnswers(List<BodyArtAnswerModel> answers) async {
    if (answers.isEmpty) return;
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      for (final a in answers) {
        if (a.isEmpty) {
          await txn.delete(
            tableBodyArtAnswer,
            where: 'inspection_id = ? AND item_id = ?',
            whereArgs: [a.inspectionId, a.itemId],
          );
        } else {
          await txn.insert(
            tableBodyArtAnswer,
            {...a.toDb(), 'updated_at': now},
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
    });
  }

  Future<List<BodyArtAnswerModel>> getBodyArtAnswers(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableBodyArtAnswer,
        where: 'inspection_id = ?', whereArgs: [inspectionId]);
    return rows.map(BodyArtAnswerModel.fromDb).toList();
  }

  /// Deletes a Body Art inspection, its answers and its photo /
  /// signature files.
  Future<void> deleteBodyArtInspection(String inspectionId) async {
    final db = await database;
    await db.transaction((txn) async {
      for (final t in [tableBodyArtAnswer, tableBodyArtInspection]) {
        await txn.delete(t,
            where: 'inspection_id = ?', whereArgs: [inspectionId]);
      }
    });
    try {
      final dir =
          Directory(join(await bodyArtInspectionFileBaseDir(), inspectionId));
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (e) {
      debugPrint('⚠️ Delete body art inspection files error: $e');
    }
  }

  // =====================================================================
  // ---------- Building → Body Art ----------
  // =====================================================================

  static Map<String, dynamic> _decodeJson(Object? raw) {
    try {
      final d = jsonDecode('${raw ?? '{}'}');
      if (d is Map) return Map<String, dynamic>.from(d);
    } catch (_) {}
    return {};
  }

  // ---------- Body Art Building: permits ----------

  /// Replaces the local list with the latest one from the server.
  Future<void> saveBodyArtBuildingPermits(List<BodyArtPermitModel> list) =>
      _replaceAll(
          tableBodyArtBuildingPermit, list.map((e) => e.toDb()).toList());

  /// Not-deleted permits, sorted by facility name.
  Future<List<BodyArtPermitModel>> getBodyArtBuildingPermits() async {
    final db = await database;
    final rows = await db.query(
      tableBodyArtBuildingPermit,
      where: "IFNULL(isDelete, 0) = 0 AND IFNULL(deleted_at, '') = ''",
      orderBy: 'facility_name COLLATE NOCASE ASC, id DESC',
    );
    return rows.map(BodyArtPermitModel.fromDb).toList();
  }

  Future<BodyArtPermitModel?> getBodyArtBuildingPermitById(int id) async {
    final db = await database;
    final rows = await db.query(tableBodyArtBuildingPermit,
        where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isNotEmpty ? BodyArtPermitModel.fromDb(rows.first) : null;
  }

  // ---------- Body Art Building: sections + items ----------

  Future<void> saveBodyArtBuildingSections(
          List<BuildingBodyArtSectionModel> list) =>
      _replaceAll(
        tableBodyArtBuildingSection,
        list
            .map((s) => <String, dynamic>{
                  'id': s.id,
                  'name': s.name,
                  'status': s.status,
                  'sort_order': s.sortOrder,
                  'raw_json': jsonEncode(s.raw),
                })
            .toList(),
      );

  /// Active sections in API order.
  Future<List<BuildingBodyArtSectionModel>> getBodyArtBuildingSections() async {
    final db = await database;
    final rows = await db.query(
      tableBodyArtBuildingSection,
      where: 'IFNULL(status, 1) = 1',
      orderBy: 'sort_order ASC, id ASC',
    );
    return rows.map((r) {
      final raw = _decodeJson(r['raw_json']);
      return BuildingBodyArtSectionModel.fromJson(
        raw.isEmpty ? Map<String, dynamic>.from(r) : raw,
        sort: (r['sort_order'] as num?)?.toInt() ?? 0,
      );
    }).toList();
  }

  Future<void> saveBodyArtBuildingItems(List<BuildingBodyArtItemModel> list) =>
      _replaceAll(tableBodyArtBuildingItem, list.map((e) => e.toDb()).toList());

  /// Active items, by section then API order.
  Future<List<BuildingBodyArtItemModel>> getBodyArtBuildingItems() async {
    final db = await database;
    final rows = await db.query(
      tableBodyArtBuildingItem,
      where: 'IFNULL(status, 1) = 1',
      orderBy: 'section_id ASC, sort_order ASC, id ASC',
    );
    return rows.map(BuildingBodyArtItemModel.fromDb).toList();
  }

  Future<int> countActiveBodyArtBuildingItems() async {
    final db = await database;
    final r = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM $tableBodyArtBuildingItem '
      'WHERE IFNULL(status, 1) = 1',
    );
    return Sqflite.firstIntValue(r) ?? 0;
  }

  // ---------- Body Art Building: schedules ----------

  Future<void> saveBodyArtBuildingSchedules(
          List<BuildingBodyArtScheduleModel> list) =>
      _replaceAll(
        tableBodyArtBuildingInspectionSchedules,
        list
            .map((s) => <String, dynamic>{
                  'id': s.id,
                  'body_art_permit_id': s.permitId,
                  'inspector_id': s.inspectorId,
                  'schedule_date': s.scheduleDate,
                  'status': s.status,
                  'deleted_at': s.raw['deleted_at']?.toString(),
                  'raw_json': jsonEncode(s.raw),
                })
            .toList(),
      );

  /// Schedules (not deleted), joined with their permit so the facility
  /// name / number / address are filled when the schedule lacks them.
  /// Ordered by schedule date. [inspectorId] limits to one inspector.
  Future<List<BuildingBodyArtScheduleModel>> getBodyArtBuildingSchedules({
    int? inspectorId,
  }) async {
    final db = await database;
    final args = <Object?>[];
    var where = "IFNULL(s.deleted_at, '') = ''";
    if (inspectorId != null) {
      where += ' AND s.inspector_id = ?';
      args.add(inspectorId);
    }
    final rows = await db.rawQuery('''
      SELECT
        s.*,
        p.facility_name    AS permit_facility_name,
        p.permit_number    AS permit_permit_number,
        p.facility_address AS permit_facility_address
      FROM $tableBodyArtBuildingInspectionSchedules s
      LEFT JOIN $tableBodyArtBuildingPermit p ON p.id = s.body_art_permit_id
      WHERE $where
      ORDER BY
        CASE WHEN IFNULL(s.schedule_date, '') = '' THEN 1 ELSE 0 END ASC,
        s.schedule_date ASC,
        s.id ASC
    ''', args);

    return rows.map((r) {
      final raw = _decodeJson(r['raw_json']);
      void fill(String key, Object? value) {
        final current = '${raw[key] ?? ''}'.trim();
        final v = '${value ?? ''}'.trim();
        if (current.isEmpty && v.isNotEmpty) raw[key] = v;
      }

      raw['id'] ??= r['id'];
      raw['body_art_permit_id'] ??= r['body_art_permit_id'];
      fill('facility_name', r['permit_facility_name']);
      fill('permit_number', r['permit_permit_number']);
      fill('facility_address', r['permit_facility_address']);
      return BuildingBodyArtScheduleModel.fromJson(raw);
    }).toList();
  }

  // ---------- Body Art Building: inspections ----------

  /// Inserts or updates. An update keeps created_at and
  /// server_inspection_id (they are not in the model's map).
  Future<void> saveBodyArtBuildingInspection(
      BuildingBodyArtInspectionModel inspection) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final values = {
      ...inspection.toDb(),
      'status': 'incomplete',
      'updated_at': now,
    };
    final changed = await db.update(
      tableBodyArtBuildingInspection,
      values,
      where: 'inspection_id = ?',
      whereArgs: [inspection.inspectionId],
    );
    if (changed == 0) {
      await db.insert(
          tableBodyArtBuildingInspection, {...values, 'created_at': now});
    }
  }

  /// Moves the step forward only (never back).
  Future<void> updateBodyArtBuildingInspectionStep(
      String inspectionId, int step) async {
    final db = await database;
    await db.update(
      tableBodyArtBuildingInspection,
      {'current_step': step, 'updated_at': DateTime.now().toIso8601String()},
      where: 'inspection_id = ? AND IFNULL(current_step, 0) < ?',
      whereArgs: [inspectionId, step],
    );
  }

  /// Id returned by POST /body-art/inspection, so a retry after a failed
  /// items call does not create the inspection twice.
  Future<void> setBodyArtBuildingServerInspectionId(
      String inspectionId, int? serverId) async {
    final db = await database;
    await db.update(
      tableBodyArtBuildingInspection,
      {'server_inspection_id': serverId},
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
    );
  }

  Future<int?> getBodyArtBuildingServerInspectionId(String inspectionId) async {
    final db = await database;
    final rows = await db.query(
      tableBodyArtBuildingInspection,
      columns: ['server_inspection_id'],
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final v = rows.first['server_inspection_id'];
    return v is int ? v : int.tryParse('${v ?? ''}');
  }

  Future<BuildingBodyArtInspectionModel?> getBodyArtBuildingInspectionById(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableBodyArtBuildingInspection,
        where: 'inspection_id = ?', whereArgs: [inspectionId], limit: 1);
    return rows.isNotEmpty
        ? BuildingBodyArtInspectionModel.fromDb(rows.first)
        : null;
  }

  Future<List<BuildingBodyArtInspectionModel>>
      getIncompleteBodyArtBuildingInspections(int userId) async {
    final db = await database;
    final rows = await db.query(
      tableBodyArtBuildingInspection,
      where: 'user_id = ? AND status = ?',
      whereArgs: [userId, 'incomplete'],
      orderBy: 'updated_at DESC',
    );
    return rows.map(BuildingBodyArtInspectionModel.fromDb).toList();
  }

  /// inspection_id → number of answered items (YES/NO or text filled).
  Future<Map<String, int>> getBodyArtBuildingAnsweredCounts(int userId) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT a.inspection_id AS id, COUNT(*) AS c
      FROM $tableBodyArtBuildingAnswer a
      INNER JOIN $tableBodyArtBuildingInspection i
        ON i.inspection_id = a.inspection_id
      WHERE i.user_id = ?
        AND (IFNULL(a.status, '') != '' OR TRIM(IFNULL(a.comment, '')) != '')
      GROUP BY a.inspection_id
    ''', [userId]);
    return {
      for (final r in rows) r['id'].toString(): (r['c'] as num?)?.toInt() ?? 0,
    };
  }

  // ---------- Body Art Building: answers ----------

  /// Empty answers (no YES/NO, no text, no photos) delete their row.
  Future<void> saveBodyArtBuildingAnswers(
      List<BodyArtAnswerModel> answers) async {
    if (answers.isEmpty) return;
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      for (final a in answers) {
        if (a.isEmpty) {
          await txn.delete(
            tableBodyArtBuildingAnswer,
            where: 'inspection_id = ? AND item_id = ?',
            whereArgs: [a.inspectionId, a.itemId],
          );
        } else {
          await txn.insert(
            tableBodyArtBuildingAnswer,
            {...a.toDb(), 'updated_at': now},
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
    });
  }

  Future<List<BodyArtAnswerModel>> getBodyArtBuildingAnswers(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableBodyArtBuildingAnswer,
        where: 'inspection_id = ?', whereArgs: [inspectionId]);
    return rows.map(BodyArtAnswerModel.fromDb).toList();
  }

  /// Deletes a Body Art Building inspection, its answers and its
  /// photo / signature files.
  Future<void> deleteBodyArtBuildingInspection(String inspectionId) async {
    final db = await database;
    await db.transaction((txn) async {
      for (final t in [
        tableBodyArtBuildingAnswer,
        tableBodyArtBuildingInspection,
      ]) {
        await txn.delete(t,
            where: 'inspection_id = ?', whereArgs: [inspectionId]);
      }
    });
    try {
      final dir = Directory(
          join(await bodyArtBuildingInspectionFileBaseDir(), inspectionId));
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (e) {
      debugPrint('⚠️ Delete body art building inspection files error: $e');
    }
  }

  // =====================================================================
  // ---------- Hotel ----------
  // =====================================================================

  // ---------- Hotel: permits ----------

  Future<void> saveHotelPermits(List<HotelPermitModel> list) =>
      _replaceAll(tableHotelPermit, list.map((e) => e.toDb()).toList());

  /// Not-deleted hotel permits, sorted by establishment name.
  Future<List<HotelPermitModel>> getHotelPermits() async {
    final db = await database;
    final rows = await db.query(
      tableHotelPermit,
      where: "IFNULL(isDelete, 0) = 0 AND IFNULL(deleted_at, '') = ''",
      orderBy: 'establishment_name COLLATE NOCASE ASC, id DESC',
    );
    return rows.map(HotelPermitModel.fromDb).toList();
  }

  Future<HotelPermitModel?> getHotelPermitById(int id) async {
    final db = await database;
    final rows = await db.query(tableHotelPermit,
        where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isNotEmpty ? HotelPermitModel.fromDb(rows.first) : null;
  }

  // ---------- Hotel: sections + items ----------

  Future<void> saveHotelSections(List<HotelSectionModel> list) =>
      _replaceAll(tableHotelSection, list.map((e) => e.toDb()).toList());

  /// Active sections in API order.
  Future<List<HotelSectionModel>> getHotelSections() async {
    final db = await database;
    final rows = await db.query(
      tableHotelSection,
      where: 'IFNULL(status, 1) = 1',
      orderBy: 'sort_order ASC, id ASC',
    );
    return rows.map(HotelSectionModel.fromDb).toList();
  }

  Future<void> saveHotelItems(List<HotelItemModel> list) =>
      _replaceAll(tableHotelItem, list.map((e) => e.toDb()).toList());

  /// Active items, by section then API order.
  Future<List<HotelItemModel>> getHotelItems() async {
    final db = await database;
    final rows = await db.query(
      tableHotelItem,
      where: 'IFNULL(status, 1) = 1',
      orderBy: 'section_id ASC, sort_order ASC, id ASC',
    );
    return rows.map(HotelItemModel.fromDb).toList();
  }

  Future<int> countActiveHotelItems() async {
    final db = await database;
    final r = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM $tableHotelItem WHERE IFNULL(status, 1) = 1',
    );
    return Sqflite.firstIntValue(r) ?? 0;
  }

  // ---------- Hotel: schedules ----------

  Future<void> saveHotelSchedules(List<HotelScheduleModel> list) => _replaceAll(
        tableHotelInspectionSchedules,
        list
            .map((s) => <String, dynamic>{
                  'id': s.id,
                  'hotel_permit_id': s.permitId,
                  'inspector_id': s.inspectorId,
                  'schedule_date': s.scheduleDate,
                  'status': s.status,
                  'deleted_at': s.raw['deleted_at']?.toString(),
                  'raw_json': jsonEncode(s.raw),
                })
            .toList(),
      );

  /// Schedules (not deleted) joined with their permit, so the establishment
  /// name / number / address are filled when the schedule lacks them.
  Future<List<HotelScheduleModel>> getHotelSchedules({int? inspectorId}) async {
    final db = await database;
    final args = <Object?>[];
    var where = "IFNULL(s.deleted_at, '') = ''";
    if (inspectorId != null) {
      where += ' AND s.inspector_id = ?';
      args.add(inspectorId);
    }
    final rows = await db.rawQuery('''
      SELECT
        s.*,
        p.establishment_name AS permit_establishment_name,
        p.permit_number      AS permit_permit_number,
        p.address            AS permit_address
      FROM $tableHotelInspectionSchedules s
      LEFT JOIN $tableHotelPermit p ON p.id = s.hotel_permit_id
      WHERE $where
      ORDER BY
        CASE WHEN IFNULL(s.schedule_date, '') = '' THEN 1 ELSE 0 END ASC,
        s.schedule_date ASC,
        s.id ASC
    ''', args);

    return rows.map((r) {
      final raw = _decodeJson(r['raw_json']);
      void fill(String key, Object? value) {
        final current = '${raw[key] ?? ''}'.trim();
        final v = '${value ?? ''}'.trim();
        if (current.isEmpty && v.isNotEmpty) raw[key] = v;
      }

      raw['id'] ??= r['id'];
      raw['hotel_permit_id'] ??= r['hotel_permit_id'];
      fill('establishment_name', r['permit_establishment_name']);
      fill('permit_number', r['permit_permit_number']);
      fill('address', r['permit_address']);
      return HotelScheduleModel.fromJson(raw);
    }).toList();
  }

  // ---------- Hotel: inspections ----------

  /// Inserts or updates. An update keeps created_at and server_inspection_id.
  Future<void> saveHotelInspection(HotelInspectionModel inspection) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final values = {
      ...inspection.toDb(),
      'status': HotelInspectionModel.statusIncomplete,
      'updated_at': now,
    };
    final changed = await db.update(
      tableHotelInspection,
      values,
      where: 'inspection_id = ?',
      whereArgs: [inspection.inspectionId],
    );
    if (changed == 0) {
      await db.insert(tableHotelInspection, {...values, 'created_at': now});
    }
  }

  /// Moves the step forward only (never back).
  Future<void> updateHotelInspectionStep(String inspectionId, int step) async {
    final db = await database;
    await db.update(
      tableHotelInspection,
      {'current_step': step, 'updated_at': DateTime.now().toIso8601String()},
      where: 'inspection_id = ? AND IFNULL(current_step, 0) < ?',
      whereArgs: [inspectionId, step],
    );
  }

  /// Id returned by POST /hotel/inspection, so a retry after a failed
  /// items call does not create the inspection twice.
  Future<void> setHotelServerInspectionId(
      String inspectionId, int? serverId) async {
    final db = await database;
    await db.update(
      tableHotelInspection,
      {'server_inspection_id': serverId},
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
    );
  }

  Future<int?> getHotelServerInspectionId(String inspectionId) async {
    final db = await database;
    final rows = await db.query(
      tableHotelInspection,
      columns: ['server_inspection_id'],
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final v = rows.first['server_inspection_id'];
    return v is int ? v : int.tryParse('${v ?? ''}');
  }

  Future<HotelInspectionModel?> getHotelInspectionById(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableHotelInspection,
        where: 'inspection_id = ?', whereArgs: [inspectionId], limit: 1);
    return rows.isNotEmpty ? HotelInspectionModel.fromDb(rows.first) : null;
  }

  Future<List<HotelInspectionModel>> getIncompleteHotelInspections(
      int userId) async {
    final db = await database;
    final rows = await db.query(
      tableHotelInspection,
      where: 'user_id = ? AND status = ?',
      whereArgs: [userId, HotelInspectionModel.statusIncomplete],
      orderBy: 'updated_at DESC',
    );
    return rows.map(HotelInspectionModel.fromDb).toList();
  }

  /// inspection_id → number of answered items (all rooms together).
  Future<Map<String, int>> getHotelAnsweredCounts(int userId) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT a.inspection_id AS id, COUNT(*) AS c
      FROM $tableHotelAnswer a
      INNER JOIN $tableHotelInspection i ON i.inspection_id = a.inspection_id
      WHERE i.user_id = ?
        AND (IFNULL(a.status, '') != '' OR TRIM(IFNULL(a.comment, '')) != '')
      GROUP BY a.inspection_id
    ''', [userId]);
    return {
      for (final r in rows) r['id'].toString(): (r['c'] as num?)?.toInt() ?? 0,
    };
  }

  /// inspection_id → number of rooms.
  Future<Map<String, int>> getHotelRoomCounts(int userId) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT r.inspection_id AS id, COUNT(*) AS c
      FROM $tableHotelRoom r
      INNER JOIN $tableHotelInspection i ON i.inspection_id = r.inspection_id
      WHERE i.user_id = ?
      GROUP BY r.inspection_id
    ''', [userId]);
    return {
      for (final r in rows) r['id'].toString(): (r['c'] as num?)?.toInt() ?? 0,
    };
  }

  // ---------- Hotel: rooms (looping) ----------

  /// Replaces the rooms of [inspectionId].
  Future<void> saveHotelRooms(
      String inspectionId, List<HotelRoomModel> rooms) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(tableHotelRoom,
          where: 'inspection_id = ?', whereArgs: [inspectionId]);
      for (final r in rooms) {
        await txn.insert(tableHotelRoom, {
          'inspection_id': inspectionId,
          'looping_id': r.loopingId,
          'room_no': r.roomNo,
        });
      }
    });
  }

  Future<List<HotelRoomModel>> getHotelRooms(String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableHotelRoom,
        where: 'inspection_id = ?',
        whereArgs: [inspectionId],
        orderBy: 'looping_id ASC');
    return rows
        .map((r) => HotelRoomModel(
              loopingId: (r['looping_id'] as num?)?.toInt() ?? 1,
              roomNo: r['room_no']?.toString() ?? '',
            ))
        .toList();
  }

  // ---------- Hotel: answers ----------

  /// Empty answers (no ✓/✗, no comment, no photos) delete their row.
  Future<void> saveHotelAnswers(List<HotelAnswerModel> answers) async {
    if (answers.isEmpty) return;
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      for (final a in answers) {
        if (a.isEmpty) {
          await txn.delete(
            tableHotelAnswer,
            where: 'inspection_id = ? AND looping_id = ? AND item_id = ?',
            whereArgs: [a.inspectionId, a.loopingId, a.itemId],
          );
        } else {
          await txn.insert(
            tableHotelAnswer,
            {...a.toDb(), 'updated_at': now},
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
    });
  }

  Future<List<HotelAnswerModel>> getHotelAnswers(String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableHotelAnswer,
        where: 'inspection_id = ?', whereArgs: [inspectionId]);
    return rows.map(HotelAnswerModel.fromDb).toList();
  }

  /// Answers of one room (when the room is removed).
  Future<void> deleteHotelAnswersForRoom(
      String inspectionId, int loopingId) async {
    final db = await database;
    await db.delete(tableHotelAnswer,
        where: 'inspection_id = ? AND looping_id = ?',
        whereArgs: [inspectionId, loopingId]);
  }

  /// Deletes a Hotel inspection, its rooms, answers and files.
  Future<void> deleteHotelInspection(String inspectionId) async {
    final db = await database;
    await db.transaction((txn) async {
      for (final t in [tableHotelAnswer, tableHotelRoom, tableHotelInspection]) {
        await txn.delete(t,
            where: 'inspection_id = ?', whereArgs: [inspectionId]);
      }
    });
    try {
      final dir =
          Directory(join(await hotelInspectionFileBaseDir(), inspectionId));
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (e) {
      debugPrint('⚠️ Delete hotel inspection files error: $e');
    }
  }

  // =====================================================================
  // ---------- Vacancy ----------
  // =====================================================================

  // ---------- Vacancy: permits ----------

  Future<void> saveVacancyPermits(List<VacancyPermitModel> list) =>
      _replaceAll(tableVacancyPermit, list.map((e) => e.toDb()).toList());

  Future<List<VacancyPermitModel>> getVacancyPermits() async {
    final db = await database;
    final rows = await db.query(
      tableVacancyPermit,
      where: "IFNULL(isDelete, 0) = 0 AND IFNULL(deleted_at, '') = ''",
      orderBy: 'id DESC',
    );
    return rows.map(VacancyPermitModel.fromDb).toList();
  }

  Future<VacancyPermitModel?> getVacancyPermitById(int id) async {
    final db = await database;
    final rows = await db.query(tableVacancyPermit,
        where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isNotEmpty ? VacancyPermitModel.fromDb(rows.first) : null;
  }

  // ---------- Vacancy: checklist (sections + items) ----------

  /// Sections and items in one transaction, so the checklist is never
  /// half-updated.
  Future<void> saveVacancyChecklist(
    List<VacancySectionModel> sections,
    List<VacancyItemModel> items,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(tableVacancySection);
      await txn.delete(tableVacancyItem);
      final batch = txn.batch();
      for (var i = 0; i < sections.length; i++) {
        batch.insert(tableVacancySection, sections[i].toDb(sortOrder: i),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (var i = 0; i < items.length; i++) {
        batch.insert(tableVacancyItem, items[i].toDb(sortOrder: i),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }

  /// Active sections in API order, each with its active items.
  /// Sections without items are left out.
  Future<List<VacancySectionModel>> getVacancyChecklist() async {
    final db = await database;
    final sRows = await db.query(
      tableVacancySection,
      where: "IFNULL(status, 1) = 1 AND IFNULL(deleted_at, '') = ''",
      orderBy: 'sort_order ASC, id ASC',
    );
    final iRows = await db.query(
      tableVacancyItem,
      where: 'IFNULL(status, 1) = 1',
      orderBy: 'sort_order ASC, id ASC',
    );
    final bySection = <int, List<VacancyItemModel>>{};
    for (final r in iRows) {
      final item = VacancyItemModel.fromDb(r);
      bySection.putIfAbsent(item.sectionId, () => []).add(item);
    }
    return sRows
        .map(VacancySectionModel.fromDb)
        .where((s) => (bySection[s.id] ?? const []).isNotEmpty)
        .map((s) => s.withItems(bySection[s.id]!))
        .toList();
  }

  /// section_id → number of active items (for progress bars).
  Future<Map<int, int>> getVacancyItemCountsBySection() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT section_id, COUNT(*) AS c FROM $tableVacancyItem
      WHERE IFNULL(status, 1) = 1
      GROUP BY section_id
    ''');
    return {
      for (final r in rows)
        (r['section_id'] as num?)?.toInt() ?? 0: (r['c'] as num?)?.toInt() ?? 0,
    };
  }

  // ---------- Vacancy: inspections ----------

  /// Insert or update the Establishment columns only (server id, section
  /// copies and Final Submit values are saved by their own methods).
  Future<void> saveVacancyInspection(VacancyInspectionModel i) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final values = {...i.toEstablishmentMap(), 'updated_at': now};
    final n = await db.update(tableVacancyInspection, values,
        where: 'inspection_id = ?', whereArgs: [i.inspectionId]);
    if (n == 0) {
      await db.insert(tableVacancyInspection, {
        ...values,
        'section_loops_json':
            VacancyInspectionModel.encodeLoops(i.sectionLoops),
        'created_at': now,
      });
    }
  }

  Future<void> _updateVacancyInspection(
      String inspectionId, Map<String, Object?> values) async {
    final db = await database;
    await db.update(
      tableVacancyInspection,
      {...values, 'updated_at': DateTime.now().toIso8601String()},
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
    );
  }

  Future<void> updateVacancyInspectionStep(String inspectionId, int step) =>
      _updateVacancyInspection(inspectionId, {'current_step': step});

  Future<void> setVacancyServerInspectionId(
          String inspectionId, int serverId) =>
      _updateVacancyInspection(
          inspectionId, {'server_inspection_id': serverId});

  Future<void> saveVacancySectionLoops(
          String inspectionId, Map<int, int> loops) =>
      _updateVacancyInspection(inspectionId,
          {'section_loops_json': VacancyInspectionModel.encodeLoops(loops)});

  Future<void> saveVacancyInspector(
          String inspectionId, int? inspectorId, String name) =>
      _updateVacancyInspection(
          inspectionId, {'inspector_id': inspectorId, 'inspector': name});

  Future<void> saveVacancyFinalSubmit(
    String inspectionId, {
    required String oneOrMoreViolations,
    required String? inspectorSignPath,
    required String signDate,
  }) =>
      _updateVacancyInspection(inspectionId, {
        'one_or_more_violations': oneOrMoreViolations,
        'inspector_sign_path': inspectorSignPath,
        'sign_date': signDate,
      });

  Future<VacancyInspectionModel?> getVacancyInspectionById(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableVacancyInspection,
        where: 'inspection_id = ?', whereArgs: [inspectionId], limit: 1);
    return rows.isNotEmpty ? VacancyInspectionModel.fromMap(rows.first) : null;
  }

  Future<List<VacancyInspectionModel>> getIncompleteVacancyInspections(
      int userId) async {
    final db = await database;
    final rows = await db.query(
      tableVacancyInspection,
      where: 'user_id = ? AND status = ?',
      whereArgs: [userId, VacancyInspectionModel.statusIncomplete],
      orderBy: 'updated_at DESC',
    );
    return rows.map(VacancyInspectionModel.fromMap).toList();
  }

  /// inspection_id → number of items answered YES / NO.
  Future<Map<String, int>> getVacancyAnsweredCounts(int userId) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT a.inspection_id AS id, COUNT(*) AS c
      FROM $tableVacancyAnswer a
      INNER JOIN $tableVacancyInspection i
        ON i.inspection_id = a.inspection_id
      WHERE i.user_id = ? AND IFNULL(a.status, '') != ''
      GROUP BY a.inspection_id
    ''', [userId]);
    return {
      for (final r in rows) r['id'].toString(): (r['c'] as num?)?.toInt() ?? 0,
    };
  }

  /// Deletes a Vacancy inspection, its answers and its photo / signature
  /// files.
  Future<void> deleteVacancyInspection(String inspectionId) async {
    final db = await database;
    await db.transaction((txn) async {
      for (final t in [tableVacancyAnswer, tableVacancyInspection]) {
        await txn.delete(t,
            where: 'inspection_id = ?', whereArgs: [inspectionId]);
      }
    });
    try {
      final dir =
          Directory(join(await vacancyInspectionFileBaseDir(), inspectionId));
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (e) {
      debugPrint('⚠️ Delete vacancy inspection files error: $e');
    }
  }

  // ---------- Vacancy: answers ----------

  /// Empty answers (no YES/NO, no comment, no photos) delete their row.
  Future<void> saveVacancyAnswers(List<VacancyAnswerModel> answers) async {
    if (answers.isEmpty) return;
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      for (final a in answers) {
        if (a.isEmpty) {
          await txn.delete(
            tableVacancyAnswer,
            where: 'inspection_id = ? AND looping_id = ? AND item_id = ?',
            whereArgs: [a.inspectionId, a.loopingId, a.itemId],
          );
        } else {
          await txn.insert(tableVacancyAnswer, {...a.toDb(), 'updated_at': now},
              conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
    });
  }

  Future<List<VacancyAnswerModel>> getVacancyAnswers(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableVacancyAnswer,
        where: 'inspection_id = ?', whereArgs: [inspectionId]);
    return rows.map(VacancyAnswerModel.fromDb).toList();
  }

  /// Answers of one section copy (when that copy is removed).
  Future<void> deleteVacancyAnswersForLoop(
      String inspectionId, int sectionId, int loopingId) async {
    final db = await database;
    await db.delete(tableVacancyAnswer,
        where: 'inspection_id = ? AND section_id = ? AND looping_id = ?',
        whereArgs: [inspectionId, sectionId, loopingId]);
  }

  /// Marks answers as sent to /vacancy/inspection-item (not sent again on
  /// a retry).
  Future<void> markVacancyAnswersUploaded(
      String inspectionId, List<VacancyAnswerModel> answers) async {
    if (answers.isEmpty) return;
    final db = await database;
    await db.transaction((txn) async {
      for (final a in answers) {
        await txn.update(
          tableVacancyAnswer,
          {'uploaded': 1},
          where: 'inspection_id = ? AND looping_id = ? AND item_id = ?',
          whereArgs: [inspectionId, a.loopingId, a.itemId],
        );
      }
    });
  }

  // ---------- Vacancy: schedules ----------

  Future<void> saveVacancyInspectionSchedules(
          List<VacancyInspectionScheduleModel> list) =>
      _replaceAll(tableVacancyInspectionSchedules,
          list.map((e) => e.toDb()).toList());

  /// Vacancy schedules joined with their permit, ordered by date.
  Future<List<VacancyInspectionScheduleModel>> getVacancyInspectionSchedules({
    int? inspectorId,
  }) async {
    final db = await database;
    final where = <String>[
      "IFNULL(s.deleted_at, '') = '' AND IFNULL(s.status, 1) != 0",
    ];
    final args = <Object?>[];
    if (inspectorId != null) {
      where.add('s.inspector_id = ?');
      args.add(inspectorId);
    }
    final rows = await db.rawQuery('''
      SELECT
        s.*,
        p.permit_number  AS p_permit_number,
        p.rental_address AS p_rental_address,
        p.owner_name     AS p_owner_name
      FROM $tableVacancyInspectionSchedules s
      LEFT JOIN $tableVacancyPermit p ON p.id = s.permit_id
      WHERE ${where.join(' AND ')}
      ORDER BY
        CASE WHEN IFNULL(s.schedule_date, '') = '' THEN 1 ELSE 0 END ASC,
        s.schedule_date ASC,
        s.id ASC
    ''', args);
    return rows.map(VacancyInspectionScheduleModel.fromDb).toList();
  }

  /// The schedule of [permitId] closest to [inspectionDate] (yyyy-MM-dd);
  /// null when the permit has no schedule.
  Future<int?> getVacancyScheduleIdForPermit(
      int? permitId, String inspectionDate) async {
    if (permitId == null || permitId <= 0) return null;
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT id FROM $tableVacancyInspectionSchedules
      WHERE permit_id = ?
        AND IFNULL(deleted_at, '') = ''
        AND IFNULL(status, 1) != 0
      ORDER BY
        ABS(julianday(IFNULL(NULLIF(schedule_date, ''), '9999-12-31'))
            - julianday(?)) ASC,
        id DESC
      LIMIT 1
    ''', [permitId, inspectionDate]);
    if (rows.isEmpty) return null;
    final v = rows.first['id'];
    return v is int ? v : int.tryParse('${v ?? ''}');
  }

  // ---------- Vacancy: files (photos + signature) ----------
  // The tables keep paths RELATIVE to vacancyInspectionFileBaseDir().

  /// Relative path → absolute path; null when empty or missing on device.
  Future<String?> resolveVacancyFile(String? relative) async {
    if (relative == null || relative.trim().isEmpty) return null;
    final full = isAbsolute(relative)
        ? relative
        : join(await vacancyInspectionFileBaseDir(), relative);
    return File(full).existsSync() ? full : null;
  }

  Future<String> _newVacancyFilePath(String inspectionId, String name) async {
    final dir =
        Directory(join(await vacancyInspectionFileBaseDir(), inspectionId));
    if (!await dir.exists()) await dir.create(recursive: true);
    return join(inspectionId, name);
  }

  /// Copies a picked photo into the inspection folder. Returns the
  /// RELATIVE path to store in the answer row.
  Future<String> storeVacancyPhoto({
    required String inspectionId,
    required int itemId,
    required int loopingId,
    required int slot,
    required String sourcePath,
  }) async {
    final dot = sourcePath.lastIndexOf('.');
    final ext = (dot > sourcePath.lastIndexOf('/') && dot >= 0)
        ? sourcePath.substring(dot)
        : '.jpg';
    final rel = await _newVacancyFilePath(
      inspectionId,
      'item_${itemId}_l${loopingId}_s${slot}_'
      '${DateTime.now().millisecondsSinceEpoch}$ext',
    );
    await File(sourcePath)
        .copy(join(await vacancyInspectionFileBaseDir(), rel));
    return rel;
  }

  /// Saves the inspector signature PNG. Returns the RELATIVE path.
  Future<String> storeVacancySignature({
    required String inspectionId,
    required Uint8List bytes,
  }) async {
    final rel = await _newVacancyFilePath(
      inspectionId,
      'inspector_sign_${DateTime.now().millisecondsSinceEpoch}.png',
    );
    await File(join(await vacancyInspectionFileBaseDir(), rel))
        .writeAsBytes(bytes);
    return rel;
  }

  Future<void> deleteVacancyFile(String? relative) async {
    final full = await resolveVacancyFile(relative);
    if (full == null) return;
    try {
      await File(full).delete();
    } catch (e) {
      debugPrint('⚠️ Delete vacancy file error: $e');
    }
  }

  // =====================================================================
  // ---------- ShortTermRental ----------
  // =====================================================================

  // ---------- ShortTermRental: permits ----------

  Future<void> saveShortTermRentalPermits(List<ShortTermRentalPermitModel> list) =>
      _replaceAll(tableShortTermRentalPermit, list.map((e) => e.toDb()).toList());

  Future<List<ShortTermRentalPermitModel>> getShortTermRentalPermits() async {
    final db = await database;
    final rows = await db.query(
      tableShortTermRentalPermit,
      where: "IFNULL(isDelete, 0) = 0 AND IFNULL(deleted_at, '') = ''",
      orderBy: 'id DESC',
    );
    return rows.map(ShortTermRentalPermitModel.fromDb).toList();
  }

  Future<ShortTermRentalPermitModel?> getShortTermRentalPermitById(int id) async {
    final db = await database;
    final rows = await db.query(tableShortTermRentalPermit,
        where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isNotEmpty ? ShortTermRentalPermitModel.fromDb(rows.first) : null;
  }

  // ---------- ShortTermRental: checklist (sections + items) ----------

  /// Sections and items in one transaction, so the checklist is never
  /// half-updated.
  Future<void> saveShortTermRentalChecklist(
    List<ShortTermRentalSectionModel> sections,
    List<ShortTermRentalItemModel> items,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(tableShortTermRentalSection);
      await txn.delete(tableShortTermRentalItem);
      final batch = txn.batch();
      for (var i = 0; i < sections.length; i++) {
        batch.insert(tableShortTermRentalSection, sections[i].toDb(sortOrder: i),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (var i = 0; i < items.length; i++) {
        batch.insert(tableShortTermRentalItem, items[i].toDb(sortOrder: i),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }

  /// Active sections in API order, each with its active items.
  /// Sections without items are left out.
  Future<List<ShortTermRentalSectionModel>> getShortTermRentalChecklist() async {
    final db = await database;
    final sRows = await db.query(
      tableShortTermRentalSection,
      where: "IFNULL(status, 1) = 1 AND IFNULL(deleted_at, '') = ''",
      orderBy: 'sort_order ASC, id ASC',
    );
    final iRows = await db.query(
      tableShortTermRentalItem,
      where: 'IFNULL(status, 1) = 1',
      orderBy: 'sort_order ASC, id ASC',
    );
    final bySection = <int, List<ShortTermRentalItemModel>>{};
    for (final r in iRows) {
      final item = ShortTermRentalItemModel.fromDb(r);
      bySection.putIfAbsent(item.sectionId, () => []).add(item);
    }
    return sRows
        .map(ShortTermRentalSectionModel.fromDb)
        .where((s) => (bySection[s.id] ?? const []).isNotEmpty)
        .map((s) => s.withItems(bySection[s.id]!))
        .toList();
  }

  /// section_id → number of active items (for progress bars).
  Future<Map<int, int>> getShortTermRentalItemCountsBySection() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT section_id, COUNT(*) AS c FROM $tableShortTermRentalItem
      WHERE IFNULL(status, 1) = 1
      GROUP BY section_id
    ''');
    return {
      for (final r in rows)
        (r['section_id'] as num?)?.toInt() ?? 0: (r['c'] as num?)?.toInt() ?? 0,
    };
  }

  // ---------- ShortTermRental: inspections ----------

  /// Insert or update the Establishment columns only (server id, section
  /// copies and Final Submit values are saved by their own methods).
  Future<void> saveShortTermRentalInspection(ShortTermRentalInspectionModel i) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final values = {...i.toEstablishmentMap(), 'updated_at': now};
    final n = await db.update(tableShortTermRentalInspection, values,
        where: 'inspection_id = ?', whereArgs: [i.inspectionId]);
    if (n == 0) {
      await db.insert(tableShortTermRentalInspection, {
        ...values,
        'section_loops_json':
            ShortTermRentalInspectionModel.encodeLoops(i.sectionLoops),
        'created_at': now,
      });
    }
  }

  Future<void> _updateShortTermRentalInspection(
      String inspectionId, Map<String, Object?> values) async {
    final db = await database;
    await db.update(
      tableShortTermRentalInspection,
      {...values, 'updated_at': DateTime.now().toIso8601String()},
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
    );
  }

  Future<void> updateShortTermRentalInspectionStep(String inspectionId, int step) =>
      _updateShortTermRentalInspection(inspectionId, {'current_step': step});

  Future<void> setShortTermRentalServerInspectionId(
          String inspectionId, int serverId) =>
      _updateShortTermRentalInspection(
          inspectionId, {'server_inspection_id': serverId});

  Future<void> saveShortTermRentalSectionLoops(
          String inspectionId, Map<int, int> loops) =>
      _updateShortTermRentalInspection(inspectionId,
          {'section_loops_json': ShortTermRentalInspectionModel.encodeLoops(loops)});

  Future<void> saveShortTermRentalInspector(
          String inspectionId, int? inspectorId, String name) =>
      _updateShortTermRentalInspection(
          inspectionId, {'inspector_id': inspectorId, 'inspector': name});

  Future<void> saveShortTermRentalFinalSubmit(
    String inspectionId, {
    required String oneOrMoreViolations,
    required String? inspectorSignPath,
    required String signDate,
  }) =>
      _updateShortTermRentalInspection(inspectionId, {
        'one_or_more_violations': oneOrMoreViolations,
        'inspector_sign_path': inspectorSignPath,
        'sign_date': signDate,
      });

  Future<ShortTermRentalInspectionModel?> getShortTermRentalInspectionById(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableShortTermRentalInspection,
        where: 'inspection_id = ?', whereArgs: [inspectionId], limit: 1);
    return rows.isNotEmpty ? ShortTermRentalInspectionModel.fromMap(rows.first) : null;
  }

  Future<List<ShortTermRentalInspectionModel>> getIncompleteShortTermRentalInspections(
      int userId) async {
    final db = await database;
    final rows = await db.query(
      tableShortTermRentalInspection,
      where: 'user_id = ? AND status = ?',
      whereArgs: [userId, ShortTermRentalInspectionModel.statusIncomplete],
      orderBy: 'updated_at DESC',
    );
    return rows.map(ShortTermRentalInspectionModel.fromMap).toList();
  }

  /// inspection_id → number of items answered YES / NO.
  Future<Map<String, int>> getShortTermRentalAnsweredCounts(int userId) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT a.inspection_id AS id, COUNT(*) AS c
      FROM $tableShortTermRentalAnswer a
      INNER JOIN $tableShortTermRentalInspection i
        ON i.inspection_id = a.inspection_id
      WHERE i.user_id = ? AND IFNULL(a.status, '') != ''
      GROUP BY a.inspection_id
    ''', [userId]);
    return {
      for (final r in rows) r['id'].toString(): (r['c'] as num?)?.toInt() ?? 0,
    };
  }

  /// Deletes a ShortTermRental inspection, its answers and its photo / signature
  /// files.
  Future<void> deleteShortTermRentalInspection(String inspectionId) async {
    final db = await database;
    await db.transaction((txn) async {
      for (final t in [tableShortTermRentalAnswer, tableShortTermRentalInspection]) {
        await txn.delete(t,
            where: 'inspection_id = ?', whereArgs: [inspectionId]);
      }
    });
    try {
      final dir =
          Directory(join(await shortTermRentalInspectionFileBaseDir(), inspectionId));
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (e) {
      debugPrint('⚠️ Delete shortTermRental inspection files error: $e');
    }
  }

  // ---------- ShortTermRental: answers ----------

  /// Empty answers (no YES/NO, no comment, no photos) delete their row.
  Future<void> saveShortTermRentalAnswers(List<ShortTermRentalAnswerModel> answers) async {
    if (answers.isEmpty) return;
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      for (final a in answers) {
        if (a.isEmpty) {
          await txn.delete(
            tableShortTermRentalAnswer,
            where: 'inspection_id = ? AND looping_id = ? AND item_id = ?',
            whereArgs: [a.inspectionId, a.loopingId, a.itemId],
          );
        } else {
          await txn.insert(tableShortTermRentalAnswer, {...a.toDb(), 'updated_at': now},
              conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
    });
  }

  Future<List<ShortTermRentalAnswerModel>> getShortTermRentalAnswers(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableShortTermRentalAnswer,
        where: 'inspection_id = ?', whereArgs: [inspectionId]);
    return rows.map(ShortTermRentalAnswerModel.fromDb).toList();
  }

  /// Answers of one section copy (when that copy is removed).
  Future<void> deleteShortTermRentalAnswersForLoop(
      String inspectionId, int sectionId, int loopingId) async {
    final db = await database;
    await db.delete(tableShortTermRentalAnswer,
        where: 'inspection_id = ? AND section_id = ? AND looping_id = ?',
        whereArgs: [inspectionId, sectionId, loopingId]);
  }

  /// Marks answers as sent to /short-term-rental/inspection-item (not sent again on
  /// a retry).
  Future<void> markShortTermRentalAnswersUploaded(
      String inspectionId, List<ShortTermRentalAnswerModel> answers) async {
    if (answers.isEmpty) return;
    final db = await database;
    await db.transaction((txn) async {
      for (final a in answers) {
        await txn.update(
          tableShortTermRentalAnswer,
          {'uploaded': 1},
          where: 'inspection_id = ? AND looping_id = ? AND item_id = ?',
          whereArgs: [inspectionId, a.loopingId, a.itemId],
        );
      }
    });
  }

  // ---------- ShortTermRental: schedules ----------

  Future<void> saveShortTermRentalInspectionSchedules(
          List<ShortTermRentalInspectionScheduleModel> list) =>
      _replaceAll(tableShortTermRentalInspectionSchedules,
          list.map((e) => e.toDb()).toList());

  /// ShortTermRental schedules joined with their permit, ordered by date.
  Future<List<ShortTermRentalInspectionScheduleModel>> getShortTermRentalInspectionSchedules({
    int? inspectorId,
  }) async {
    final db = await database;
    final where = <String>[
      "IFNULL(s.deleted_at, '') = '' AND IFNULL(s.status, 1) != 0",
    ];
    final args = <Object?>[];
    if (inspectorId != null) {
      where.add('s.inspector_id = ?');
      args.add(inspectorId);
    }
    final rows = await db.rawQuery('''
      SELECT
        s.*,
        p.permit_number  AS p_permit_number,
        p.rental_address AS p_rental_address,
        p.owner_name     AS p_owner_name
      FROM $tableShortTermRentalInspectionSchedules s
      LEFT JOIN $tableShortTermRentalPermit p ON p.id = s.permit_id
      WHERE ${where.join(' AND ')}
      ORDER BY
        CASE WHEN IFNULL(s.schedule_date, '') = '' THEN 1 ELSE 0 END ASC,
        s.schedule_date ASC,
        s.id ASC
    ''', args);
    return rows.map(ShortTermRentalInspectionScheduleModel.fromDb).toList();
  }

  /// The schedule of [permitId] closest to [inspectionDate] (yyyy-MM-dd);
  /// null when the permit has no schedule.
  Future<int?> getShortTermRentalScheduleIdForPermit(
      int? permitId, String inspectionDate) async {
    if (permitId == null || permitId <= 0) return null;
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT id FROM $tableShortTermRentalInspectionSchedules
      WHERE permit_id = ?
        AND IFNULL(deleted_at, '') = ''
        AND IFNULL(status, 1) != 0
      ORDER BY
        ABS(julianday(IFNULL(NULLIF(schedule_date, ''), '9999-12-31'))
            - julianday(?)) ASC,
        id DESC
      LIMIT 1
    ''', [permitId, inspectionDate]);
    if (rows.isEmpty) return null;
    final v = rows.first['id'];
    return v is int ? v : int.tryParse('${v ?? ''}');
  }

  // ---------- ShortTermRental: files (photos + signature) ----------
  // The tables keep paths RELATIVE to shortTermRentalInspectionFileBaseDir().

  /// Relative path → absolute path; null when empty or missing on device.
  Future<String?> resolveShortTermRentalFile(String? relative) async {
    if (relative == null || relative.trim().isEmpty) return null;
    final full = isAbsolute(relative)
        ? relative
        : join(await shortTermRentalInspectionFileBaseDir(), relative);
    return File(full).existsSync() ? full : null;
  }

  Future<String> _newShortTermRentalFilePath(String inspectionId, String name) async {
    final dir =
        Directory(join(await shortTermRentalInspectionFileBaseDir(), inspectionId));
    if (!await dir.exists()) await dir.create(recursive: true);
    return join(inspectionId, name);
  }

  /// Copies a picked photo into the inspection folder. Returns the
  /// RELATIVE path to store in the answer row.
  Future<String> storeShortTermRentalPhoto({
    required String inspectionId,
    required int itemId,
    required int loopingId,
    required int slot,
    required String sourcePath,
  }) async {
    final dot = sourcePath.lastIndexOf('.');
    final ext = (dot > sourcePath.lastIndexOf('/') && dot >= 0)
        ? sourcePath.substring(dot)
        : '.jpg';
    final rel = await _newShortTermRentalFilePath(
      inspectionId,
      'item_${itemId}_l${loopingId}_s${slot}_'
      '${DateTime.now().millisecondsSinceEpoch}$ext',
    );
    await File(sourcePath)
        .copy(join(await shortTermRentalInspectionFileBaseDir(), rel));
    return rel;
  }

  /// Saves the inspector signature PNG. Returns the RELATIVE path.
  Future<String> storeShortTermRentalSignature({
    required String inspectionId,
    required Uint8List bytes,
  }) async {
    final rel = await _newShortTermRentalFilePath(
      inspectionId,
      'inspector_sign_${DateTime.now().millisecondsSinceEpoch}.png',
    );
    await File(join(await shortTermRentalInspectionFileBaseDir(), rel))
        .writeAsBytes(bytes);
    return rel;
  }

  Future<void> deleteShortTermRentalFile(String? relative) async {
    final full = await resolveShortTermRentalFile(relative);
    if (full == null) return;
    try {
      await File(full).delete();
    } catch (e) {
      debugPrint('⚠️ Delete shortTermRental file error: $e');
    }
  }

  // =====================================================================
  // ---------- Rooming ----------
  // =====================================================================

  // =====================================================================
  // ---------- Rooming: permits ----------
  // =====================================================================

  Future<void> saveRoomingPermits(List<RoomingPermitModel> list) =>
      _replaceAll(tableRoomingPermit, list.map((e) => e.toDb()).toList());

  Future<List<RoomingPermitModel>> getRoomingPermits() async {
    final db = await database;
    final rows = await db.query(
      tableRoomingPermit,
      where: "IFNULL(isDelete, 0) = 0 AND IFNULL(deleted_at, '') = ''",
      orderBy: 'id DESC',
    );
    return rows.map(RoomingPermitModel.fromDb).toList();
  }

  Future<RoomingPermitModel?> getRoomingPermitById(int id) async {
    final db = await database;
    final rows = await db.query(tableRoomingPermit,
        where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isNotEmpty ? RoomingPermitModel.fromDb(rows.first) : null;
  }

  // =====================================================================
  // Checklist (sections + items)
  // =====================================================================

  /// Sections and items in one transaction, so the checklist is never
  /// half-updated.
  Future<void> saveRoomingChecklist(
    List<RoomingSectionModel> sections,
    List<RoomingItemModel> items,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(tableRoomingSection);
      await txn.delete(tableRoomingItem);
      final batch = txn.batch();
      for (var i = 0; i < sections.length; i++) {
        batch.insert(tableRoomingSection, sections[i].toDb(sortOrder: i),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (var i = 0; i < items.length; i++) {
        batch.insert(tableRoomingItem, items[i].toDb(sortOrder: i),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }

  /// Active sections in API order, each with its active items.
  /// Sections without items are left out.
  Future<List<RoomingSectionModel>> getRoomingChecklist() async {
    final db = await database;
    final sRows = await db.query(
      tableRoomingSection,
      where: "IFNULL(status, 1) = 1 AND IFNULL(deleted_at, '') = ''",
      orderBy: 'sort_order ASC, id ASC',
    );
    final iRows = await db.query(
      tableRoomingItem,
      where: 'IFNULL(status, 1) = 1',
      orderBy: 'sort_order ASC, id ASC',
    );
    final bySection = <int, List<RoomingItemModel>>{};
    for (final r in iRows) {
      final item = RoomingItemModel.fromDb(r);
      bySection.putIfAbsent(item.sectionId, () => []).add(item);
    }
    return sRows
        .map(RoomingSectionModel.fromDb)
        .where((s) => (bySection[s.id] ?? const []).isNotEmpty)
        .map((s) => s.withItems(bySection[s.id]!))
        .toList();
  }

  /// section_id → number of active items (for progress bars).
  Future<Map<int, int>> getRoomingItemCountsBySection() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT section_id, COUNT(*) AS c FROM $tableRoomingItem
      WHERE IFNULL(status, 1) = 1
      GROUP BY section_id
    ''');
    return {
      for (final r in rows)
        (r['section_id'] as num?)?.toInt() ?? 0: (r['c'] as num?)?.toInt() ?? 0,
    };
  }

  // =====================================================================
  // Inspections
  // =====================================================================

  /// Insert or update the Establishment columns only (server id, section
  /// copies and Final Submit values are saved by their own methods).
  Future<void> saveRoomingInspection(RoomingInspectionModel i) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final values = {...i.toEstablishmentMap(), 'updated_at': now};
    final n = await db.update(tableRoomingInspection, values,
        where: 'inspection_id = ?', whereArgs: [i.inspectionId]);
    if (n == 0) {
      await db.insert(tableRoomingInspection, {
        ...values,
        'section_loops_json':
            RoomingInspectionModel.encodeLoops(i.sectionLoops),
        'created_at': now,
      });
    }
  }

  Future<void> _updateRoomingInspection(
      String inspectionId, Map<String, Object?> values) async {
    final db = await database;
    await db.update(
      tableRoomingInspection,
      {...values, 'updated_at': DateTime.now().toIso8601String()},
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
    );
  }

  Future<void> updateRoomingInspectionStep(String inspectionId, int step) =>
      _updateRoomingInspection(inspectionId, {'current_step': step});

  Future<void> setRoomingServerInspectionId(
          String inspectionId, int serverId) =>
      _updateRoomingInspection(
          inspectionId, {'server_inspection_id': serverId});

  Future<void> saveRoomingSectionLoops(
          String inspectionId, Map<int, int> loops) =>
      _updateRoomingInspection(inspectionId,
          {'section_loops_json': RoomingInspectionModel.encodeLoops(loops)});

  Future<void> saveRoomingInspector(
          String inspectionId, int? inspectorId, String name) =>
      _updateRoomingInspection(
          inspectionId, {'inspector_id': inspectorId, 'inspector': name});

  Future<void> saveRoomingFinalSubmit(
    String inspectionId, {
    required String oneOrMoreViolations,
    required String? inspectorSignPath,
    required String signDate,
    required String receiverName,
    required String? receiverSignPath,
  }) =>
      _updateRoomingInspection(inspectionId, {
        'one_or_more_violations': oneOrMoreViolations,
        'inspector_sign_path': inspectorSignPath,
        'sign_date': signDate,
        'receiver_name': receiverName,
        'receiver_sign_path': receiverSignPath,
      });

  Future<RoomingInspectionModel?> getRoomingInspectionById(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableRoomingInspection,
        where: 'inspection_id = ?', whereArgs: [inspectionId], limit: 1);
    return rows.isNotEmpty ? RoomingInspectionModel.fromMap(rows.first) : null;
  }

  Future<List<RoomingInspectionModel>> getIncompleteRoomingInspections(
      int userId) async {
    final db = await database;
    final rows = await db.query(
      tableRoomingInspection,
      where: 'user_id = ? AND status = ?',
      whereArgs: [userId, RoomingInspectionModel.statusIncomplete],
      orderBy: 'updated_at DESC',
    );
    return rows.map(RoomingInspectionModel.fromMap).toList();
  }

  /// inspection_id → number of items answered YES / NO.
  Future<Map<String, int>> getRoomingAnsweredCounts(int userId) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT a.inspection_id AS id, COUNT(*) AS c
      FROM $tableRoomingAnswer a
      INNER JOIN $tableRoomingInspection i
        ON i.inspection_id = a.inspection_id
      WHERE i.user_id = ? AND IFNULL(a.status, '') != ''
      GROUP BY a.inspection_id
    ''', [userId]);
    return {
      for (final r in rows) r['id'].toString(): (r['c'] as num?)?.toInt() ?? 0,
    };
  }

  /// Deletes a Rooming inspection, its answers and its photo / signature
  /// files.
  Future<void> deleteRoomingInspection(String inspectionId) async {
    final db = await database;
    await db.transaction((txn) async {
      for (final t in [tableRoomingAnswer, tableRoomingInspection]) {
        await txn.delete(t,
            where: 'inspection_id = ?', whereArgs: [inspectionId]);
      }
    });
    try {
      final dir =
          Directory(join(await roomingInspectionFileBaseDir(), inspectionId));
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (e) {
      debugPrint('⚠️ Delete rooming inspection files error: $e');
    }
  }

  // =====================================================================
  // Answers
  // =====================================================================

  /// Empty answers (no YES/NO, no comment, no photos) delete their row.
  Future<void> saveRoomingAnswers(List<RoomingAnswerModel> answers) async {
    if (answers.isEmpty) return;
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      for (final a in answers) {
        if (a.isEmpty) {
          await txn.delete(
            tableRoomingAnswer,
            where: 'inspection_id = ? AND looping_id = ? AND item_id = ?',
            whereArgs: [a.inspectionId, a.loopingId, a.itemId],
          );
        } else {
          await txn.insert(tableRoomingAnswer, {...a.toDb(), 'updated_at': now},
              conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
    });
  }

  Future<List<RoomingAnswerModel>> getRoomingAnswers(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableRoomingAnswer,
        where: 'inspection_id = ?', whereArgs: [inspectionId]);
    return rows.map(RoomingAnswerModel.fromDb).toList();
  }

  /// Answers of one section copy (when that copy is removed).
  Future<void> deleteRoomingAnswersForLoop(
      String inspectionId, int sectionId, int loopingId) async {
    final db = await database;
    await db.delete(tableRoomingAnswer,
        where: 'inspection_id = ? AND section_id = ? AND looping_id = ?',
        whereArgs: [inspectionId, sectionId, loopingId]);
  }

  /// Marks answers as sent to /rooming/inspection-item (not sent again on
  /// a retry).
  Future<void> markRoomingAnswersUploaded(
      String inspectionId, List<RoomingAnswerModel> answers) async {
    if (answers.isEmpty) return;
    final db = await database;
    await db.transaction((txn) async {
      for (final a in answers) {
        await txn.update(
          tableRoomingAnswer,
          {'uploaded': 1},
          where: 'inspection_id = ? AND looping_id = ? AND item_id = ?',
          whereArgs: [inspectionId, a.loopingId, a.itemId],
        );
      }
    });
  }

  // =====================================================================
  // Schedules
  // =====================================================================

  Future<void> saveRoomingInspectionSchedules(
          List<RoomingInspectionScheduleModel> list) =>
      _replaceAll(tableRoomingInspectionSchedules, list.map((e) => e.toDb()).toList());

  /// Rooming schedules joined with their permit, ordered by date.
  Future<List<RoomingInspectionScheduleModel>> getRoomingInspectionSchedules({
    int? inspectorId,
  }) async {
    final db = await database;
    final where = <String>[
      "IFNULL(s.deleted_at, '') = '' AND IFNULL(s.status, 1) != 0",
    ];
    final args = <Object?>[];
    if (inspectorId != null) {
      where.add('s.inspector_id = ?');
      args.add(inspectorId);
    }
    final rows = await db.rawQuery('''
      SELECT
        s.*,
        p.permit_number      AS p_permit_number,
        p.establishment_name AS p_establishment_name,
        p.business_address   AS p_business_address,
        p.owner_name         AS p_owner_name
      FROM $tableRoomingInspectionSchedules s
      LEFT JOIN $tableRoomingPermit p ON p.id = s.permit_id
      WHERE ${where.join(' AND ')}
      ORDER BY
        CASE WHEN IFNULL(s.schedule_date, '') = '' THEN 1 ELSE 0 END ASC,
        s.schedule_date ASC,
        s.id ASC
    ''', args);
    return rows.map(RoomingInspectionScheduleModel.fromDb).toList();
  }

  /// The schedule of [permitId] closest to [inspectionDate] (yyyy-MM-dd);
  /// null when the permit has no schedule.
  Future<int?> getRoomingScheduleIdForPermit(
      int? permitId, String inspectionDate) async {
    if (permitId == null || permitId <= 0) return null;
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT id FROM $tableRoomingInspectionSchedules
      WHERE permit_id = ?
        AND IFNULL(deleted_at, '') = ''
        AND IFNULL(status, 1) != 0
      ORDER BY
        ABS(julianday(IFNULL(NULLIF(schedule_date, ''), '9999-12-31'))
            - julianday(?)) ASC,
        id DESC
      LIMIT 1
    ''', [permitId, inspectionDate]);
    if (rows.isEmpty) return null;
    final v = rows.first['id'];
    return v is int ? v : int.tryParse('${v ?? ''}');
  }

  // =====================================================================
  // Files (photos + signatures) – paths RELATIVE to the base dir
  // =====================================================================

  /// Relative path → absolute path; null when empty or missing on device.
  Future<String?> resolveRoomingFile(String? relative) async {
    if (relative == null || relative.trim().isEmpty) return null;
    final full = isAbsolute(relative)
        ? relative
        : join(await roomingInspectionFileBaseDir(), relative);
    return File(full).existsSync() ? full : null;
  }

  Future<String> _newRoomingFilePath(String inspectionId, String name) async {
    final dir =
        Directory(join(await roomingInspectionFileBaseDir(), inspectionId));
    if (!await dir.exists()) await dir.create(recursive: true);
    return join(inspectionId, name);
  }

  /// Copies a picked photo into the inspection folder. Returns the
  /// RELATIVE path to store in the answer row.
  Future<String> storeRoomingPhoto({
    required String inspectionId,
    required int itemId,
    required int loopingId,
    required int slot,
    required String sourcePath,
  }) async {
    final dot = sourcePath.lastIndexOf('.');
    final ext = (dot > sourcePath.lastIndexOf('/') && dot >= 0)
        ? sourcePath.substring(dot)
        : '.jpg';
    final rel = await _newRoomingFilePath(
      inspectionId,
      'item_${itemId}_l${loopingId}_s${slot}_'
      '${DateTime.now().millisecondsSinceEpoch}$ext',
    );
    await File(sourcePath)
        .copy(join(await roomingInspectionFileBaseDir(), rel));
    return rel;
  }

  /// Saves a signature PNG ([who] = 'inspector' / 'receiver').
  /// Returns the RELATIVE path.
  Future<String> storeRoomingSignature({
    required String inspectionId,
    required String who,
    required Uint8List bytes,
  }) async {
    final rel = await _newRoomingFilePath(
      inspectionId,
      '${who}_sign_${DateTime.now().millisecondsSinceEpoch}.png',
    );
    await File(join(await roomingInspectionFileBaseDir(), rel))
        .writeAsBytes(bytes);
    return rel;
  }

  Future<void> deleteRoomingFile(String? relative) async {
    final full = await resolveRoomingFile(relative);
    if (full == null) return;
    try {
      await File(full).delete();
    } catch (e) {
      debugPrint('⚠️ Delete rooming file error: $e');
    }
  }

  // =====================================================================
  // ---------- Tanning ----------
  // =====================================================================

  // ---------- Tanning: permits ----------

  Future<void> saveTanningPermits(List<TanningPermitModel> list) =>
      _replaceAll(tableTanningPermit, list.map((e) => e.toDb()).toList());

  /// Not-deleted Tanning permits, sorted by establishment name.
  Future<List<TanningPermitModel>> getTanningPermits() async {
    final db = await database;
    final rows = await db.query(
      tableTanningPermit,
      where: "IFNULL(isDelete, 0) = 0 AND IFNULL(deleted_at, '') = ''",
      orderBy: 'establishment_name COLLATE NOCASE ASC, id DESC',
    );
    return rows.map(TanningPermitModel.fromDb).toList();
  }

  Future<TanningPermitModel?> getTanningPermitById(int id) async {
    final db = await database;
    final rows = await db.query(tableTanningPermit,
        where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isNotEmpty ? TanningPermitModel.fromDb(rows.first) : null;
  }

  // ---------- Tanning: items (no sections) ----------

  /// Replaces the items, keeping the API order.
  Future<void> saveTanningItems(List<TanningItemModel> items) => _replaceAll(
        tableTanningItem,
        [for (var i = 0; i < items.length; i++) items[i].toDb(sortOrder: i)],
      );

  static const String _tanningItemActive =
      "LOWER(IFNULL(status, 'active')) IN ('active', '1', '') "
      "AND IFNULL(deleted_at, '') = ''";

  /// Active items in API order.
  Future<List<TanningItemModel>> getTanningItems() async {
    final db = await database;
    final rows = await db.query(
      tableTanningItem,
      where: _tanningItemActive,
      orderBy: 'sort_order ASC, id ASC',
    );
    return rows.map(TanningItemModel.fromDb).toList();
  }

  Future<int> getTanningItemCount() async {
    final db = await database;
    final r = await db.rawQuery(
        'SELECT COUNT(*) AS c FROM $tableTanningItem WHERE $_tanningItemActive');
    return Sqflite.firstIntValue(r) ?? 0;
  }

  // ---------- Tanning: inspections ----------

  /// Insert or update the Establishment columns only (server id and the
  /// Final Submit values are saved by their own methods).
  Future<void> saveTanningInspection(TanningInspectionModel i) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final values = {...i.toEstablishmentMap(), 'updated_at': now};
    final n = await db.update(tableTanningInspection, values,
        where: 'inspection_id = ?', whereArgs: [i.inspectionId]);
    if (n == 0) {
      await db.insert(tableTanningInspection, {...values, 'created_at': now});
    }
  }

  Future<void> _updateTanningInspection(
      String inspectionId, Map<String, Object?> values) async {
    final db = await database;
    await db.update(
      tableTanningInspection,
      {...values, 'updated_at': DateTime.now().toIso8601String()},
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
    );
  }

  Future<void> updateTanningInspectionStep(String inspectionId, int step) =>
      _updateTanningInspection(inspectionId, {'current_step': step});

  /// Id returned by POST /tanning/inspection, so a retry after a failed
  /// items call does not create the inspection twice.
  Future<void> setTanningServerInspectionId(
          String inspectionId, int serverId) =>
      _updateTanningInspection(
          inspectionId, {'server_inspection_id': serverId});

  Future<void> saveTanningInspector(
          String inspectionId, int? inspectorId, String name) =>
      _updateTanningInspection(
          inspectionId, {'inspector_id': inspectorId, 'inspector': name});

  /// Final Submit tab: reinspection date, date and the two signatures.
  Future<void> saveTanningFinalSubmit(
    String inspectionId, {
    required String reinspectionDate,
    required String signDate,
    required String? inspectorSignPath,
    required String? personInChargeSignPath,
  }) =>
      _updateTanningInspection(inspectionId, {
        'reinspection_date': reinspectionDate,
        'sign_date': signDate,
        'inspector_sign_path': inspectorSignPath,
        'pic_sign_path': personInChargeSignPath,
      });

  Future<TanningInspectionModel?> getTanningInspectionById(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableTanningInspection,
        where: 'inspection_id = ?', whereArgs: [inspectionId], limit: 1);
    return rows.isNotEmpty ? TanningInspectionModel.fromMap(rows.first) : null;
  }

  Future<List<TanningInspectionModel>> getIncompleteTanningInspections(
      int userId) async {
    final db = await database;
    final rows = await db.query(
      tableTanningInspection,
      where: 'user_id = ? AND status = ?',
      whereArgs: [userId, TanningInspectionModel.statusIncomplete],
      orderBy: 'updated_at DESC',
    );
    return rows.map(TanningInspectionModel.fromMap).toList();
  }

  /// inspection_id → number of items answered ✓ / ✗.
  Future<Map<String, int>> getTanningAnsweredCounts(int userId) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT a.inspection_id AS id, COUNT(*) AS c
      FROM $tableTanningAnswer a
      INNER JOIN $tableTanningInspection i
        ON i.inspection_id = a.inspection_id
      WHERE i.user_id = ? AND IFNULL(a.status, '') != ''
      GROUP BY a.inspection_id
    ''', [userId]);
    return {
      for (final r in rows) r['id'].toString(): (r['c'] as num?)?.toInt() ?? 0,
    };
  }

  /// Deletes a Tanning inspection, its answers and its photo / signature
  /// files.
  Future<void> deleteTanningInspection(String inspectionId) async {
    final db = await database;
    await db.transaction((txn) async {
      for (final t in [tableTanningAnswer, tableTanningInspection]) {
        await txn.delete(t,
            where: 'inspection_id = ?', whereArgs: [inspectionId]);
      }
    });
    try {
      final dir =
          Directory(join(await tanningInspectionFileBaseDir(), inspectionId));
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (e) {
      debugPrint('⚠️ Delete tanning inspection files error: $e');
    }
  }

  // ---------- Tanning: answers ----------

  /// Empty answers (no ✓/✗, no comment, no photos) delete their row.
  Future<void> saveTanningAnswers(List<TanningAnswerModel> answers) async {
    if (answers.isEmpty) return;
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      for (final a in answers) {
        if (a.isEmpty) {
          await txn.delete(
            tableTanningAnswer,
            where: 'inspection_id = ? AND item_id = ?',
            whereArgs: [a.inspectionId, a.itemId],
          );
        } else {
          await txn.insert(tableTanningAnswer, {...a.toDb(), 'updated_at': now},
              conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
    });
  }

  Future<List<TanningAnswerModel>> getTanningAnswers(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableTanningAnswer,
        where: 'inspection_id = ?', whereArgs: [inspectionId]);
    return rows.map(TanningAnswerModel.fromDb).toList();
  }

  /// Marks answers as sent to /tanning/inspection-details (not sent again
  /// on a retry).
  Future<void> markTanningAnswersUploaded(
      String inspectionId, List<TanningAnswerModel> answers) async {
    if (answers.isEmpty) return;
    final db = await database;
    await db.transaction((txn) async {
      for (final a in answers) {
        await txn.update(
          tableTanningAnswer,
          {'uploaded': 1},
          where: 'inspection_id = ? AND item_id = ?',
          whereArgs: [inspectionId, a.itemId],
        );
      }
    });
  }

  // ---------- Tanning: schedules ----------

  Future<void> saveTanningInspectionSchedules(
          List<TanningInspectionScheduleModel> list) =>
      _replaceAll(tableTanningInspectionSchedules,
          list.map((e) => e.toDb()).toList());

  /// Tanning schedules joined with their permit, ordered by date.
  Future<List<TanningInspectionScheduleModel>> getTanningInspectionSchedules({
    int? inspectorId,
  }) async {
    final db = await database;
    final where = <String>[
      "IFNULL(s.deleted_at, '') = '' AND IFNULL(s.status, 1) != 0",
    ];
    final args = <Object?>[];
    if (inspectorId != null) {
      where.add('s.inspector_id = ?');
      args.add(inspectorId);
    }
    final rows = await db.rawQuery('''
      SELECT
        s.*,
        p.permit_number      AS p_permit_number,
        p.establishment_name AS p_establishment_name,
        p.owner_name         AS p_owner_name
      FROM $tableTanningInspectionSchedules s
      LEFT JOIN $tableTanningPermit p ON p.id = s.permit_id
      WHERE ${where.join(' AND ')}
      ORDER BY
        CASE WHEN IFNULL(s.schedule_date, '') = '' THEN 1 ELSE 0 END ASC,
        s.schedule_date ASC,
        s.id ASC
    ''', args);
    return rows.map(TanningInspectionScheduleModel.fromDb).toList();
  }

  /// The schedule of [permitId] closest to [inspectionDate] (yyyy-MM-dd);
  /// null when the permit has no schedule.
  Future<int?> getTanningScheduleIdForPermit(
      int? permitId, String inspectionDate) async {
    if (permitId == null || permitId <= 0) return null;
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT id FROM $tableTanningInspectionSchedules
      WHERE permit_id = ?
        AND IFNULL(deleted_at, '') = ''
        AND IFNULL(status, 1) != 0
      ORDER BY
        ABS(julianday(IFNULL(NULLIF(schedule_date, ''), '9999-12-31'))
            - julianday(?)) ASC,
        id DESC
      LIMIT 1
    ''', [permitId, inspectionDate]);
    if (rows.isEmpty) return null;
    final v = rows.first['id'];
    return v is int ? v : int.tryParse('${v ?? ''}');
  }

  // ---------- Tanning: files (photos + signatures) ----------
  // The tables keep paths RELATIVE to tanningInspectionFileBaseDir().

  Future<String> _newTanningFilePath(String inspectionId, String name) async {
    final dir =
        Directory(join(await tanningInspectionFileBaseDir(), inspectionId));
    if (!await dir.exists()) await dir.create(recursive: true);
    return join(inspectionId, name);
  }

  /// Copies a picked photo into the inspection folder. Returns the
  /// RELATIVE path to store in the answer row.
  Future<String> storeTanningPhoto({
    required String inspectionId,
    required int itemId,
    required int slot,
    required String sourcePath,
  }) async {
    final dot = sourcePath.lastIndexOf('.');
    final ext = (dot > sourcePath.lastIndexOf('/') && dot >= 0)
        ? sourcePath.substring(dot)
        : '.jpg';
    final rel = await _newTanningFilePath(
      inspectionId,
      'item_${itemId}_s${slot}_${DateTime.now().millisecondsSinceEpoch}$ext',
    );
    await File(sourcePath)
        .copy(join(await tanningInspectionFileBaseDir(), rel));
    return rel;
  }

  /// Saves a signature PNG ([who] = 'inspector' / 'pic').
  /// Returns the RELATIVE path.
  Future<String> storeTanningSignature({
    required String inspectionId,
    required Uint8List bytes,
    String who = 'inspector',
  }) async {
    final rel = await _newTanningFilePath(
      inspectionId,
      '${who}_sign_${DateTime.now().millisecondsSinceEpoch}.png',
    );
    await File(join(await tanningInspectionFileBaseDir(), rel))
        .writeAsBytes(bytes);
    return rel;
  }

  Future<void> deleteTanningFile(String? relative) async {
    if (relative == null || relative.trim().isEmpty) return;
    final full = isAbsolute(relative)
        ? relative
        : join(await tanningInspectionFileBaseDir(), relative);
    try {
      final f = File(full);
      if (await f.exists()) await f.delete();
    } catch (e) {
      debugPrint('⚠️ Delete tanning file error: $e');
    }
  }

  // =====================================================================
  // ---------- Ice Rink ----------
  // =====================================================================

  // ---------- Ice Rink: permits ----------

  Future<void> saveIceRinkPermits(List<IceRinkPermitModel> list) =>
      _replaceAll(tableIceRinkPermit, list.map((e) => e.toDb()).toList());

  /// Not-deleted Ice Rink permits, sorted by rink name.
  Future<List<IceRinkPermitModel>> getIceRinkPermits() async {
    final db = await database;
    final rows = await db.query(
      tableIceRinkPermit,
      where: "IFNULL(isDelete, 0) = 0 AND IFNULL(deleted_at, '') = ''",
      orderBy: 'name_of_rink COLLATE NOCASE ASC, id DESC',
    );
    return rows.map(IceRinkPermitModel.fromDb).toList();
  }

  Future<IceRinkPermitModel?> getIceRinkPermitById(int id) async {
    final db = await database;
    final rows = await db.query(tableIceRinkPermit,
        where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isNotEmpty ? IceRinkPermitModel.fromDb(rows.first) : null;
  }

  // ---------- Ice Rink: checklist (sections + items) ----------

  /// Sections and items in one transaction, so the checklist is never
  /// half-updated. The API order is kept.
  Future<void> saveIceRinkChecklist(
    List<IceRinkSectionModel> sections,
    List<IceRinkItemModel> items,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(tableIceRinkSection);
      await txn.delete(tableIceRinkItem);
      final batch = txn.batch();
      for (var i = 0; i < sections.length; i++) {
        batch.insert(tableIceRinkSection, sections[i].toDb(sortOrder: i),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (var i = 0; i < items.length; i++) {
        batch.insert(tableIceRinkItem, items[i].toDb(sortOrder: i),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }

  /// Active sections in API order, each with its active items.
  /// Sections without items are left out; items whose section is unknown
  /// are put in a last "Other" section so none is lost.
  Future<List<IceRinkSectionModel>> getIceRinkChecklist() async {
    final db = await database;
    final sRows =
        await db.query(tableIceRinkSection, orderBy: 'sort_order ASC, id ASC');
    final iRows =
        await db.query(tableIceRinkItem, orderBy: 'sort_order ASC, id ASC');
    final sections = sRows
        .map(IceRinkSectionModel.fromDb)
        .where((s) => s.isActive)
        .toList();
    final known = {for (final s in sections) s.id};
    final bySection = <int, List<IceRinkItemModel>>{};
    final orphans = <IceRinkItemModel>[];
    for (final r in iRows) {
      final item = IceRinkItemModel.fromDb(r);
      if (!item.isActive) continue;
      if (known.contains(item.sectionId)) {
        bySection.putIfAbsent(item.sectionId, () => []).add(item);
      } else {
        orphans.add(item);
      }
    }
    return [
      for (final s in sections)
        if ((bySection[s.id] ?? const []).isNotEmpty)
          s.withItems(bySection[s.id]!),
      if (orphans.isNotEmpty)
        IceRinkSectionModel(id: 0, name: 'Other', items: orphans),
    ];
  }

  Future<int> getIceRinkItemCount() async =>
      (await getIceRinkChecklist()).fold<int>(0, (n, s) => n + s.items.length);

  // ---------- Ice Rink: inspections ----------

  /// Insert or update the Establishment columns only (server id, air
  /// samples and Final Submit values are saved by their own methods).
  Future<void> saveIceRinkInspection(IceRinkInspectionModel i) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final values = {...i.toEstablishmentMap(), 'updated_at': now};
    final n = await db.update(tableIceRinkInspection, values,
        where: 'inspection_id = ?', whereArgs: [i.inspectionId]);
    if (n == 0) {
      await db.insert(tableIceRinkInspection, {...values, 'created_at': now});
    }
  }

  Future<void> _updateIceRinkInspection(
      String inspectionId, Map<String, Object?> values) async {
    final db = await database;
    await db.update(
      tableIceRinkInspection,
      {...values, 'updated_at': DateTime.now().toIso8601String()},
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
    );
  }

  Future<void> updateIceRinkInspectionStep(String inspectionId, int step) =>
      _updateIceRinkInspection(inspectionId, {'current_step': step});

  /// Id returned by POST /ice-rink/inspection, so a retry after a failed
  /// items call does not create the inspection twice.
  Future<void> setIceRinkServerInspectionId(
          String inspectionId, int serverId) =>
      _updateIceRinkInspection(
          inspectionId, {'server_inspection_id': serverId});

  Future<void> saveIceRinkInspector(
          String inspectionId, int? inspectorId, String name) =>
      _updateIceRinkInspection(
          inspectionId, {'inspector_id': inspectorId, 'inspector': name});

  /// Air Test tab: the six samples as JSON.
  Future<void> saveIceRinkAirSamples(String inspectionId, String json) =>
      _updateIceRinkInspection(inspectionId, {'air_samples_json': json});

  /// Final Submit tab.
  Future<void> saveIceRinkFinalSubmit(
    String inspectionId, {
    required String reinspectionDate,
    int? purposeId,
    required String finalComment,
    required String? inspectorSignPath,
    required String inspectorSignDate,
    required String personInChargeName,
    required String? personInChargeSignPath,
    required String personInChargeSignDate,
  }) =>
      _updateIceRinkInspection(inspectionId, {
        'reinspection_date': reinspectionDate,
        if (purposeId != null) 'purpose_id': purposeId,
        'final_comment': finalComment,
        'inspector_sign_path': inspectorSignPath,
        'inspector_sign_date': inspectorSignDate,
        'pic_name': personInChargeName,
        'pic_sign_path': personInChargeSignPath,
        'pic_sign_date': personInChargeSignDate,
      });

  Future<IceRinkInspectionModel?> getIceRinkInspectionById(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableIceRinkInspection,
        where: 'inspection_id = ?', whereArgs: [inspectionId], limit: 1);
    return rows.isNotEmpty ? IceRinkInspectionModel.fromMap(rows.first) : null;
  }

  Future<List<IceRinkInspectionModel>> getIncompleteIceRinkInspections(
      int userId) async {
    final db = await database;
    final rows = await db.query(
      tableIceRinkInspection,
      where: 'user_id = ? AND status = ?',
      whereArgs: [userId, IceRinkInspectionModel.statusIncomplete],
      orderBy: 'updated_at DESC',
    );
    return rows.map(IceRinkInspectionModel.fromMap).toList();
  }

  /// inspection_id → number of answered items (Yes / No or typed text).
  Future<Map<String, int>> getIceRinkAnsweredCounts(int userId) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT a.inspection_id AS id, COUNT(*) AS c
      FROM $tableIceRinkAnswer a
      INNER JOIN $tableIceRinkInspection i
        ON i.inspection_id = a.inspection_id
      WHERE i.user_id = ? AND TRIM(IFNULL(a.status, '')) != ''
      GROUP BY a.inspection_id
    ''', [userId]);
    return {
      for (final r in rows) r['id'].toString(): (r['c'] as num?)?.toInt() ?? 0,
    };
  }

  /// Deletes an Ice Rink inspection, its answers and its photo / signature
  /// files.
  Future<void> deleteIceRinkInspection(String inspectionId) async {
    final db = await database;
    await db.transaction((txn) async {
      for (final t in [tableIceRinkAnswer, tableIceRinkInspection]) {
        await txn.delete(t,
            where: 'inspection_id = ?', whereArgs: [inspectionId]);
      }
    });
    try {
      final dir =
          Directory(join(await iceRinkInspectionFileBaseDir(), inspectionId));
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (e) {
      debugPrint('⚠️ Delete ice rink inspection files error: $e');
    }
  }

  // ---------- Ice Rink: answers ----------

  /// Empty answers (no status / text, no comment, no photos) delete their
  /// row.
  Future<void> saveIceRinkAnswers(List<IceRinkAnswerModel> answers) async {
    if (answers.isEmpty) return;
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      for (final a in answers) {
        if (a.isEmpty) {
          await txn.delete(
            tableIceRinkAnswer,
            where: 'inspection_id = ? AND item_id = ?',
            whereArgs: [a.inspectionId, a.itemId],
          );
        } else {
          await txn.insert(tableIceRinkAnswer, {...a.toDb(), 'updated_at': now},
              conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
    });
  }

  Future<List<IceRinkAnswerModel>> getIceRinkAnswers(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableIceRinkAnswer,
        where: 'inspection_id = ?', whereArgs: [inspectionId]);
    return rows.map(IceRinkAnswerModel.fromDb).toList();
  }

  /// Marks answers as sent to /ice-rink/inspection-item (not sent again on
  /// a retry).
  Future<void> markIceRinkAnswersUploaded(
      String inspectionId, List<IceRinkAnswerModel> answers) async {
    if (answers.isEmpty) return;
    final db = await database;
    await db.transaction((txn) async {
      for (final a in answers) {
        await txn.update(
          tableIceRinkAnswer,
          {'uploaded': 1},
          where: 'inspection_id = ? AND item_id = ?',
          whereArgs: [inspectionId, a.itemId],
        );
      }
    });
  }

  // ---------- Ice Rink: files (photos + signatures) ----------
  // The tables keep paths RELATIVE to iceRinkInspectionFileBaseDir().

  Future<String> _newIceRinkFilePath(String inspectionId, String name) async {
    final dir =
        Directory(join(await iceRinkInspectionFileBaseDir(), inspectionId));
    if (!await dir.exists()) await dir.create(recursive: true);
    return join(inspectionId, name);
  }

  /// Copies a picked photo into the inspection folder. Returns the
  /// RELATIVE path to store in the answer row.
  Future<String> storeIceRinkPhoto({
    required String inspectionId,
    required int itemId,
    required int slot,
    required String sourcePath,
  }) async {
    final dot = sourcePath.lastIndexOf('.');
    final ext = (dot > sourcePath.lastIndexOf('/') && dot >= 0)
        ? sourcePath.substring(dot)
        : '.jpg';
    final rel = await _newIceRinkFilePath(
      inspectionId,
      'item_${itemId}_s${slot}_${DateTime.now().millisecondsSinceEpoch}$ext',
    );
    await File(sourcePath)
        .copy(join(await iceRinkInspectionFileBaseDir(), rel));
    return rel;
  }

  /// Saves a signature PNG ([who] = 'inspector' / 'pic').
  /// Returns the RELATIVE path.
  Future<String> storeIceRinkSignature({
    required String inspectionId,
    required Uint8List bytes,
    String who = 'inspector',
  }) async {
    final rel = await _newIceRinkFilePath(
      inspectionId,
      '${who}_sign_${DateTime.now().millisecondsSinceEpoch}.png',
    );
    await File(join(await iceRinkInspectionFileBaseDir(), rel))
        .writeAsBytes(bytes);
    return rel;
  }

  Future<void> deleteIceRinkFile(String? relative) async {
    if (relative == null || relative.trim().isEmpty) return;
    final full = isAbsolute(relative)
        ? relative
        : join(await iceRinkInspectionFileBaseDir(), relative);
    try {
      final f = File(full);
      if (await f.exists()) await f.delete();
    } catch (e) {
      debugPrint('⚠️ Delete ice rink file error: $e');
    }
  }

  // =====================================================================
  // ---------- Housing ----------
  // =====================================================================

  // ---------- Housing: permits ----------

  Future<void> saveHousingPermits(List<HousingPermitModel> list) =>
      _replaceAll(tableHousingPermit, list.map((e) => e.toDb()).toList());

  /// Active Housing jobs, newest schedule date first (no date last).
  Future<List<HousingPermitModel>> getHousingPermits() async {
    final db = await database;
    final rows = await db.query(
      tableHousingPermit,
      where: "IFNULL(isDelete, 0) = 0 AND IFNULL(deleted_at, '') = '' "
          "AND IFNULL(status, '1') != '0'",
      orderBy: "CASE WHEN IFNULL(schedule_date, '') = '' THEN 1 ELSE 0 END, "
          'schedule_date DESC, id DESC',
    );
    return rows.map(HousingPermitModel.fromDb).toList();
  }

  Future<HousingPermitModel?> getHousingPermitById(int id) async {
    final db = await database;
    final rows = await db.query(tableHousingPermit,
        where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isNotEmpty ? HousingPermitModel.fromDb(rows.first) : null;
  }

  // ---------- Housing: checklist (sections + items) ----------

  /// Sections and items in one transaction, so the checklist is never
  /// half-updated.
  Future<void> saveHousingChecklist(
    List<HousingSectionModel> sections,
    List<HousingItemModel> items,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(tableHousingSection);
      await txn.delete(tableHousingItem);
      final batch = txn.batch();
      for (var i = 0; i < sections.length; i++) {
        batch.insert(tableHousingSection, sections[i].toDb(sortOrder: i),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (var i = 0; i < items.length; i++) {
        batch.insert(tableHousingItem, items[i].toDb(sortOrder: i),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }

  /// Active sections in API order, each with its active items.
  /// Sections without items are left out.
  Future<List<HousingSectionModel>> getHousingChecklist() async {
    final db = await database;
    final sRows = await db.query(
      tableHousingSection,
      where: "IFNULL(status, 1) = 1 AND IFNULL(deleted_at, '') = ''",
      orderBy: 'sort_order ASC, id ASC',
    );
    final iRows = await db.query(
      tableHousingItem,
      where: 'IFNULL(status, 1) = 1',
      orderBy: 'sort_order ASC, id ASC',
    );
    final bySection = <int, List<HousingItemModel>>{};
    for (final r in iRows) {
      final item = HousingItemModel.fromDb(r);
      bySection.putIfAbsent(item.sectionId, () => []).add(item);
    }
    return sRows
        .map(HousingSectionModel.fromDb)
        .where((s) => (bySection[s.id] ?? const []).isNotEmpty)
        .map((s) => s.withItems(bySection[s.id]!))
        .toList();
  }

  /// section_id → number of active items (for progress bars).
  Future<Map<int, int>> getHousingItemCountsBySection() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT section_id, COUNT(*) AS c FROM $tableHousingItem
      WHERE IFNULL(status, 1) = 1
      GROUP BY section_id
    ''');
    return {
      for (final r in rows)
        (r['section_id'] as num?)?.toInt() ?? 0: (r['c'] as num?)?.toInt() ?? 0,
    };
  }

  // ---------- Housing: inspections ----------

  /// Insert or update the Establishment columns only (server id, section
  /// copies and Final Submit values are saved by their own methods).
  Future<void> saveHousingInspection(HousingInspectionModel i) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final values = {...i.toEstablishmentMap(), 'updated_at': now};
    final n = await db.update(tableHousingInspection, values,
        where: 'inspection_id = ?', whereArgs: [i.inspectionId]);
    if (n == 0) {
      await db.insert(tableHousingInspection, {
        ...values,
        'section_loops_json':
            HousingInspectionModel.encodeLoops(i.sectionLoops),
        'created_at': now,
      });
    }
  }

  Future<void> _updateHousingInspection(
      String inspectionId, Map<String, Object?> values) async {
    final db = await database;
    await db.update(
      tableHousingInspection,
      {...values, 'updated_at': DateTime.now().toIso8601String()},
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
    );
  }

  Future<void> updateHousingInspectionStep(String inspectionId, int step) =>
      _updateHousingInspection(inspectionId, {'current_step': step});

  Future<void> setHousingServerInspectionId(
          String inspectionId, int serverId) =>
      _updateHousingInspection(
          inspectionId, {'server_inspection_id': serverId});

  Future<void> saveHousingSectionLoops(
          String inspectionId, Map<int, int> loops) =>
      _updateHousingInspection(inspectionId,
          {'section_loops_json': HousingInspectionModel.encodeLoops(loops)});

  Future<void> saveHousingInspector(
          String inspectionId, int? inspectorId, String name) =>
      _updateHousingInspection(
          inspectionId, {'inspector_id': inspectorId, 'inspector': name});

  Future<void> saveHousingFinalSubmit(
    String inspectionId, {
    required String oneOrMoreViolations,
    required String? inspectorSignPath,
    required String signDate,
    required String personInchargeName,
    required String? personInchargeSignPath,
    required String personInchargeSignDate,
  }) =>
      _updateHousingInspection(inspectionId, {
        'one_or_more_violations': oneOrMoreViolations,
        'inspector_sign_path': inspectorSignPath,
        'sign_date': signDate,
        'person_incharge_name': personInchargeName,
        'person_incharge_sign_path': personInchargeSignPath,
        'person_incharge_sign_date': personInchargeSignDate,
      });

  Future<HousingInspectionModel?> getHousingInspectionById(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableHousingInspection,
        where: 'inspection_id = ?', whereArgs: [inspectionId], limit: 1);
    return rows.isNotEmpty ? HousingInspectionModel.fromMap(rows.first) : null;
  }

  Future<List<HousingInspectionModel>> getIncompleteHousingInspections(
      int userId) async {
    final db = await database;
    final rows = await db.query(
      tableHousingInspection,
      where: 'user_id = ? AND status = ?',
      whereArgs: [userId, HousingInspectionModel.statusIncomplete],
      orderBy: 'updated_at DESC',
    );
    return rows.map(HousingInspectionModel.fromMap).toList();
  }

  /// inspection_id → number of items answered YES / NO.
  Future<Map<String, int>> getHousingAnsweredCounts(int userId) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT a.inspection_id AS id, COUNT(*) AS c
      FROM $tableHousingAnswer a
      INNER JOIN $tableHousingInspection i
        ON i.inspection_id = a.inspection_id
      WHERE i.user_id = ? AND IFNULL(a.status, '') != ''
      GROUP BY a.inspection_id
    ''', [userId]);
    return {
      for (final r in rows) r['id'].toString(): (r['c'] as num?)?.toInt() ?? 0,
    };
  }

  /// Deletes a Housing inspection, its answers and its photo / signature
  /// files.
  Future<void> deleteHousingInspection(String inspectionId) async {
    final db = await database;
    await db.transaction((txn) async {
      for (final t in [tableHousingAnswer, tableHousingInspection]) {
        await txn.delete(t,
            where: 'inspection_id = ?', whereArgs: [inspectionId]);
      }
    });
    try {
      final dir =
          Directory(join(await housingInspectionFileBaseDir(), inspectionId));
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (e) {
      debugPrint('⚠️ Delete housing inspection files error: $e');
    }
  }

  // ---------- Housing: answers ----------

  /// Empty answers (no YES/NO, no comment, no photos) delete their row.
  Future<void> saveHousingAnswers(List<HousingAnswerModel> answers) async {
    if (answers.isEmpty) return;
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      for (final a in answers) {
        if (a.isEmpty) {
          await txn.delete(
            tableHousingAnswer,
            where: 'inspection_id = ? AND looping_id = ? AND item_id = ?',
            whereArgs: [a.inspectionId, a.loopingId, a.itemId],
          );
        } else {
          await txn.insert(tableHousingAnswer, {...a.toDb(), 'updated_at': now},
              conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
    });
  }

  Future<List<HousingAnswerModel>> getHousingAnswers(
      String inspectionId) async {
    final db = await database;
    final rows = await db.query(tableHousingAnswer,
        where: 'inspection_id = ?', whereArgs: [inspectionId]);
    return rows.map(HousingAnswerModel.fromDb).toList();
  }

  /// Answers of one section copy (when that copy is removed).
  Future<void> deleteHousingAnswersForLoop(
      String inspectionId, int sectionId, int loopingId) async {
    final db = await database;
    await db.delete(tableHousingAnswer,
        where: 'inspection_id = ? AND section_id = ? AND looping_id = ?',
        whereArgs: [inspectionId, sectionId, loopingId]);
  }

  /// Marks answers as sent to /housing/inspection-item (not sent again on
  /// a retry).
  Future<void> markHousingAnswersUploaded(
      String inspectionId, List<HousingAnswerModel> answers) async {
    if (answers.isEmpty) return;
    final db = await database;
    await db.transaction((txn) async {
      for (final a in answers) {
        await txn.update(
          tableHousingAnswer,
          {'uploaded': 1},
          where: 'inspection_id = ? AND looping_id = ? AND item_id = ?',
          whereArgs: [inspectionId, a.loopingId, a.itemId],
        );
      }
    });
  }

  // ---------- Housing: schedules ----------

  Future<void> saveHousingInspectionSchedules(
          List<HousingInspectionScheduleModel> list) =>
      _replaceAll(tableHousingInspectionSchedules,
          list.map((e) => e.toDb()).toList());

  /// Housing schedules joined with their permit, ordered by date.
  Future<List<HousingInspectionScheduleModel>> getHousingInspectionSchedules({
    int? inspectorId,
  }) async {
    final db = await database;
    final where = <String>[
      "IFNULL(s.deleted_at, '') = '' AND IFNULL(s.status, 1) != 0",
    ];
    final args = <Object?>[];
    if (inspectorId != null) {
      where.add('s.inspector_id = ?');
      args.add(inspectorId);
    }
    final rows = await db.rawQuery('''
      SELECT
        s.*,
        p.permit_number  AS p_permit_number,
        p.rental_address AS p_rental_address,
        p.owner_name     AS p_owner_name
      FROM $tableHousingInspectionSchedules s
      LEFT JOIN $tableHousingPermit p ON p.id = s.permit_id
      WHERE ${where.join(' AND ')}
      ORDER BY
        CASE WHEN IFNULL(s.schedule_date, '') = '' THEN 1 ELSE 0 END ASC,
        s.schedule_date ASC,
        s.id ASC
    ''', args);
    return rows.map(HousingInspectionScheduleModel.fromDb).toList();
  }

  /// The schedule of [permitId] closest to [inspectionDate] (yyyy-MM-dd);
  /// null when the permit has no schedule.
  Future<int?> getHousingScheduleIdForPermit(
      int? permitId, String inspectionDate) async {
    if (permitId == null || permitId <= 0) return null;
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT id FROM $tableHousingInspectionSchedules
      WHERE permit_id = ?
        AND IFNULL(deleted_at, '') = ''
        AND IFNULL(status, 1) != 0
      ORDER BY
        ABS(julianday(IFNULL(NULLIF(schedule_date, ''), '9999-12-31'))
            - julianday(?)) ASC,
        id DESC
      LIMIT 1
    ''', [permitId, inspectionDate]);
    if (rows.isEmpty) return null;
    final v = rows.first['id'];
    return v is int ? v : int.tryParse('${v ?? ''}');
  }

  // ---------- Housing: files (photos + signature) ----------
  // The tables keep paths RELATIVE to housingInspectionFileBaseDir().

  /// Relative path → absolute path; null when empty or missing on device.
  Future<String?> resolveHousingFile(String? relative) async {
    if (relative == null || relative.trim().isEmpty) return null;
    final full = isAbsolute(relative)
        ? relative
        : join(await housingInspectionFileBaseDir(), relative);
    return File(full).existsSync() ? full : null;
  }

  Future<String> _newHousingFilePath(String inspectionId, String name) async {
    final dir =
        Directory(join(await housingInspectionFileBaseDir(), inspectionId));
    if (!await dir.exists()) await dir.create(recursive: true);
    return join(inspectionId, name);
  }

  /// Copies a picked photo into the inspection folder. Returns the
  /// RELATIVE path to store in the answer row.
  Future<String> storeHousingPhoto({
    required String inspectionId,
    required int itemId,
    required int loopingId,
    required int slot,
    required String sourcePath,
  }) async {
    final dot = sourcePath.lastIndexOf('.');
    final ext = (dot > sourcePath.lastIndexOf('/') && dot >= 0)
        ? sourcePath.substring(dot)
        : '.jpg';
    final rel = await _newHousingFilePath(
      inspectionId,
      'item_${itemId}_l${loopingId}_s${slot}_'
      '${DateTime.now().millisecondsSinceEpoch}$ext',
    );
    await File(sourcePath)
        .copy(join(await housingInspectionFileBaseDir(), rel));
    return rel;
  }

  /// Saves a signature PNG (inspector by default, or [prefix]
  /// 'person_incharge_sign'). Returns the RELATIVE path.
  Future<String> storeHousingSignature({
    required String inspectionId,
    required Uint8List bytes,
    String prefix = 'inspector_sign',
  }) async {
    final rel = await _newHousingFilePath(
      inspectionId,
      '${prefix}_${DateTime.now().millisecondsSinceEpoch}.png',
    );
    await File(join(await housingInspectionFileBaseDir(), rel))
        .writeAsBytes(bytes);
    return rel;
  }

  Future<void> deleteHousingFile(String? relative) async {
    final full = await resolveHousingFile(relative);
    if (full == null) return;
    try {
      await File(full).delete();
    } catch (e) {
      debugPrint('⚠️ Delete housing file error: $e');
    }
  }

  // ---------- Logout ----------
  /// Inspections are NOT cleared, so a user's incomplete inspections
  /// are still there after they log in again (they're filtered by user_id).
  /// Schedules are cleared because they belong to the logged-in account.
  Future<void> clearSession() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(tableAuth);
      await txn.delete(tableUser);
      await txn.delete(tableMobileFoodPermit);
      await txn.delete(tableMobileFoodSchedule);
      await txn.delete(tableFoodPermit);
      await txn.delete(tableFoodInspectionSchedules);
      await txn.delete(tableTempFoodPermit);
      await txn.delete(tableTempFoodInspectionSchedules);
      await txn.delete(tableTobaccoPermit);
      await txn.delete(tableTobaccoInspectionSchedules);
      await txn.delete(tablePoolPermit);
      await txn.delete(tablePoolInspectionSchedules);
      await CampDB.clearSessionTables(txn);
      await txn.delete(tableBodyArtPermit);
      await txn.delete(tableBodyArtBuildingPermit);
      await txn.delete(tableBodyArtBuildingInspectionSchedules);
      await txn.delete(tableHotelPermit);
      await txn.delete(tableHotelInspectionSchedules);
      await txn.delete(tableVacancyPermit);
      await txn.delete(tableVacancyInspectionSchedules);
      await txn.delete(tableHousingPermit);
      await txn.delete(tableHousingInspectionSchedules);
      await RodentDB.clearSessionTables(txn);
      await txn.delete(tableRoomingPermit);
      await txn.delete(tableRoomingInspectionSchedules);
      await txn.delete(tableShortTermRentalPermit);
      await txn.delete(tableShortTermRentalInspectionSchedules);
      await txn.delete(tableTanningPermit);
      await txn.delete(tableTanningInspectionSchedules);
      await txn.delete(tableIceRinkPermit);
    });
  }
}
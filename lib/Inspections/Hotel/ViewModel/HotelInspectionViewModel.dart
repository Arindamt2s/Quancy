import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import 'package:quincy/API/BodyArtApiClient.dart';
import 'package:quincy/API/HotelLocalRepository.dart';
import 'package:quincy/API/HotelRepository.dart';
import 'package:quincy/HTTPS/apiConstants.dart';
import 'package:quincy/Inspections/Hotel/Model/HotelModels.dart';
import 'package:quincy/PDF/HotelReportPdf.dart';

/// Result of [HotelInspectionViewModel.submit].
class HotelSubmitOutcome {
  final bool success;
  final String message;
  const HotelSubmitOutcome(this.success, this.message);
}

/// The whole Hotel inspection form:
/// Establishment → Inspection Items (per room) → Final Submit → Email.
///
/// Every change is saved on the device, so an unfinished inspection can be
/// resumed from "Incomplete inspections".
///
/// Sections (see [HotelChecklist]):
/// * parent_id == null (LIVING ROOM, EXTERIOR, GENERAL, COMMON AREAS AND
///   EXITS) are filled once; their answers use looping_id [generalLoopingId].
/// * Sections under "Room" (BATHROOM, KITCHEN, SLEEPING ROOM) are filled
///   once per room the inspector adds. Each room has a looping_id
///   (1, 2, 3 …) and the room number typed before "Add Room"; both are sent
///   with every item to /hotel/inspection-item.
class HotelInspectionViewModel extends ChangeNotifier {
  HotelInspectionViewModel({
    HotelLocalRepository? local,
    HotelSectionRepository? sectionRepo,
    HotelItemRepository? itemRepo,
    HotelInspectionSubmitRepository? submitRepo,
    HotelItemSubmitRepository? itemSubmitRepo,
  })  : _local = local ?? HotelLocalRepository(),
        _sectionRepo = sectionRepo ?? HotelSectionRepository(),
        _itemRepo = itemRepo ?? HotelItemRepository(),
        _submitRepo = submitRepo ?? HotelInspectionSubmitRepository(),
        _itemSubmitRepo = itemSubmitRepo ?? HotelItemSubmitRepository();

  final HotelLocalRepository _local;
  final HotelSectionRepository _sectionRepo;
  final HotelItemRepository _itemRepo;
  final HotelInspectionSubmitRepository _submitRepo;
  final HotelItemSubmitRepository _itemSubmitRepo;

  /// looping_id of the sections filled once (not per room). Also the value
  /// sent to /hotel/inspection-item for them, with room_no ''.
  static const generalLoopingId = 0;

  static const violationsYes = 'Yes';
  static const violationsNo = 'No';

  /// true → print full base64 in the debug payload log.
  static const _logFullBase64 = false;

  // ---------------- State ----------------

  bool isLoading = true;
  bool isSaving = false;
  bool isSubmitting = false;
  bool completed = false;

  String? inspectionId;
  int? userId;
  int? permitId;
  int? scheduleId;
  HotelPermitModel? permit;

  // Establishment (read-only from the permit, except floors / date / referrals)
  String establishmentName = '';
  String permitNumber = '';
  String address = '';
  String floors = '';
  String numberOfRooms = '';
  String propertyOwner = '';
  String ownerAddress = '';
  String phone = '';
  DateTime? inspectionDate;

  /// INSPECTION REFERRALS: key (API field) → checkbox + text.
  final Map<String, HotelReferralValue> referrals = {
    for (final r in HotelReferral.all) r.key: HotelReferralValue(),
  };

  // Inspection Items
  List<HotelSectionModel> sections = [];
  List<HotelItemModel> items = [];
  HotelChecklist checklist = HotelChecklist.empty;

  /// Rooms added with "Add Room" (none at the start, like the web form).
  List<HotelRoomModel> rooms = [];

  /// "<looping_id>:<item_id>" → answer
  final Map<String, HotelAnswerModel> answers = {};
  final Map<String, Timer> _timers = {};

  // Final Submit
  String? violations; // 'Yes' / 'No'
  String inspectorName = '';
  String? inspectorSignPath;
  DateTime? inspectorSignDate;
  String representativeName = '';
  String? representativeSignPath;
  DateTime? representativeSignDate;

  int maxReachedStep = 0;

  int? _serverInspectionId;
  bool _itemsSubmitted = false;
  bool _disposed = false;

  bool get lockPermitFields => permitId != null;
  bool get fromSchedule => scheduleId != null;

  // ---------------- Load ----------------

  /// * New from a permit:   pass [permit] or [permitId]
  /// * New from a schedule: pass [schedule]
  /// * Resume:              pass [inspectionId]
  Future<void> load({
    required int? userId,
    String defaultInspectorName = '',
    HotelPermitModel? permit,
    int? permitId,
    HotelScheduleModel? schedule,
    String? inspectionId,
  }) async {
    this.userId = userId;
    try {
      if (inspectionId != null) {
        final saved = await _local.getInspection(inspectionId);
        if (saved != null) {
          _applySaved(saved);
          _serverInspectionId = await _local.getServerInspectionId(inspectionId);
          rooms = await _local.loadRooms(inspectionId);
        }
      } else {
        var p = permit;
        final pid = permitId ?? schedule?.permitId;
        if (p == null && pid != null) p = await _local.permitById(pid);
        if (p != null) _applyPermit(p);
        if (schedule != null) _applySchedule(schedule, hasPermit: p != null);
        inspectionDate ??= _today();
        if (inspectorName.trim().isEmpty) inspectorName = defaultInspectorName;
      }
    } catch (e) {
      debugPrint('❌ Load Hotel inspection error: $e');
    }

    await _loadChecklist();

    if (this.inspectionId != null) {
      try {
        final saved = await _local.loadAnswers(this.inspectionId!);
        for (final a in saved.values) {
          for (var i = 0; i < a.photos.length; i++) {
            if (!HotelLocalRepository.fileExists(a.photos[i])) a.photos[i] = null;
          }
        }
        answers
          ..clear()
          ..addAll(saved);
      } catch (e) {
        debugPrint('❌ Load Hotel answers error: $e');
      }
    }

    isLoading = false;
    _notify();
  }

  Future<void> _loadChecklist() async {
    try {
      sections = await _local.loadSections();
      items = await _local.loadItems();
      // Download when nothing is saved, or when the saved items were stored
      // before hotel_regulation_section_id was read (no section on any item).
      final needsDownload =
          items.isEmpty || items.every((i) => i.sectionId == null);
      if (!needsDownload) return;

      final token = await BodyArtApiClient.accessToken();
      if (token == null) return;
      final s = await _sectionRepo.fetch(token: token);
      if (s.isSuccess && (s.data?.isNotEmpty ?? false)) {
        await _local.saveSections(s.data!);
        sections = s.data!.where((x) => x.isActive).toList();
      }
      final r = await _itemRepo.fetch(token: token);
      if (r.isSuccess && (r.data?.isNotEmpty ?? false)) {
        await _local.saveItems(r.data!);
        items = r.data!.where((i) => i.isActive).toList();
      }
    } catch (e) {
      debugPrint('❌ Load Hotel checklist error: $e');
    } finally {
      checklist = HotelChecklist(sections, items);
    }
  }

  void _applyPermit(HotelPermitModel p) {
    permit = p;
    permitId = p.id;
    establishmentName = p.establishmentName ?? '';
    permitNumber = p.permitNumber ?? '';
    address = p.fullAddress;
    floors = p.floors ?? '';
    numberOfRooms = p.rooms ?? '';
    propertyOwner = p.propertyOwner ?? '';
    ownerAddress = p.ownerAddress ?? p.fullAddress;
    phone = p.phone ?? '';
  }

  void _applySchedule(HotelScheduleModel s, {required bool hasPermit}) {
    scheduleId = s.id;
    if (!hasPermit) {
      permitId = s.permitId;
      establishmentName = s.establishmentName ?? '';
      permitNumber = s.permitNumber ?? '';
      address = s.address ?? '';
    }
    inspectionDate = parseDate(s.scheduleDate) ?? inspectionDate;
    if ((s.inspectorName ?? '').isNotEmpty) inspectorName = s.inspectorName!;
  }

  void _applySaved(HotelInspectionModel s) {
    inspectionId = s.inspectionId;
    permitId = s.permitId;
    scheduleId = s.scheduleId;
    establishmentName = s.establishmentName;
    permitNumber = s.permitNumber;
    address = s.address;
    floors = s.floors;
    numberOfRooms = s.rooms;
    propertyOwner = s.propertyOwner;
    ownerAddress = s.ownerAddress;
    phone = s.phone;
    inspectionDate = DateTime.tryParse(s.inspectionDate ?? '');
    referrals
      ..clear()
      ..addAll(HotelReferralValue.decodeAll(s.referralsJson));
    for (final r in HotelReferral.all) {
      referrals.putIfAbsent(r.key, () => HotelReferralValue());
    }
    violations = s.violations;
    inspectorName = s.inspectorName;
    representativeName = s.representativeName;
    inspectorSignPath =
        HotelLocalRepository.fileExists(s.inspectorSignPath) ? s.inspectorSignPath : null;
    representativeSignPath = HotelLocalRepository.fileExists(s.representativeSignPath)
        ? s.representativeSignPath
        : null;
    inspectorSignDate = DateTime.tryParse(s.inspectorSignDate ?? '');
    representativeSignDate = DateTime.tryParse(s.representativeSignDate ?? '');
    maxReachedStep = s.currentStep;
  }

  // ---------------- Establishment ----------------

  void setInspectionDate(DateTime d) {
    inspectionDate = d;
    _notify();
    _autoSave();
  }

  void setFloors(String v) {
    if (floors == v) return;
    floors = v;
    _debounce('floors', _autoSave);
  }

  void setReferralChecked(String key, bool checked) {
    final r = referrals[key];
    if (r == null) return;
    r.checked = checked;
    _notify();
    _autoSave();
  }

  void setReferralText(String key, String text) {
    final r = referrals[key];
    if (r == null || r.text == text) return;
    r.text = text;
    // Typing in a referral box ticks it (like the web form).
    if (text.trim().isNotEmpty && !r.checked) {
      r.checked = true;
      _notify();
    }
    _debounce('ref_$key', _autoSave);
  }

  List<String> missingEstablishment() => [
        if (inspectionDate == null) 'Date of Inspection',
        if (floors.trim().isNotEmpty && int.tryParse(floors.trim()) == null)
          'Number of Floors (numbers only)',
      ];

  // ---------------- Save ----------------

  HotelInspectionModel? _snapshot([int? step]) {
    final id = inspectionId;
    final uid = userId;
    if (id == null || uid == null) return null;
    final s = step == null || step < maxReachedStep ? maxReachedStep : step;
    return HotelInspectionModel(
      inspectionId: id,
      userId: uid,
      permitId: permitId,
      scheduleId: scheduleId,
      establishmentName: establishmentName,
      permitNumber: permitNumber,
      address: address,
      floors: floors.trim(),
      rooms: numberOfRooms,
      propertyOwner: propertyOwner,
      ownerAddress: ownerAddress,
      phone: phone,
      inspectionDate: inspectionDate == null ? null : dbDate(inspectionDate!),
      referralsJson: HotelReferralValue.encodeAll(referrals),
      violations: violations,
      inspectorName: inspectorName.trim(),
      inspectorSignPath: inspectorSignPath,
      inspectorSignDate: inspectorSignDate == null ? null : dbDate(inspectorSignDate!),
      representativeName: representativeName.trim(),
      representativeSignPath: representativeSignPath,
      representativeSignDate:
          representativeSignDate == null ? null : dbDate(representativeSignDate!),
      currentStep: s,
    );
  }

  /// Creates the inspection row (and its rooms) the first time,
  /// updates it afterwards.
  Future<bool> saveInspection({int? step}) async {
    if (completed) return true;
    if (userId == null) return false;
    final isNew = inspectionId == null;
    inspectionId ??= HotelInspectionModel.generateId(userId!);
    final data = _snapshot(step);
    if (data == null) return false;

    isSaving = true;
    _notify();
    try {
      await _local.saveInspection(data);
      if (isNew) await _local.saveRooms(inspectionId!, rooms);
      if (data.currentStep > maxReachedStep) maxReachedStep = data.currentStep;
      return true;
    } catch (e) {
      debugPrint('❌ Save Hotel inspection error: $e');
      return false;
    } finally {
      isSaving = false;
      _notify();
    }
  }

  void _autoSave() {
    if (inspectionId != null && !completed) saveInspection();
  }

  void _debounce(String key, void Function() action) {
    _timers[key]?.cancel();
    _timers[key] = Timer(const Duration(milliseconds: 600), action);
  }

  Future<void> markStep(int step) async {
    final id = inspectionId;
    if (id == null || completed || step <= maxReachedStep) return;
    maxReachedStep = step;
    try {
      await _local.updateStep(id, step);
    } catch (e) {
      debugPrint('❌ Update step error: $e');
    }
  }

  // ---------------- Rooms (looping) ----------------

  bool _roomNoTaken(String roomNo, {int? exceptLoopingId}) => rooms.any((r) =>
      r.loopingId != exceptLoopingId &&
      r.roomNo.trim().toLowerCase() == roomNo.toLowerCase());

  /// Adds a room (next looping_id) with [roomNo].
  /// Returns an error message, or null when the room was added.
  Future<String?> addRoom(String roomNo) async {
    final no = roomNo.trim();
    if (no.isEmpty) return 'Enter a room number.';
    if (_roomNoTaken(no)) return 'Room $no is already added.';
    final next = rooms.isEmpty
        ? 1
        : rooms.map((r) => r.loopingId).reduce((a, b) => a > b ? a : b) + 1;
    rooms = [...rooms, HotelRoomModel(loopingId: next, roomNo: no)];
    _notify();
    await _saveRooms();
    return null;
  }

  /// Changes the number of a room. Returns an error message, or null.
  Future<String?> renameRoom(int loopingId, String roomNo) async {
    final no = roomNo.trim();
    if (no.isEmpty) return 'Enter a room number.';
    if (_roomNoTaken(no, exceptLoopingId: loopingId)) {
      return 'Room $no is already added.';
    }
    for (final r in rooms) {
      if (r.loopingId == loopingId) r.roomNo = no;
    }
    _notify();
    await _saveRooms();
    return null;
  }

  /// Removes a room with its answers and photos.
  Future<void> removeRoom(int loopingId) async {
    final removed = answers.values.where((a) => a.loopingId == loopingId).toList();
    for (final a in removed) {
      answers.remove(a.key);
      _timers.remove(a.key)?.cancel();
    }
    rooms = rooms.where((r) => r.loopingId != loopingId).toList();
    _notify();

    final id = inspectionId;
    if (id != null && !completed) {
      await _local.deleteRoomAnswers(id, loopingId);
      await _saveRooms();
    }
    for (final a in removed) {
      for (final p in a.photos) {
        await _local.deleteFile(p);
      }
    }
  }

  Future<void> _saveRooms() async {
    final id = inspectionId;
    if (id == null || completed) return;
    try {
      await _local.saveRooms(id, rooms);
    } catch (e) {
      debugPrint('❌ Save Hotel rooms error: $e');
    }
  }

  // ---------------- Inspection Items ----------------

  /// Section groups shown for [loopingId]: the room sections for a room,
  /// the once-per-inspection sections for [generalLoopingId].
  List<HotelItemGroup> groupsFor(int loopingId) => loopingId == generalLoopingId
      ? checklist.generalGroups
      : checklist.roomGroups;

  List<HotelItemModel> itemsFor(int loopingId) =>
      [for (final g in groupsFor(loopingId)) ...g.items];

  HotelAnswerModel? answerOf(int loopingId, int itemId) =>
      answers[HotelAnswerModel.keyOf(loopingId, itemId)];

  HotelAnswerModel _answerFor(int loopingId, HotelItemModel item) =>
      answers.putIfAbsent(
        HotelAnswerModel.keyOf(loopingId, item.id),
        () => HotelAnswerModel(
          inspectionId: inspectionId ?? '',
          loopingId: loopingId,
          itemId: item.id,
          sectionId: item.sectionId,
        ),
      );

  bool isAnswered(int loopingId, HotelItemModel item) {
    final a = answerOf(loopingId, item.id);
    if (a == null) return false;
    return item.hasYesNo ? (a.status ?? '').isNotEmpty : a.comment.trim().isNotEmpty;
  }

  int answeredInRoom(int loopingId) =>
      itemsFor(loopingId).where((i) => isAnswered(loopingId, i)).length;

  int get answeredCount => rooms.fold(
      answeredInRoom(generalLoopingId), (sum, r) => sum + answeredInRoom(r.loopingId));

  /// General items + room items × rooms.
  int get totalItemCount =>
      checklist.generalItems.length + checklist.roomItems.length * rooms.length;

  /// ✓ / ✗ – tap the selected one again to clear it.
  void toggleStatus(int loopingId, HotelItemModel item, String code) {
    final a = _answerFor(loopingId, item);
    a.status = a.status == code ? null : code;
    _notify();
    _persist(a.key);
  }

  /// Called on every keystroke; saved 600 ms after typing stops.
  void setComment(int loopingId, HotelItemModel item, String text) {
    final a = _answerFor(loopingId, item);
    if (a.comment == text) return;
    final wasEmpty = a.comment.trim().isEmpty;
    a.comment = text;
    if (wasEmpty != text.trim().isEmpty) _notify();
    _debounce(a.key, () => _persist(a.key));
  }

  Future<void> setPhoto(
      int loopingId, HotelItemModel item, int slot, String sourcePath) async {
    final id = inspectionId;
    if (id == null) throw StateError('Inspection not saved yet');
    final saved = await _local.storePhoto(
      inspectionId: id,
      loopingId: loopingId,
      itemId: item.id,
      slot: slot,
      sourcePath: sourcePath,
    );
    final a = _answerFor(loopingId, item);
    final old = a.photos[slot];
    a.photos[slot] = saved;
    _notify();
    await _persist(a.key);
    await _local.deleteFile(old);
  }

  Future<void> removePhoto(int loopingId, HotelItemModel item, int slot) async {
    final a = _answerFor(loopingId, item);
    final old = a.photos[slot];
    a.photos[slot] = null;
    _notify();
    await _persist(a.key);
    await _local.deleteFile(old);
  }

  Future<void> _persist(String key) async {
    final id = inspectionId;
    final a = answers[key];
    if (completed || id == null || a == null) return;
    try {
      await _local.saveAnswers([_withId(a, id)]);
    } catch (e) {
      debugPrint('❌ Save Hotel answer error: $e');
    }
  }

  HotelAnswerModel _withId(HotelAnswerModel a, String id) =>
      a.inspectionId == id ? a : a.copyWith(inspectionId: id);

  Future<void> saveAllAnswers() async {
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    final id = inspectionId;
    if (completed || id == null) return;
    try {
      if (answers.isNotEmpty) {
        await _local.saveAnswers(answers.values.map((a) => _withId(a, id)).toList());
      }
      await _local.saveRooms(id, rooms);
    } catch (e) {
      debugPrint('❌ Save Hotel answers error: $e');
    }
  }

  /// Rooms that have answers but no room number (room_no is sent per item).
  List<String> missingItems() => [
        for (final r in rooms)
          if (r.roomNo.trim().isEmpty &&
              answers.values.any((a) => a.loopingId == r.loopingId && a.hasData))
            'Room number for ${r.label()}',
      ];

  // ---------------- Final Submit ----------------

  void setViolations(String? v) {
    violations = v;
    _notify();
    _autoSave();
  }

  void setInspectorName(String v) {
    if (inspectorName == v) return;
    final was = inspectorName.trim().isEmpty;
    inspectorName = v;
    if (was != v.trim().isEmpty) _notify();
    _debounce('inspector_name', _autoSave);
  }

  void setRepresentativeName(String v) {
    if (representativeName == v) return;
    final was = representativeName.trim().isEmpty;
    representativeName = v;
    if (was != v.trim().isEmpty) _notify();
    _debounce('representative_name', _autoSave);
  }

  /// [inspector] true = Inspector Signature, false = Representative Signature.
  Future<void> setSignature({required bool inspector, required Uint8List png}) async {
    final id = inspectionId;
    if (id == null) return;
    final path = await _local.storeSignature(
      inspectionId: id,
      who: inspector ? 'inspector' : 'representative',
      bytes: png,
    );
    final String? old;
    if (inspector) {
      old = inspectorSignPath;
      inspectorSignPath = path;
    } else {
      old = representativeSignPath;
      representativeSignPath = path;
    }
    _notify();
    await saveInspection();
    if (old != null && old != path) await _local.deleteFile(old);
  }

  Future<void> clearSignature({required bool inspector}) async {
    final String? old;
    if (inspector) {
      old = inspectorSignPath;
      inspectorSignPath = null;
    } else {
      old = representativeSignPath;
      representativeSignPath = null;
    }
    _notify();
    await saveInspection();
    await _local.deleteFile(old);
  }

  void setSignDate({required bool inspector, required DateTime date}) {
    if (inspector) {
      inspectorSignDate = date;
    } else {
      representativeSignDate = date;
    }
    _notify();
    _autoSave();
  }

  List<String> missingFinal() => [
        if (violations == null) 'Violations (Yes / No)',
        if (inspectorSignPath == null) 'Inspector signature',
        if (inspectorName.trim().isEmpty) 'Inspector name',
        if (inspectorSignDate == null) 'Inspector sign date',
        if (representativeSignPath == null) 'Representative signature',
        if (representativeName.trim().isEmpty) 'Representative name',
        if (representativeSignDate == null) 'Representative sign date',
      ];

  /// Writes every pending change to the database.
  Future<void> flush() async {
    await saveAllAnswers();
    if (inspectionId != null) await saveInspection();
  }

  // ---------------- Submit ----------------

  /// Text sent for a referral: the typed text, the department name when
  /// ticked without text, '' when not ticked.
  String _referralValue(HotelReferral r) {
    final v = referrals[r.key];
    if (v == null || !v.checked) return '';
    final t = v.text.trim();
    return t.isEmpty ? r.label : t;
  }

  Future<HotelSubmitOutcome> submit() async {
    if (isSubmitting) return const HotelSubmitOutcome(false, 'Already submitting.');
    final missing = [...missingEstablishment(), ...missingItems(), ...missingFinal()];
    if (missing.isNotEmpty) {
      return HotelSubmitOutcome(false, 'Please fill: ${missing.join(', ')}.');
    }
    final id = inspectionId;
    if (id == null) return const HotelSubmitOutcome(false, 'Inspection not saved yet.');

    isSubmitting = true;
    _notify();
    try {
      final token = await BodyArtApiClient.accessToken();
      if (token == null) {
        return const HotelSubmitOutcome(false, 'Session expired. Please log in again.');
      }
      await flush();

      String ref(String key) =>
          _referralValue(HotelReferral.all.firstWhere((r) => r.key == key));

      // ---- API 1: /hotel/inspection ----
      if (_serverInspectionId == null) {
        final request = HotelInspectionRequest(
          scheduleId: scheduleId ?? 0,
          hotelPermitId: permitId ?? 0,
          permitNumber: permitNumber,
          inspectionDate: apiDate(inspectionDate!),
          floors: int.tryParse(floors.trim()) ?? 0,
          buildingDepartment: ref('building_department'),
          plumbingDepartment: ref('plumbing_department'),
          wireInspector: ref('wire_inspector'),
          fireDepartment: ref('fire_department'),
          other1: ref('other1'),
          other2: ref('other2'),
          oneOrMoreViolations: violations ?? violationsNo,
          inspectorName: inspectorName.trim(),
          representativeName: representativeName.trim(),
          inspectorSignDate: apiDate(inspectorSignDate!),
          representativeSignDate: apiDate(representativeSignDate!),
          signature: await _local.signatureBase64(inspectorSignPath),
          representativeSignature: await _local.signatureBase64(representativeSignPath),
        );
        _logPayload('POST ${URLConstants.hotelInspection}', request.toJson());

        final res = await _submitRepo.submitInspection(request, token: token);
        if (!res.isSuccess) return HotelSubmitOutcome(false, res.message);
        _serverInspectionId = res.data!.inspectionId;
        try {
          await _local.setServerInspectionId(id, _serverInspectionId);
        } catch (e) {
          debugPrint('⚠️ Save server inspection id error: $e');
        }
        debugPrint('✅ Hotel inspection submitted: $_serverInspectionId');
      }

      // ---- API 2: /hotel/inspection-item (general sections + all rooms) ----
      if (!_itemsSubmitted) {
        final requests = <HotelInspectionItemRequest>[];

        Future<void> addAnswers(int localLoopingId, int sentLoopingId, String roomNo) async {
          for (final item in itemsFor(localLoopingId)) {
            final a = answerOf(localLoopingId, item.id);
            if (a == null) continue;
            final req = HotelInspectionItemRequest(
              inspectionId: _serverInspectionId!,
              sectionId: item.sectionId ?? a.sectionId ?? 0,
              loopingId: sentLoopingId,
              roomNo: roomNo,
              itemId: item.id,
              status: item.hasYesNo ? (a.status ?? '') : '',
              comment: a.comment.trim(),
              images: [for (final p in a.photos) await _local.photoBase64(p)],
            );
            if (req.hasData) requests.add(req);
          }
        }

        // Rooms: looping_id 1, 2, 3 … in room order, with the room number.
        for (var r = 0; r < rooms.length; r++) {
          await addAnswers(rooms[r].loopingId, r + 1, rooms[r].roomNo.trim());
        }
        // LIVING ROOM, EXTERIOR, GENERAL, COMMON AREAS AND EXITS.
        await addAnswers(generalLoopingId, generalLoopingId, '');
        _logPayload(
          'POST ${URLConstants.hotelItemListSubmit} (${requests.length} items)',
          HotelItemSubmitRepository.buildBody(requests),
        );

        final res = await _itemSubmitRepo.submitItems(items: requests, token: token);
        if (!res.isSuccess) {
          return HotelSubmitOutcome(
            false,
            'Inspection saved, but items failed: ${res.message} Tap Submit to retry.',
          );
        }
        _itemsSubmitted = true;
      }

      // ---- Done → remove from Incomplete ----
      completed = true;
      for (final t in _timers.values) {
        t.cancel();
      }
      _timers.clear();
      try {
        await _local.deleteInspection(id);
      } catch (e) {
        debugPrint('❌ Delete local Hotel inspection error: $e');
      }
      return const HotelSubmitOutcome(true, 'Inspection submitted successfully.');
    } catch (e, st) {
      debugPrint('❌ Hotel submit error: $e\n$st');
      return const HotelSubmitOutcome(false, 'Could not submit the inspection.');
    } finally {
      isSubmitting = false;
      _notify();
    }
  }

  // ---------------- Report (Email tab) ----------------

  Future<HotelReportData> buildReportData() async {
    Future<List<HotelReportSection>> sectionsFor(int loopingId) async {
      final reportSections = <HotelReportSection>[];
      for (final g in groupsFor(loopingId)) {
        final reportItems = <HotelReportItem>[];
        for (final item in g.items) {
          final a = answerOf(loopingId, item.id);
          final photos = <Uint8List>[];
          for (final p in a?.photos ?? const <String?>[]) {
            final bytes = await _local.readFile(p);
            if (bytes != null) photos.add(bytes);
          }
          reportItems.add(HotelReportItem(
            code: item.code,
            name: item.name,
            hasYesNo: item.hasYesNo,
            status: a?.status,
            comment: a?.comment.trim() ?? '',
            photos: photos,
          ));
        }
        reportSections.add(HotelReportSection(
          name: g.section?.name ?? 'Other items',
          items: reportItems,
        ));
      }
      return reportSections;
    }

    final reportRooms = <HotelReportRoom>[
      for (final room in rooms)
        HotelReportRoom(
          roomNo: room.roomNo.trim(),
          label: room.label(),
          sections: await sectionsFor(room.loopingId),
        ),
    ];
    // Sections filled once (LIVING ROOM, EXTERIOR …) after the rooms.
    if (checklist.generalGroups.isNotEmpty) {
      reportRooms.add(HotelReportRoom(
        roomNo: '',
        label: 'Building',
        sections: await sectionsFor(generalLoopingId),
      ));
    }

    return HotelReportData(
      establishmentName: establishmentName,
      permitNumber: permitNumber,
      inspectionDate: inspectionDate == null ? '' : apiDate(inspectionDate!),
      address: address,
      floors: floors.trim(),
      numberOfRooms: numberOfRooms,
      propertyOwner: propertyOwner,
      ownerAddress: ownerAddress,
      phone: phone,
      referrals: [
        for (final r in HotelReferral.all)
          HotelReportReferral(
            label: r.label,
            checked: referrals[r.key]?.checked ?? false,
            text: referrals[r.key]?.text.trim() ?? '',
          ),
      ],
      rooms: reportRooms,
      violations: violations,
      inspectorName: inspectorName.trim(),
      inspectorSignature: await _local.readFile(inspectorSignPath),
      inspectorSignDate: inspectorSignDate == null ? '' : apiDate(inspectorSignDate!),
      representativeName: representativeName.trim(),
      representativeSignature: await _local.readFile(representativeSignPath),
      representativeSignDate:
          representativeSignDate == null ? '' : apiDate(representativeSignDate!),
    );
  }

  String reportFileName() {
    final name = establishmentName
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return '${name.isEmpty ? 'Hotel_Inspection' : name}.pdf';
  }

  // ---------------- Helpers ----------------

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  static String _two(int v) => v.toString().padLeft(2, '0');

  /// yyyy-MM-dd (database)
  static String dbDate(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

  /// MM-dd-yyyy (API, screen and PDF)
  static String apiDate(DateTime d) => '${_two(d.month)}-${_two(d.day)}-${d.year}';

  /// yyyy-MM-dd (+ time), MM-dd-yyyy or MM/dd/yyyy.
  static DateTime? parseDate(String? raw) {
    final t = raw?.trim() ?? '';
    if (t.isEmpty) return null;
    final iso = DateTime.tryParse(t);
    if (iso != null) return DateTime(iso.year, iso.month, iso.day);
    final m = RegExp(r'^(\d{1,2})[-/](\d{1,2})[-/](\d{4})').firstMatch(t);
    if (m == null) return null;
    return DateTime(int.parse(m[3]!), int.parse(m[1]!), int.parse(m[2]!));
  }

  void _logPayload(String title, Object? body) {
    if (!kDebugMode) return;
    try {
      final pretty = const JsonEncoder.withIndent('  ')
          .convert(_logFullBase64 ? body : _shorten(body));
      developer.log(pretty, name: title);
      debugPrint('📤 $title');
      for (var i = 0; i < pretty.length; i += 800) {
        debugPrint(pretty.substring(i, (i + 800).clamp(0, pretty.length)));
      }
    } catch (_) {}
  }

  Object? _shorten(Object? v) {
    if (v is Map) return {for (final e in v.entries) '${e.key}': _shorten(e.value)};
    if (v is List) return v.map(_shorten).toList();
    if (v is String && v.length > 200) {
      return '<base64 ${v.length} chars: ${v.substring(0, 30)}…>';
    }
    return v;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    if (!completed) flush();
    _disposed = true;
    super.dispose();
  }
}
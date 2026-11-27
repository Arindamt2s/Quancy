import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;

import 'package:quincy/API/HousingRepository.dart';
import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/HTTPS/apiConstants.dart';
import 'package:quincy/Inspections/Housing/Model/HousingAnswerModel.dart';
import 'package:quincy/Inspections/Housing/Model/HousingChecklistModels.dart';
import 'package:quincy/Inspections/Housing/Model/HousingInspectionModel.dart';
import 'package:quincy/Inspections/Housing/Model/HousingPermitModel.dart';
import 'package:quincy/Inspections/Housing/Model/HousingSubmitModels.dart';
import 'package:quincy/Inspections/Housing/ViewModel/HousingChecklistViewModel.dart';
import 'package:quincy/Inspector/Model/InspectorModel.dart';
import 'package:quincy/Inspector/ViewModel/InspectorViewModel.dart';
import 'package:quincy/Login/ViewModel/LoginViewModel.dart';
import 'package:quincy/PDF/HousingReportPdf.dart';

/// Where the inspection was started from.
enum HousingEntryMode { newInspection, incomplete }

// The database keeps file paths. Only the copy sent to the server is
// compressed and base64 encoded.
const _kUploadPhotoMaxSide = 1024;
const _kUploadPhotoQuality = 55;
const _kUploadSignWidth = 600;
const _kUploadSignHeight = 300;

/// true → print the full base64 of photos / signatures (very long!).
const _kLogFullBase64 = false;

/// Establishment tab values, as typed (the View owns the text controllers).
class HousingEstablishmentFields {
  final String permitNumber;
  final String complainant;
  final String address;
  final String phone;
  final String floors;
  final String apartmentNumber;
  final String occupants;
  final String childrenUnderSix; // 'Yes' / 'No' / ''
  final bool leadPerformed;
  final DateTime? toBePerformedDate;
  final DateTime? inspectionDate;
  final String propertyOwner;
  final String ownerPhone;
  final String ownerAddress;
  final String habitableRooms;
  final String sleepingRooms;
  final String stories;
  final String dwellingUnits;
  final String roomingUnits;
  final String buildingDepartment;
  final String plumbingDepartment;
  final String wireInspector;
  final String fireDepartment;
  final String housingRehabilitation;
  final String leadPaintInspector;
  final String other1;
  final String other2;

  const HousingEstablishmentFields({
    this.permitNumber = '',
    this.complainant = '',
    this.address = '',
    this.phone = '',
    this.floors = '',
    this.apartmentNumber = '',
    this.occupants = '',
    this.childrenUnderSix = '',
    this.leadPerformed = false,
    this.toBePerformedDate,
    this.inspectionDate,
    this.propertyOwner = '',
    this.ownerPhone = '',
    this.ownerAddress = '',
    this.habitableRooms = '',
    this.sleepingRooms = '',
    this.stories = '',
    this.dwellingUnits = '',
    this.roomingUnits = '',
    this.buildingDepartment = '',
    this.plumbingDepartment = '',
    this.wireInspector = '',
    this.fireDepartment = '',
    this.housingRehabilitation = '',
    this.leadPaintInspector = '',
    this.other1 = '',
    this.other2 = '',
  });
}

/// What the inspector entered for one item in one section copy.
class HousingAnswerDraft {
  HousingAnswerDraft({
    required this.sectionId,
    required this.loopingId,
    required this.itemId,
  });

  final int sectionId;
  final int loopingId;
  final int itemId;
  String? status; // HousingAnswerModel.yes / .no
  String comment = '';
  bool uploaded = false;

  /// RELATIVE file paths, one per photo slot.
  final List<String?> photos =
      List<String?>.filled(HousingAnswerModel.photoSlots, null);

  factory HousingAnswerDraft.fromModel(HousingAnswerModel m) {
    final a = HousingAnswerDraft(
      sectionId: m.sectionId,
      loopingId: m.loopingId,
      itemId: m.itemId,
    )
      ..status = m.status
      ..comment = m.comment
      ..uploaded = m.uploaded;
    for (var i = 0; i < a.photos.length && i < m.photos.length; i++) {
      a.photos[i] = m.photos[i];
    }
    return a;
  }

  HousingAnswerModel toModel(String inspectionId) => HousingAnswerModel(
        inspectionId: inspectionId,
        sectionId: sectionId,
        loopingId: loopingId,
        itemId: itemId,
        status: status,
        comment: comment,
        photos: List<String?>.from(photos),
        uploaded: uploaded,
      );
}

class HousingSubmitResult {
  final bool success;
  final String message;
  const HousingSubmitResult(this.success, this.message);
}

/// State + logic of the Housing inspection form (4 tabs). The View only
/// draws it and owns the text controllers of the Establishment tab.
class HousingInspectionFormViewModel extends ChangeNotifier {
  HousingInspectionFormViewModel({
    required this.mode,
    HousingPermitModel? permit,
    int? permitId,
    int? scheduleId,
    String? inspectionId,
    HousingRepository? repository,
  })  : _permit = permit,
        _permitId = permitId ?? permit?.id,
        _scheduleId = scheduleId,
        _inspectionId = inspectionId,
        _repo = repository ?? HousingRepository();

  final HousingEntryMode mode;
  final HousingRepository _repo;

  bool get isNew => mode == HousingEntryMode.newInspection;

  // ---------------- State ----------------
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isSubmitting = false;
  bool _completed = false; // submitted + deleted locally
  bool _disposed = false;

  int? _userId;
  HousingPermitModel? _permit;
  int? _permitId;
  int? _scheduleId;
  String? _inspectionId;
  int? _serverInspectionId;
  HousingInspectionModel? _saved;
  int _maxReachedStep = 0;

  List<InspectorModel> _inspectors = [];
  int? _selectedInspectorId;

  List<HousingSectionModel> _sections = [];
  final Map<int, int> _loops = {};
  final Map<String, HousingAnswerDraft> _answers = {};
  final Set<String> _dirty = {};
  final Map<String, Timer> _timers = {};

  String _violations = '';
  String? _signPath; // relative
  DateTime? _signDate;

  // Person in charge (Final Submit)
  String _picName = '';
  String? _picSignPath; // relative
  DateTime? _picSignDate;
  Timer? _picNameTimer;
  String _baseDir = '';

  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  bool get isSubmitting => _isSubmitting;
  bool get completed => _completed;
  int? get userId => _userId;
  HousingPermitModel? get permit => _permit;
  int? get permitId => _permitId;
  String? get inspectionId => _inspectionId;
  HousingInspectionModel? get saved => _saved;
  int get maxReachedStep => _maxReachedStep;
  List<InspectorModel> get inspectors => _inspectors;
  int? get selectedInspectorId => _selectedInspectorId;
  List<HousingSectionModel> get sections => _sections;
  String get violations => _violations;
  DateTime? get signDate => _signDate;
  String get personInchargeName => _picName;
  DateTime? get personInchargeSignDate => _picSignDate;

  InspectorModel? get selectedInspector {
    for (final i in _inspectors) {
      if (i.id == _selectedInspectorId) return i;
    }
    return null;
  }

  String get selectedInspectorName => selectedInspector?.fullName ?? '';

  /// The selected inspector's real id (placeholders have negative ids).
  int? get realInspectorId {
    final id = _selectedInspectorId;
    return (id != null && id > 0) ? id : null;
  }

  // =====================================================================
  // Load
  // =====================================================================

  Future<void> load({
    LoginViewModel? login,
    InspectorViewModel? inspectorVM,
  }) async {
    final user = login?.user ?? await DBManager.instance.getLoggedInUser();
    _userId = user?.id ?? await DBManager.instance.getLoggedInUserId();
    _baseDir = await DBManager.instance.housingInspectionFileBaseDir();

    await _loadInspectors(
      inspectorVM: inspectorVM,
      firstName: user?.firstName ?? '',
      lastName: user?.lastName ?? '',
    );

    if (isNew) {
      if (_permit == null && _permitId != null) {
        _permit = await DBManager.instance.getHousingPermitById(_permitId!);
      }
    } else if (_inspectionId != null) {
      final s = await DBManager.instance.getHousingInspectionById(_inspectionId!);
      if (s != null) _applySaved(s);
    }

    _sections = await _loadChecklist();

    if (_inspectionId != null) {
      try {
        final list = await DBManager.instance.getHousingAnswers(_inspectionId!);
        _answers
          ..clear()
          ..addEntries(
              list.map((m) => MapEntry(m.key, HousingAnswerDraft.fromModel(m))));
      } catch (e) {
        debugPrint('❌ Load housing answers error: $e');
      }
    }

    _isLoading = false;
    _notify();
  }

  Future<List<HousingSectionModel>> _loadChecklist() async {
    final vm = HousingChecklistViewModel(repository: _repo);
    try {
      var list = await vm.loadChecklist();
      // Nothing saved yet → try to download it now (needs internet).
      if (list.isEmpty && await vm.sync()) list = vm.sections;
      return list;
    } catch (e) {
      debugPrint('❌ Load housing checklist error: $e');
      return [];
    } finally {
      vm.dispose();
    }
  }

  /// Reloads the checklist from the API (button on the empty Form tab).
  Future<bool> downloadChecklist() async {
    final vm = HousingChecklistViewModel(repository: _repo);
    try {
      final ok = await vm.sync();
      if (ok) {
        _sections = vm.sections;
        _notify();
      }
      return ok;
    } finally {
      vm.dispose();
    }
  }

  void _applySaved(HousingInspectionModel s) {
    _saved = s;
    _inspectionId = s.inspectionId;
    _permitId = s.permitId;
    _scheduleId = s.scheduleId;
    _serverInspectionId = s.serverInspectionId;
    _loops
      ..clear()
      ..addAll(s.sectionLoops);
    _violations = s.oneOrMoreViolations;
    _signPath = s.inspectorSignPath;
    _signDate = DateTime.tryParse(s.signDate);
    _picName = s.personInchargeName;
    _picSignPath = s.personInchargeSignPath;
    _picSignDate = DateTime.tryParse(s.personInchargeSignDate);
    _maxReachedStep = s.currentStep.clamp(0, 3);
    _restoreInspector(id: s.inspectorId, name: s.inspector);
  }

  // ---------------- Inspectors ----------------

  Future<void> _loadInspectors({
    InspectorViewModel? inspectorVM,
    required String firstName,
    required String lastName,
  }) async {
    var list = <InspectorModel>[];
    try {
      if (inspectorVM != null) {
        if (!inspectorVM.hasData) await inspectorVM.loadFromDb();
        list = inspectorVM.inspectors.toList();
      }
      if (list.isEmpty) list = await DBManager.instance.getInspectors();
    } catch (e) {
      debugPrint('❌ Load inspectors error: $e');
    }
    // Nothing synced yet → offer the logged-in user so work can go on.
    if (list.isEmpty && _userId != null) {
      final name = '$firstName $lastName'.trim();
      if (name.isNotEmpty) {
        list = [
          InspectorModel(id: _userId!, firstName: firstName, lastName: lastName)
        ];
      }
    }
    _inspectors = list;
    _selectedInspectorId = null; // must be chosen
  }

  void _restoreInspector({int? id, String name = ''}) {
    if (id != null && id > 0) {
      if (!_inspectors.any((i) => i.id == id)) {
        final n = name.trim();
        _inspectors = [
          ..._inspectors,
          InspectorModel(
            id: id,
            firstName: n.isEmpty ? 'Inspector #$id' : n,
            lastName: '',
          ),
        ];
      }
      _selectedInspectorId = id;
      return;
    }
    final n = name.trim().toLowerCase();
    if (n.isEmpty) return;
    for (final i in _inspectors) {
      if (i.fullName.trim().toLowerCase() == n) {
        _selectedInspectorId = i.id;
        return;
      }
    }
  }

  void selectInspector(int? id) {
    if (id == null || id == _selectedInspectorId) return;
    _selectedInspectorId = id;
    _notify();
    final insp = _inspectionId;
    if (insp != null && !_completed) {
      DBManager.instance.saveHousingInspector(insp, realInspectorId, selectedInspectorName)
          .catchError((e) => debugPrint('❌ Save inspector error: $e'));
    }
  }

  // =====================================================================
  // Establishment
  // =====================================================================

  static String dbDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  Future<bool> saveEstablishment(
    HousingEstablishmentFields f, {
    required int nextStep,
  }) async {
    if (_userId == null || f.inspectionDate == null || _completed) {
      return false;
    }
    _inspectionId ??= HousingInspectionModel.generateId(_userId!);
    final step = nextStep > _maxReachedStep ? nextStep : _maxReachedStep;

    final model = HousingInspectionModel(
      inspectionId: _inspectionId!,
      userId: _userId!,
      permitId: _permitId,
      scheduleId: _scheduleId,
      permitNumber: f.permitNumber.trim(),
      complainant: f.complainant.trim(),
      address: f.address.trim(),
      phone: f.phone.trim(),
      floors: f.floors.trim(),
      apartmentNumber: f.apartmentNumber.trim(),
      occupants: f.occupants.trim(),
      childrenUnderSix: f.childrenUnderSix,
      leadDeterminationPerformed:
          f.childrenUnderSix == HousingInspectionModel.yes && f.leadPerformed,
      toBePerformedDate:
          f.toBePerformedDate == null ? '' : dbDate(f.toBePerformedDate!),
      inspectionDate: dbDate(f.inspectionDate!),
      propertyOwner: f.propertyOwner.trim(),
      ownerPhone: f.ownerPhone.trim(),
      ownerAddress: f.ownerAddress.trim(),
      habitableRooms: f.habitableRooms.trim(),
      sleepingRooms: f.sleepingRooms.trim(),
      stories: f.stories.trim(),
      dwellingUnits: f.dwellingUnits.trim(),
      roomingUnits: f.roomingUnits.trim(),
      buildingDepartment: f.buildingDepartment.trim(),
      plumbingDepartment: f.plumbingDepartment.trim(),
      wireInspector: f.wireInspector.trim(),
      fireDepartment: f.fireDepartment.trim(),
      housingRehabilitation: f.housingRehabilitation.trim(),
      leadPaintInspector: f.leadPaintInspector.trim(),
      other1: f.other1.trim(),
      other2: f.other2.trim(),
      inspector: selectedInspectorName,
      inspectorId: realInspectorId,
      sectionLoops: Map<int, int>.from(_loops),
      currentStep: step,
    );

    _isSaving = true;
    _notify();
    try {
      await DBManager.instance.saveHousingInspection(model);
      _maxReachedStep = step;
      _signDate ??= f.inspectionDate;
      _picSignDate ??= f.inspectionDate;
      return true;
    } catch (e) {
      debugPrint('❌ Save housing inspection error: $e');
      return false;
    } finally {
      _isSaving = false;
      _notify();
    }
  }

  Future<void> reachStep(int step) async {
    if (step <= _maxReachedStep) return;
    _maxReachedStep = step;
    final id = _inspectionId;
    if (id != null && !_completed) await DBManager.instance.updateHousingInspectionStep(id, step);
  }

  // =====================================================================
  // Inspection Form: section copies (looping)
  // =====================================================================

  int loopsOf(HousingSectionModel s) =>
      (_loops[s.id] ?? 1).clamp(1, s.max);

  bool canAddLoop(HousingSectionModel s) => loopsOf(s) < s.max;

  /// Adds "BATHROOM #n+1". Returns the new looping id.
  Future<int> addLoop(HousingSectionModel s) async {
    if (!canAddLoop(s)) return loopsOf(s);
    final n = loopsOf(s) + 1;
    _loops[s.id] = n;
    _notify();
    await _saveLoops();
    return n;
  }

  /// Removes the LAST copy of [s] with its answers and photos
  /// (looping ids stay 1..n without gaps).
  Future<void> removeLastLoop(HousingSectionModel s) async {
    final n = loopsOf(s);
    if (n <= 1) return;
    final id = _inspectionId;
    final removed = _answers.values
        .where((a) => a.sectionId == s.id && a.loopingId == n)
        .toList();
    for (final a in removed) {
      final key = HousingAnswerModel.keyOf(a.itemId, n);
      _answers.remove(key);
      _dirty.remove(key);
      _timers.remove(key)?.cancel();
    }
    _loops[s.id] = n - 1;
    _notify();

    if (id != null) {
      try {
        await DBManager.instance.deleteHousingAnswersForLoop(id, s.id, n);
        for (final a in removed) {
          for (final path in a.photos) {
            await DBManager.instance.deleteHousingFile(path);
          }
        }
      } catch (e) {
        debugPrint('❌ Remove section copy error: $e');
      }
    }
    await _saveLoops();
  }

  Future<void> _saveLoops() async {
    final id = _inspectionId;
    if (id == null || _completed) return;
    try {
      await DBManager.instance.saveHousingSectionLoops(id, Map<int, int>.from(_loops));
    } catch (e) {
      debugPrint('❌ Save section copies error: $e');
    }
  }

  // =====================================================================
  // Inspection Form: answers
  // =====================================================================

  /// The answer of ONE item in ONE copy of a section (Bathroom #1, #2 …).
  /// Every copy has its own answer – nothing is shared between copies.
  HousingAnswerDraft? answer(int itemId, int loopingId) {
    final a = _answers[HousingAnswerModel.keyOf(itemId, loopingId)];
    return (a != null && a.itemId == itemId && a.loopingId == loopingId)
        ? a
        : null;
  }

  /// Answer of [itemId] in copy [loopingId], created on first use.
  HousingAnswerDraft _draft(int sectionId, int loopingId, int itemId) {
    final key = HousingAnswerModel.keyOf(itemId, loopingId);
    final existing = _answers[key];
    if (existing != null &&
        existing.itemId == itemId &&
        existing.loopingId == loopingId) {
      return existing;
    }
    final created = HousingAnswerDraft(
        sectionId: sectionId, loopingId: loopingId, itemId: itemId);
    _answers[key] = created;
    return created;
  }

  /// Absolute path of a stored (relative) file, for Image.file.
  String? fileOf(String? relative) {
    if (relative == null || relative.isEmpty) return null;
    final full =
        p.isAbsolute(relative) ? relative : p.join(_baseDir, relative);
    return File(full).existsSync() ? full : null;
  }

  int answeredIn(HousingSectionModel s, int loop) => s.items
      .where((i) => answer(i.id, loop)?.status != null)
      .length;

  int get totalQuestions =>
      _sections.fold(0, (sum, s) => sum + s.items.length * loopsOf(s));

  int get answeredQuestions {
    var n = 0;
    for (final s in _sections) {
      for (var l = 1; l <= loopsOf(s); l++) {
        n += answeredIn(s, l);
      }
    }
    return n;
  }

  int get violationCount => _answers.values
      .where((a) =>
          a.status == HousingAnswerModel.no &&
          a.loopingId <= (_loops[a.sectionId] ?? 1))
      .length;

  /// Tap to select, tap again to clear.
  void toggleStatus(int sectionId, int loopingId, int itemId, String code) {
    final a = _draft(sectionId, loopingId, itemId);
    a.status = a.status == code ? null : code;
    a.uploaded = false;
    _notify();
    _persist(a, immediate: true);
  }

  void setComment(int sectionId, int loopingId, int itemId, String text) {
    final a = _draft(sectionId, loopingId, itemId);
    if (a.comment == text) return;
    a.comment = text;
    a.uploaded = false;
    _persist(a); // debounced, no rebuild needed
  }

  /// Marks every unanswered item of one section copy as ✓.
  int markRemainingYes(HousingSectionModel s, int loopingId) {
    var n = 0;
    for (final item in s.items) {
      final a = _draft(s.id, loopingId, item.id);
      if (a.status != null) continue;
      a.status = HousingAnswerModel.yes;
      a.uploaded = false;
      _dirty.add(HousingAnswerModel.keyOf(item.id, loopingId));
      n++;
    }
    if (n > 0) {
      _notify();
      flushAnswers();
    }
    return n;
  }

  void _persist(HousingAnswerDraft a, {bool immediate = false}) {
    final key = HousingAnswerModel.keyOf(a.itemId, a.loopingId);
    _dirty.add(key);
    _timers.remove(key)?.cancel();
    if (immediate) {
      flushAnswers();
    } else {
      _timers[key] = Timer(const Duration(milliseconds: 600), flushAnswers);
    }
  }

  /// Saves every changed answer.
  Future<void> flushAnswers() async {
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    final id = _inspectionId;
    if (_completed || id == null || _dirty.isEmpty) return;
    final models = [
      for (final key in _dirty)
        if (_answers[key] != null) _answers[key]!.toModel(id),
    ];
    _dirty.clear();
    try {
      await DBManager.instance.saveHousingAnswers(models);
    } catch (e) {
      debugPrint('❌ Save housing answers error: $e');
    }
  }

  // ---------------- Photos ----------------

  /// Copies the picked file into the inspection folder. Returns an error
  /// message or null.
  Future<String?> addPhoto({
    required int sectionId,
    required int loopingId,
    required int itemId,
    required int slot,
    required String sourcePath,
  }) async {
    final id = _inspectionId;
    if (id == null) return 'Save the Establishment tab first.';
    try {
      final rel = await DBManager.instance.storeHousingPhoto(
        inspectionId: id,
        itemId: itemId,
        loopingId: loopingId,
        slot: slot,
        sourcePath: sourcePath,
      );
      final a = _draft(sectionId, loopingId, itemId);
      final old = a.photos[slot];
      a.photos[slot] = rel;
      a.uploaded = false;
      _notify();
      _persist(a, immediate: true);
      await DBManager.instance.deleteHousingFile(old);
      return null;
    } catch (e) {
      debugPrint('❌ Add housing photo error: $e');
      return 'Could not add the photo.';
    }
  }

  Future<void> removePhoto(
      int sectionId, int loopingId, int itemId, int slot) async {
    final a = _draft(sectionId, loopingId, itemId);
    final old = a.photos[slot];
    a.photos[slot] = null;
    a.uploaded = false;
    _notify();
    _persist(a, immediate: true);
    await DBManager.instance.deleteHousingFile(old);
  }

  // =====================================================================
  // Final Submit
  // =====================================================================

  String? get signatureFile => fileOf(_signPath);

  void setViolations(String value) {
    if (_violations == value) return;
    _violations = value;
    _notify();
    _saveFinal();
  }

  void setSignDate(DateTime d) {
    _signDate = d;
    _notify();
    _saveFinal();
  }

  Future<String?> setSignature(Uint8List png) async {
    final id = _inspectionId;
    if (id == null) return 'Save the Establishment tab first.';
    try {
      final rel = await DBManager.instance.storeHousingSignature(inspectionId: id, bytes: png);
      final old = _signPath;
      _signPath = rel;
      _notify();
      await _saveFinal();
      if (old != null && old != rel) await DBManager.instance.deleteHousingFile(old);
      return null;
    } catch (e) {
      debugPrint('❌ Save housing signature error: $e');
      return 'Could not save the signature.';
    }
  }

  Future<void> clearSignature() async {
    final old = _signPath;
    _signPath = null;
    _notify();
    await _saveFinal();
    await DBManager.instance.deleteHousingFile(old);
  }

  // ---------------- Person in charge ----------------

  String? get personInchargeSignatureFile => fileOf(_picSignPath);

  /// Saved 600 ms after the last keystroke (no rebuild needed).
  void setPersonInchargeName(String value) {
    if (_picName == value) return;
    _picName = value;
    _picNameTimer?.cancel();
    _picNameTimer = Timer(const Duration(milliseconds: 600), _saveFinal);
  }

  void setPersonInchargeSignDate(DateTime d) {
    _picSignDate = d;
    _notify();
    _saveFinal();
  }

  Future<String?> setPersonInchargeSignature(Uint8List png) async {
    final id = _inspectionId;
    if (id == null) return 'Save the Establishment tab first.';
    try {
      final rel = await DBManager.instance.storeHousingSignature(
          inspectionId: id, bytes: png, prefix: 'person_incharge_sign');
      final old = _picSignPath;
      _picSignPath = rel;
      _notify();
      await _saveFinal();
      if (old != null && old != rel) {
        await DBManager.instance.deleteHousingFile(old);
      }
      return null;
    } catch (e) {
      debugPrint('❌ Save person in charge signature error: $e');
      return 'Could not save the signature.';
    }
  }

  Future<void> clearPersonInchargeSignature() async {
    final old = _picSignPath;
    _picSignPath = null;
    _notify();
    await _saveFinal();
    await DBManager.instance.deleteHousingFile(old);
  }

  Future<void> _saveFinal() async {
    _picNameTimer?.cancel();
    final id = _inspectionId;
    if (id == null || _completed) return;
    try {
      await DBManager.instance.saveHousingFinalSubmit(
        id,
        oneOrMoreViolations: _violations,
        inspectorSignPath: _signPath,
        signDate: _signDate == null ? '' : dbDate(_signDate!),
        personInchargeName: _picName.trim(),
        personInchargeSignPath: _picSignPath,
        personInchargeSignDate:
            _picSignDate == null ? '' : dbDate(_picSignDate!),
      );
    } catch (e) {
      debugPrint('❌ Save housing final submit error: $e');
    }
  }

  /// Required Final Submit values that are still missing.
  List<String> missingFinalFields() => [
        if (realInspectorId == null) 'Inspector',
        if (_violations.isEmpty) 'Violations Yes / No',
        if (signatureFile == null) 'Inspector signature',
      ];

  // =====================================================================
  // Submit
  // =====================================================================

  Future<HousingSubmitResult> submit() async {
    if (_isSubmitting) return const HousingSubmitResult(false, 'Submitting…');
    final missing = missingFinalFields();
    if (missing.isNotEmpty) {
      return HousingSubmitResult(false, 'Please fill: ${missing.join(', ')}.');
    }
    final id = _inspectionId;
    if (id == null) {
      return const HousingSubmitResult(false, 'Inspection not saved yet.');
    }

    _isSubmitting = true;
    _notify();
    try {
      final token = await DBManager.instance.getAccessToken();
      if (token == null || token.trim().isEmpty) {
        return const HousingSubmitResult(
            false, 'Session expired. Please log in again.');
      }

      await flushAnswers();
      await _saveFinal();
      await _saveLoops();

      // ---- API 1 – skipped on retry if it already succeeded ----
      if (_serverInspectionId == null) {
        final inspection = await DBManager.instance.getHousingInspectionById(id);
        if (inspection == null) {
          return const HousingSubmitResult(
              false, 'Saved inspection data not found.');
        }
        final scheduleId = inspection.scheduleId ??
            await DBManager.instance.getHousingScheduleIdForPermit(
                inspection.permitId, inspection.inspectionDate);

        // Resumed inspections have no permit loaded yet → read it for the
        // complaint id and the owner email.
        final permit = _permit ??
            (inspection.permitId == null
                ? null
                : await DBManager.instance
                    .getHousingPermitById(inspection.permitId!));

        final request = HousingInspectionRequest.fromInspection(
          inspection,
          inspectorId: realInspectorId!,
          scheduleId: scheduleId ?? 0,
          inspectorSignBase64: await _signatureBase64(_signPath),
          complaintHousingId: permit?.complaintId,
          complainantEmail: permit?.complainantEmail ?? '',
          ownerEmail: permit?.ownerEmail ?? '',
          occupantName: permit?.tenant ?? '',
          personInchargeName: inspection.personInchargeName,
          personInchargeSignDate: inspection.personInchargeSignDate,
          personInchargeSignBase64:
              await _signatureBase64(inspection.personInchargeSignPath),
        );
        _logPayload('POST ${URLConstants.housingInspection}', request.toJson());

        final result = await _repo.submitInspection(request, token: token);
        if (!result.isSuccess) {
          return HousingSubmitResult(
              false, result.error ?? 'Submission failed.');
        }
        _serverInspectionId = result.data;
        await DBManager.instance.setHousingServerInspectionId(id, result.data!);
      }

      // ---- API 2 – items (only copies that still exist, not yet sent) ----
      final answers = (await DBManager.instance.getHousingAnswers(id))
          .where((a) =>
              !a.uploaded && a.loopingId <= (_loops[a.sectionId] ?? 1))
          .toList();
      final byKey = {for (final a in answers) a.key: a};

      final requests = <HousingInspectionItemRequest>[];
      for (final a in answers) {
        final req = HousingInspectionItemRequest.fromAnswer(
          a,
          _serverInspectionId!,
          imagesBase64: await _photosBase64(a),
        );
        if (req.hasData) requests.add(req);
      }

      final batches = HousingRepository.batchItems(requests);
      for (var b = 0; b < batches.length; b++) {
        final batch = batches[b];
        _logPayload(
          'POST ${URLConstants.housingItemListSubmit} '
          '(batch ${b + 1}/${batches.length}, ${batch.length} items)',
          HousingRepository.buildItemsBody(batch),
        );
        final r = await _repo.submitItems(items: batch, token: token);
        if (!r.isSuccess) {
          return HousingSubmitResult(
            false,
            'Inspection saved, but items failed: ${r.error}. '
            'Tap Submit to retry.',
          );
        }
        await DBManager.instance.markHousingAnswersUploaded(
            id, [for (final req in batch) byKey[req.answerKey]!]);
      }

      // ---- Everything is on the server → remove it from Incomplete ----
      _completed = true;
      _picNameTimer?.cancel();
      for (final t in _timers.values) {
        t.cancel();
      }
      _timers.clear();
      try {
        await DBManager.instance.deleteHousingInspection(id);
      } catch (e) {
        debugPrint('❌ Delete local housing inspection error: $e');
      }
      return const HousingSubmitResult(
          true, 'Inspection submitted successfully.');
    } catch (e, st) {
      debugPrint('❌ Submit housing inspection error: $e\n$st');
      return const HousingSubmitResult(false, 'Could not submit the inspection.');
    } finally {
      _isSubmitting = false;
      _notify();
    }
  }

  // ---------------- Base64 for the server (compressed) ----------------

  Future<String> _photoBase64(String? relative) async {
    final path = fileOf(relative);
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
      if (bytes == null || bytes.isEmpty) return _fileBase64(path);
      return base64Encode(bytes);
    } catch (e) {
      debugPrint('❌ Compress housing photo error: $e');
      return _fileBase64(path);
    }
  }

  Future<String> _signatureBase64(String? relative) async {
    final path = fileOf(relative);
    if (path == null) return '';
    try {
      final bytes = await FlutterImageCompress.compressWithFile(
        path,
        minWidth: _kUploadSignWidth,
        minHeight: _kUploadSignHeight,
        format: CompressFormat.png,
      );
      if (bytes == null || bytes.isEmpty) return _fileBase64(path);
      return base64Encode(bytes);
    } catch (e) {
      debugPrint('❌ Compress housing signature error: $e');
      return _fileBase64(path);
    }
  }

  Future<String> _fileBase64(String path) async {
    try {
      return base64Encode(await File(path).readAsBytes());
    } catch (_) {
      return '';
    }
  }

  /// One entry per slot (image, image1, image2, image3). '' = empty slot.
  Future<List<String>> _photosBase64(HousingAnswerModel a) async => [
        for (var i = 0; i < HousingInspectionItemRequest.imageKeys.length; i++)
          await _photoBase64(i < a.photos.length ? a.photos[i] : null),
      ];

  /// Prints a request body as JSON (debug builds only). Long base64 strings
  /// are shortened unless [_kLogFullBase64] is true.
  void _logPayload(String title, Object? body) {
    if (!kDebugMode) return;
    try {
      final pretty = const JsonEncoder.withIndent('  ')
          .convert(_kLogFullBase64 ? body : _shorten(body));
      developer.log(pretty, name: title);
      debugPrint('📤 $title');
      for (var i = 0; i < pretty.length; i += 800) {
        debugPrint(pretty.substring(i, (i + 800).clamp(0, pretty.length)));
      }
    } catch (e) {
      debugPrint('⚠️ Could not log payload for $title: $e');
    }
  }

  Object? _shorten(Object? v) {
    if (v is Map) return {for (final e in v.entries) '${e.key}': _shorten(e.value)};
    if (v is List) return v.map(_shorten).toList();
    if (v is String && v.length > 200) {
      return '<base64 ${v.length} chars: ${v.substring(0, 30)}…>';
    }
    return v;
  }

  // =====================================================================
  // Report (Email tab)
  // =====================================================================

  Future<Uint8List?> _readFile(String? relative) async {
    final path = fileOf(relative);
    if (path == null) return null;
    try {
      return await File(path).readAsBytes();
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List> buildReport(HousingEstablishmentFields f) async {
    final answers = <String, HousingReportAnswer>{};
    for (final e in _answers.entries) {
      final photos = <Uint8List>[];
      for (final path in e.value.photos) {
        final bytes = await _readFile(path);
        if (bytes != null) photos.add(bytes);
      }
      answers[e.key] = HousingReportAnswer(
        status: e.value.status,
        comment: e.value.comment.trim(),
        photos: photos,
      );
    }

    return HousingReportPdf.build(HousingReportData(
      complainant: f.complainant.trim(),
      address: f.address.trim(),
      phone: f.phone.trim(),
      floors: f.floors.trim(),
      apartmentNumber: f.apartmentNumber.trim(),
      occupants: f.occupants.trim(),
      childrenUnderSix: f.childrenUnderSix,
      leadPerformed: f.leadPerformed,
      inspectionDate: HousingReportPdf.usDate(f.inspectionDate),
      toBePerformedDate: HousingReportPdf.usDate(f.toBePerformedDate),
      propertyOwner: f.propertyOwner.trim(),
      ownerPhone: f.ownerPhone.trim(),
      ownerAddress: f.ownerAddress.trim(),
      habitableRooms: f.habitableRooms.trim(),
      sleepingRooms: f.sleepingRooms.trim(),
      stories: f.stories.trim(),
      dwellingUnits: f.dwellingUnits.trim(),
      roomingUnits: f.roomingUnits.trim(),
      referrals: [
        MapEntry('BUILDING DEPARTMENT', f.buildingDepartment.trim()),
        MapEntry('PLUMBING DEPARTMENT', f.plumbingDepartment.trim()),
        MapEntry('WIRE INSPECTOR', f.wireInspector.trim()),
        MapEntry('FIRE DEPARTMENT', f.fireDepartment.trim()),
        MapEntry('HOUSING REHABILITATION', f.housingRehabilitation.trim()),
        MapEntry('LEAD PAINT INSPECTOR', f.leadPaintInspector.trim()),
        MapEntry('OTHER', f.other1.trim()),
        MapEntry('OTHER', f.other2.trim()),
      ],
      sections: _sections,
      loops: {for (final s in _sections) s.id: loopsOf(s)},
      answers: answers,
      oneOrMoreViolations: _violations,
      inspectorName: selectedInspectorName,
      inspectorSignature: await _readFile(_signPath),
      signDate: HousingReportPdf.usDate(_signDate),
    ));
  }

  // =====================================================================

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    // Last changes are written even when the screen is closed quickly.
    if (!_completed) {
      flushAnswers();
      _saveFinal();
    }
    for (final t in _timers.values) {
      t.cancel();
    }
    _picNameTimer?.cancel();
    _disposed = true;
    super.dispose();
  }
}
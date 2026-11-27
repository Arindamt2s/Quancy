import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;

import 'package:quincy/API/IceRinkRepository.dart';
import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/HTTPS/apiConstants.dart';
import 'package:quincy/Inspections/IceRink/Model/IceRinkAnswerModel.dart';
import 'package:quincy/Inspections/IceRink/Model/IceRinkChecklistModels.dart';
import 'package:quincy/Inspections/IceRink/Model/IceRinkInspectionModel.dart';
import 'package:quincy/Inspections/IceRink/Model/IceRinkPermitModel.dart';
import 'package:quincy/Inspections/IceRink/Model/IceRinkSubmitModels.dart';
import 'package:quincy/Inspections/IceRink/ViewModel/IceRinkChecklistViewModel.dart';
import 'package:quincy/Inspector/Model/InspectorModel.dart';
import 'package:quincy/Inspector/ViewModel/InspectorViewModel.dart';
import 'package:quincy/Login/ViewModel/LoginViewModel.dart';
import 'package:quincy/PDF/IceRinkReportPdf.dart';

/// Where the inspection was started from.
enum IceRinkEntryMode { newInspection, incomplete }

// The database keeps file paths. Only the copy sent to the server is
// compressed (photos as JPEG files, signatures as base64).
const _kUploadPhotoMaxSide = 1024;
const _kUploadPhotoQuality = 55;
const _kUploadSignWidth = 600;
const _kUploadSignHeight = 300;

/// true → print the full base64 of photos / signatures (very long!).
const _kLogFullBase64 = false;

/// Establishment tab values, as typed (the View owns the text controllers).
class IceRinkEstablishmentFields {
  final DateTime? inspectionDate;
  final String permitNumber;
  final String nameOfRink;
  final String street;
  final String city;
  final String state;
  final String zip;
  final String contact;
  final String telephoneNumber;
  final String faxNumber;
  final String resurfacingPrior;
  final String resurfacingPerDay;

  /// Checked days only: "monday" → number typed.
  final Map<String, String> weekdays;
  final String supply;
  final String supplyCapacity;
  final String exhaust;
  final String exhaustCapacity;
  final String squareFeet;
  final String ceilingHeight;

  const IceRinkEstablishmentFields({
    this.inspectionDate,
    this.permitNumber = '',
    this.nameOfRink = '',
    this.street = '',
    this.city = '',
    this.state = '',
    this.zip = '',
    this.contact = '',
    this.telephoneNumber = '',
    this.faxNumber = '',
    this.resurfacingPrior = '',
    this.resurfacingPerDay = '',
    this.weekdays = const {},
    this.supply = '',
    this.supplyCapacity = '',
    this.exhaust = '',
    this.exhaustCapacity = '',
    this.squareFeet = '',
    this.ceilingHeight = '',
  });
}

/// What the inspector entered for one item.
class IceRinkAnswerDraft {
  IceRinkAnswerDraft({required this.itemId, required this.sectionId});

  final int itemId;
  final int sectionId;

  /// 'Y' / 'X' for y_n items, the typed text otherwise.
  String? status;
  String comment = '';
  bool uploaded = false;

  /// RELATIVE file paths, one per photo slot.
  final List<String?> photos =
      List<String?>.filled(IceRinkAnswerModel.photoSlots, null);

  bool get hasStatus => (status ?? '').trim().isNotEmpty;

  factory IceRinkAnswerDraft.fromModel(IceRinkAnswerModel m) {
    final a = IceRinkAnswerDraft(itemId: m.itemId, sectionId: m.sectionId)
      ..status = m.status
      ..comment = m.comment
      ..uploaded = m.uploaded;
    for (var i = 0; i < a.photos.length && i < m.photos.length; i++) {
      a.photos[i] = m.photos[i];
    }
    return a;
  }

  IceRinkAnswerModel toModel(String inspectionId) => IceRinkAnswerModel(
        inspectionId: inspectionId,
        itemId: itemId,
        sectionId: sectionId,
        status: hasStatus ? status : null,
        comment: comment,
        photos: List<String?>.from(photos),
        uploaded: uploaded,
      );
}

class IceRinkSubmitResult {
  final bool success;
  final String message;
  const IceRinkSubmitResult(this.success, this.message);
}

/// State + logic of the Ice Rink inspection form:
/// 0 Establishment → 1 Air Test → 2 Inspection → 3 Final Submit → 4 Email.
/// The View only draws it and owns the text controllers.
class IceRinkInspectionFormViewModel extends ChangeNotifier {
  static const int stepEstablishment = 0;
  static const int stepAirTest = 1;
  static const int stepInspection = 2;
  static const int stepFinal = 3;
  static const int stepEmail = 4;

  IceRinkInspectionFormViewModel({
    required this.mode,
    IceRinkPermitModel? permit,
    int? permitId,
    String? inspectionId,
    IceRinkRepository? repository,
  })  : _permit = permit,
        _permitId = permitId ?? permit?.id,
        _inspectionId = inspectionId,
        _repo = repository ?? IceRinkRepository();

  final IceRinkEntryMode mode;
  final IceRinkRepository _repo;

  bool get isNew => mode == IceRinkEntryMode.newInspection;

  // ---------------- State ----------------
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isSubmitting = false;
  bool _completed = false; // submitted + deleted locally
  bool _disposed = false;

  int? _userId;
  IceRinkPermitModel? _permit;
  int? _permitId;
  String? _inspectionId;
  int? _serverInspectionId;
  IceRinkInspectionModel? _saved;
  int _maxReachedStep = 0;
  String _inspectionTime = ''; // HH:mm, set when the inspection starts

  List<InspectorModel> _inspectors = [];
  int? _selectedInspectorId;

  List<IceRinkSectionModel> _sections = [];
  final Map<int, int> _sectionOfItem = {};
  final Map<int, IceRinkAnswerDraft> _answers = {};
  final Set<int> _dirty = {};
  final Map<int, Timer> _timers = {};

  // ---- Air Test ----
  final Map<String, IceRinkAirSample> _airSamples = {};
  Timer? _airTimer;

  // ---- Final Submit ----
  DateTime? _reinspectionDate;
  String _finalComment = '';
  DateTime? _inspectorSignDate;
  String _picName = '';
  DateTime? _picSignDate;
  String? _inspectorSignPath; // relative
  String? _picSignPath; // relative – person in charge
  Timer? _finalTimer;
  String _baseDir = '';

  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  bool get isSubmitting => _isSubmitting;
  bool get completed => _completed;
  int? get userId => _userId;
  IceRinkPermitModel? get permit => _permit;
  int? get permitId => _permitId;
  String? get inspectionId => _inspectionId;
  IceRinkInspectionModel? get saved => _saved;
  int get maxReachedStep => _maxReachedStep;
  List<InspectorModel> get inspectors => _inspectors;
  int? get selectedInspectorId => _selectedInspectorId;
  List<IceRinkSectionModel> get sections => _sections;
  List<IceRinkItemModel> get items => [for (final s in _sections) ...s.items];
  DateTime? get reinspectionDate => _reinspectionDate;
  String get finalComment => _finalComment;
  DateTime? get inspectorSignDate => _inspectorSignDate;
  String get personInChargeName => _picName;
  DateTime? get personInChargeSignDate => _picSignDate;

  IceRinkAirSample airSample(String key) =>
      _airSamples[key] ?? const IceRinkAirSample();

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

  static String hhmm(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  // =====================================================================
  // Load
  // =====================================================================

  Future<void> load({
    LoginViewModel? login,
    InspectorViewModel? inspectorVM,
  }) async {
    final user = login?.user ?? await DBManager.instance.getLoggedInUser();
    _userId = user?.id ?? await DBManager.instance.getLoggedInUserId();
    _baseDir = await DBManager.instance.iceRinkInspectionFileBaseDir();

    await _loadInspectors(
      inspectorVM: inspectorVM,
      firstName: user?.firstName ?? '',
      lastName: user?.lastName ?? '',
    );

    if (isNew) {
      if (_permit == null && _permitId != null) {
        _permit = await DBManager.instance.getIceRinkPermitById(_permitId!);
      }
      _inspectionTime = hhmm(DateTime.now());
      // The logged-in user conducts the inspection by default.
      if (_userId != null && _inspectors.any((i) => i.id == _userId)) {
        _selectedInspectorId = _userId;
      }
    } else if (_inspectionId != null) {
      final s =
          await DBManager.instance.getIceRinkInspectionById(_inspectionId!);
      if (s != null) _applySaved(s);
    }

    _setSections(await _loadChecklist());

    if (_inspectionId != null) {
      try {
        final list = await DBManager.instance.getIceRinkAnswers(_inspectionId!);
        _answers
          ..clear()
          ..addEntries(list.map(
              (m) => MapEntry(m.itemId, IceRinkAnswerDraft.fromModel(m))));
      } catch (e) {
        debugPrint('❌ Load ice rink answers error: $e');
      }
    }

    _isLoading = false;
    _notify();
  }

  void _setSections(List<IceRinkSectionModel> list) {
    _sections = list;
    _sectionOfItem
      ..clear()
      ..addEntries([
        for (final s in list)
          for (final i in s.items) MapEntry(i.id, s.id),
      ]);
  }

  Future<List<IceRinkSectionModel>> _loadChecklist() async {
    final vm = IceRinkChecklistViewModel(repository: _repo);
    try {
      var list = await vm.loadChecklist();
      // Nothing saved yet → try to download it now (needs internet).
      if (list.isEmpty && await vm.sync()) list = vm.sections;
      return list;
    } catch (e) {
      debugPrint('❌ Load ice rink checklist error: $e');
      return [];
    } finally {
      vm.dispose();
    }
  }

  /// Reloads the checklist from the API (button on the empty Inspection tab).
  Future<bool> downloadChecklist() async {
    final vm = IceRinkChecklistViewModel(repository: _repo);
    try {
      final ok = await vm.sync();
      if (ok) {
        _setSections(vm.sections);
        _notify();
      }
      return ok;
    } finally {
      vm.dispose();
    }
  }

  void _applySaved(IceRinkInspectionModel s) {
    _saved = s;
    _inspectionId = s.inspectionId;
    _permitId = s.permitId;
    _serverInspectionId = s.serverInspectionId;
    _inspectionTime = s.inspectionTime;
    _airSamples
      ..clear()
      ..addAll(s.airSamples);
    _reinspectionDate = DateTime.tryParse(s.reinspectionDate);
    _finalComment = s.finalComment;
    _inspectorSignDate = DateTime.tryParse(s.inspectorSignDate);
    _picName = s.personInChargeName;
    _picSignDate = DateTime.tryParse(s.personInChargeSignDate);
    _inspectorSignPath = s.inspectorSignPath;
    _picSignPath = s.personInChargeSignPath;
    _maxReachedStep = s.currentStep.clamp(0, stepEmail);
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
      DBManager.instance
          .saveIceRinkInspector(insp, realInspectorId, selectedInspectorName)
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
    IceRinkEstablishmentFields f, {
    required int nextStep,
  }) async {
    if (_userId == null || f.inspectionDate == null || _completed) {
      return false;
    }
    _inspectionId ??= IceRinkInspectionModel.generateId(_userId!);
    if (_inspectionTime.isEmpty) _inspectionTime = hhmm(DateTime.now());
    final step = nextStep > _maxReachedStep ? nextStep : _maxReachedStep;
    String t(String v) => v.trim();

    final model = IceRinkInspectionModel(
      inspectionId: _inspectionId!,
      userId: _userId!,
      permitId: _permitId,
      inspectionDate: dbDate(f.inspectionDate!),
      inspectionTime: _inspectionTime,
      inspector: selectedInspectorName,
      inspectorId: realInspectorId,
      permitNumber: t(f.permitNumber),
      nameOfRink: t(f.nameOfRink),
      street: t(f.street),
      city: t(f.city),
      state: t(f.state),
      zip: t(f.zip),
      contact: t(f.contact),
      telephoneNumber: t(f.telephoneNumber),
      faxNumber: t(f.faxNumber),
      resurfacingPrior: t(f.resurfacingPrior),
      resurfacingPerDay: t(f.resurfacingPerDay),
      weekdays: {for (final e in f.weekdays.entries) e.key: t(e.value)},
      supply: f.supply,
      supplyCapacity: t(f.supplyCapacity),
      exhaust: f.exhaust,
      exhaustCapacity: t(f.exhaustCapacity),
      squareFeet: t(f.squareFeet),
      ceilingHeight: t(f.ceilingHeight),
      currentStep: step,
    );

    _isSaving = true;
    _notify();
    try {
      await DBManager.instance.saveIceRinkInspection(model);
      _maxReachedStep = step;
      _saved = model;
      if (_inspectorSignDate == null) {
        _inspectorSignDate = f.inspectionDate;
        await _saveFinal();
      }
      // Air samples typed before the first save.
      await _saveAirSamples();
      return true;
    } catch (e) {
      debugPrint('❌ Save ice rink inspection error: $e');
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
    if (id != null && !_completed) {
      await DBManager.instance.updateIceRinkInspectionStep(id, step);
    }
  }

  // =====================================================================
  // Air Test
  // =====================================================================

  /// Replaces one sample. [rebuild] = false for typed text (the field
  /// already shows it).
  void setAirSample(String key, IceRinkAirSample sample,
      {bool rebuild = true}) {
    _airSamples[key] = sample;
    if (rebuild) _notify();
    _airTimer?.cancel();
    _airTimer = Timer(
        Duration(milliseconds: rebuild ? 0 : 600), _saveAirSamples);
  }

  int get filledAirSamples =>
      _airSamples.values.where((s) => !s.isEmpty).length;

  Future<void> _saveAirSamples() async {
    _airTimer?.cancel();
    final id = _inspectionId;
    if (id == null || _completed) return;
    try {
      await DBManager.instance.saveIceRinkAirSamples(
          id, IceRinkInspectionModel.encodeAirSamples(_airSamples));
    } catch (e) {
      debugPrint('❌ Save ice rink air samples error: $e');
    }
  }

  // =====================================================================
  // Inspection: answers
  // =====================================================================

  IceRinkAnswerDraft? answer(int itemId) => _answers[itemId];

  IceRinkAnswerDraft _draft(int itemId) => _answers.putIfAbsent(
        itemId,
        () => IceRinkAnswerDraft(
            itemId: itemId, sectionId: _sectionOfItem[itemId] ?? 0),
      );

  /// Absolute path of a stored (relative) file, for Image.file.
  String? fileOf(String? relative) {
    if (relative == null || relative.isEmpty) return null;
    final full =
        p.isAbsolute(relative) ? relative : p.join(_baseDir, relative);
    return File(full).existsSync() ? full : null;
  }

  int get totalQuestions => items.length;

  int get answeredQuestions =>
      items.where((i) => _answers[i.id]?.hasStatus ?? false).length;

  int answeredIn(IceRinkSectionModel s) =>
      s.items.where((i) => _answers[i.id]?.hasStatus ?? false).length;

  int get noCount => items
      .where((i) => _answers[i.id]?.status == IceRinkAnswerModel.no)
      .length;

  /// Yes / No: tap to select, tap again to clear.
  void toggleStatus(int itemId, String code) {
    final a = _draft(itemId);
    a.status = a.status == code ? null : code;
    a.uploaded = false;
    _notify();
    _persist(a, immediate: true);
  }

  /// Typed answer of a non y_n item (sent as "status").
  void setTextAnswer(int itemId, String text) {
    final a = _draft(itemId);
    if ((a.status ?? '') == text) return;
    final hadValue = a.hasStatus;
    a.status = text;
    a.uploaded = false;
    // Rebuild only when the "answered" counters change.
    if (hadValue != a.hasStatus) _notify();
    _persist(a);
  }

  void setComment(int itemId, String text) {
    final a = _draft(itemId);
    if (a.comment == text) return;
    a.comment = text;
    a.uploaded = false;
    _persist(a); // debounced, no rebuild needed
  }

  /// Marks every unanswered Yes / No item as Yes.
  int markRemainingYes() {
    var n = 0;
    for (final item in items) {
      if (!item.isYesNo) continue;
      final a = _draft(item.id);
      if (a.hasStatus) continue;
      a.status = IceRinkAnswerModel.yes;
      a.uploaded = false;
      _dirty.add(item.id);
      n++;
    }
    if (n > 0) {
      _notify();
      flushAnswers();
    }
    return n;
  }

  void _persist(IceRinkAnswerDraft a, {bool immediate = false}) {
    _dirty.add(a.itemId);
    _timers.remove(a.itemId)?.cancel();
    if (immediate) {
      flushAnswers();
    } else {
      _timers[a.itemId] =
          Timer(const Duration(milliseconds: 600), flushAnswers);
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
      await DBManager.instance.saveIceRinkAnswers(models);
    } catch (e) {
      debugPrint('❌ Save ice rink answers error: $e');
    }
  }

  // ---------------- Photos ----------------

  /// Copies the picked file into the inspection folder. Returns an error
  /// message or null.
  Future<String?> addPhoto({
    required int itemId,
    required int slot,
    required String sourcePath,
  }) async {
    final id = _inspectionId;
    if (id == null) return 'Save the Establishment tab first.';
    try {
      final rel = await DBManager.instance.storeIceRinkPhoto(
        inspectionId: id,
        itemId: itemId,
        slot: slot,
        sourcePath: sourcePath,
      );
      final a = _draft(itemId);
      final old = a.photos[slot];
      a.photos[slot] = rel;
      a.uploaded = false;
      _notify();
      _persist(a, immediate: true);
      await DBManager.instance.deleteIceRinkFile(old);
      return null;
    } catch (e) {
      debugPrint('❌ Add ice rink photo error: $e');
      return 'Could not add the photo.';
    }
  }

  Future<void> removePhoto(int itemId, int slot) async {
    final a = _draft(itemId);
    final old = a.photos[slot];
    a.photos[slot] = null;
    a.uploaded = false;
    _notify();
    _persist(a, immediate: true);
    await DBManager.instance.deleteIceRinkFile(old);
  }

  // =====================================================================
  // Final Submit
  // =====================================================================

  String? get inspectorSignatureFile => fileOf(_inspectorSignPath);
  String? get personInChargeSignatureFile => fileOf(_picSignPath);

  void setReinspectionDate(DateTime? d) {
    _reinspectionDate = d;
    _notify();
    _saveFinal();
  }

  void setInspectorSignDate(DateTime d) {
    _inspectorSignDate = d;
    _notify();
    _saveFinal();
  }

  void setPersonInChargeSignDate(DateTime? d) {
    _picSignDate = d;
    _notify();
    _saveFinal();
  }

  /// "Other Information" (typed → saved after a short pause).
  void setFinalComment(String v) {
    if (_finalComment == v) return;
    _finalComment = v;
    _debounceFinal();
  }

  void setPersonInChargeName(String v) {
    if (_picName == v) return;
    _picName = v;
    _debounceFinal();
  }

  void _debounceFinal() {
    _finalTimer?.cancel();
    _finalTimer = Timer(const Duration(milliseconds: 600), _saveFinal);
  }

  /// Saves a signature PNG. [personInCharge] = the "Person In Charge" pad,
  /// otherwise the "Inspector" pad. Signing sets that pad's date to today
  /// when it is empty.
  Future<String?> setSignature(Uint8List png,
      {bool personInCharge = false}) async {
    final id = _inspectionId;
    if (id == null) return 'Save the Establishment tab first.';
    try {
      final rel = await DBManager.instance.storeIceRinkSignature(
        inspectionId: id,
        bytes: png,
        who: personInCharge ? 'pic' : 'inspector',
      );
      final old = personInCharge ? _picSignPath : _inspectorSignPath;
      if (personInCharge) {
        _picSignPath = rel;
        _picSignDate ??= DateTime.now();
      } else {
        _inspectorSignPath = rel;
        _inspectorSignDate ??= DateTime.now();
      }
      _notify();
      await _saveFinal();
      if (old != null && old != rel) {
        await DBManager.instance.deleteIceRinkFile(old);
      }
      return null;
    } catch (e) {
      debugPrint('❌ Save ice rink signature error: $e');
      return 'Could not save the signature.';
    }
  }

  Future<void> clearSignature({bool personInCharge = false}) async {
    final old = personInCharge ? _picSignPath : _inspectorSignPath;
    if (personInCharge) {
      _picSignPath = null;
    } else {
      _inspectorSignPath = null;
    }
    _notify();
    await _saveFinal();
    await DBManager.instance.deleteIceRinkFile(old);
  }

  Future<void> _saveFinal() async {
    _finalTimer?.cancel();
    final id = _inspectionId;
    if (id == null || _completed) return;
    try {
      await DBManager.instance.saveIceRinkFinalSubmit(
        id,
        reinspectionDate:
            _reinspectionDate == null ? '' : dbDate(_reinspectionDate!),
        finalComment: _finalComment.trim(),
        inspectorSignPath: _inspectorSignPath,
        inspectorSignDate:
            _inspectorSignDate == null ? '' : dbDate(_inspectorSignDate!),
        personInChargeName: _picName.trim(),
        personInChargeSignPath: _picSignPath,
        personInChargeSignDate:
            _picSignDate == null ? '' : dbDate(_picSignDate!),
      );
    } catch (e) {
      debugPrint('❌ Save ice rink final submit error: $e');
    }
  }

  /// Required Final Submit values that are still missing. The person in
  /// charge part is optional (they may refuse to sign).
  List<String> missingFinalFields() => [
        if (realInspectorId == null) 'Inspection Conducted By',
        if (_inspectorSignDate == null) 'Inspector signature date',
        if (inspectorSignatureFile == null) 'Inspector signature',
      ];

  // =====================================================================
  // Submit
  // =====================================================================

  Future<IceRinkSubmitResult> submit() async {
    if (_isSubmitting) return const IceRinkSubmitResult(false, 'Submitting…');
    final missing = missingFinalFields();
    if (missing.isNotEmpty) {
      return IceRinkSubmitResult(false, 'Please fill: ${missing.join(', ')}.');
    }
    final id = _inspectionId;
    if (id == null) {
      return const IceRinkSubmitResult(false, 'Inspection not saved yet.');
    }

    _isSubmitting = true;
    _notify();
    try {
      final token = await DBManager.instance.getAccessToken();
      if (token == null || token.trim().isEmpty) {
        return const IceRinkSubmitResult(
            false, 'Session expired. Please log in again.');
      }

      await flushAnswers();
      await _saveAirSamples();
      await _saveFinal();

      // ---- API 1 – skipped on retry if it already succeeded ----
      if (_serverInspectionId == null) {
        final inspection =
            await DBManager.instance.getIceRinkInspectionById(id);
        if (inspection == null) {
          return const IceRinkSubmitResult(
              false, 'Saved inspection data not found.');
        }
        final request = IceRinkInspectionRequest.fromInspection(
          inspection,
          inspectorId: realInspectorId!,
          inspectorSignBase64: await _signatureBase64(_inspectorSignPath),
          personInChargeSignBase64: await _signatureBase64(_picSignPath),
        );
        _logPayload('POST ${URLConstants.iceRinkInspection}', request.toJson());

        final result = await _repo.submitInspection(request, token: token);
        if (!result.isSuccess) {
          return IceRinkSubmitResult(
              false, result.error ?? 'Submission failed.');
        }
        _serverInspectionId = result.data;
        await DBManager.instance
            .setIceRinkServerInspectionId(id, result.data!);
      }

      // ---- API 2 – one request per answered item not yet sent ----
      final answers = (await DBManager.instance.getIceRinkAnswers(id))
          .where((a) => !a.uploaded && !a.isEmpty)
          .toList();

      for (var n = 0; n < answers.length; n++) {
        final a = answers[n];
        final req = IceRinkInspectionItemRequest.fromAnswer(
          a,
          _serverInspectionId!,
          images: await _photosJpeg(a),
        );
        _logPayload(
          'POST ${URLConstants.iceRinkItemListSubmit} '
          '(item ${n + 1}/${answers.length})',
          req.toLog(),
        );
        final r = await _repo.submitItem(item: req, token: token);
        if (!r.isSuccess) {
          return IceRinkSubmitResult(
            false,
            'Inspection saved, but items failed: '
            '${(r.error ?? '').trim().replaceAll(RegExp(r'\.+$'), '')}. '
            'Tap Submit to retry.',
          );
        }
        // Not sent again when Submit is tapped after a later failure.
        await DBManager.instance.markIceRinkAnswersUploaded(id, [a]);
      }

      // ---- Everything is on the server → remove it from Incomplete ----
      _completed = true;
      for (final t in _timers.values) {
        t.cancel();
      }
      _timers.clear();
      _airTimer?.cancel();
      _finalTimer?.cancel();
      try {
        await DBManager.instance.deleteIceRinkInspection(id);
      } catch (e) {
        debugPrint('❌ Delete local ice rink inspection error: $e');
      }
      return const IceRinkSubmitResult(
          true, 'Inspection submitted successfully.');
    } catch (e, st) {
      debugPrint('❌ Submit ice rink inspection error: $e\n$st');
      return const IceRinkSubmitResult(
          false, 'Could not submit the inspection.');
    } finally {
      _isSubmitting = false;
      _notify();
    }
  }

  // ---------------- Base64 for the server (compressed) ----------------

  /// Compressed JPEG bytes of a stored photo (null = no photo).
  Future<Uint8List?> _photoJpeg(String? relative) async {
    final path = fileOf(relative);
    if (path == null) return null;
    try {
      final bytes = await FlutterImageCompress.compressWithFile(
        path,
        minWidth: _kUploadPhotoMaxSide,
        minHeight: _kUploadPhotoMaxSide,
        quality: _kUploadPhotoQuality,
        format: CompressFormat.jpeg,
        keepExif: false,
      );
      if (bytes != null && bytes.isNotEmpty) return bytes;
    } catch (e) {
      debugPrint('❌ Compress ice rink photo error: $e');
    }
    try {
      return await File(path).readAsBytes();
    } catch (_) {
      return null;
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
      debugPrint('❌ Compress ice rink signature error: $e');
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

  /// One entry per slot (image, image1, image2, image3); null = empty.
  Future<List<Uint8List?>> _photosJpeg(IceRinkAnswerModel a) async => [
        for (var i = 0; i < IceRinkInspectionItemRequest.imageKeys.length; i++)
          await _photoJpeg(i < a.photos.length ? a.photos[i] : null),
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

  Future<Uint8List> buildReport(IceRinkEstablishmentFields f) async {
    // Photos of every item, read from the inspection folder.
    final photos = <int, List<Uint8List>>{};
    for (final e in _answers.entries) {
      final list = <Uint8List>[];
      for (final path in e.value.photos) {
        final bytes = await _readFile(path);
        if (bytes != null && bytes.isNotEmpty) list.add(bytes);
      }
      if (list.isNotEmpty) photos[e.key] = list;
    }

    return IceRinkReportPdf.build(IceRinkReportData(
      inspectionDate: IceRinkReportPdf.usDate(f.inspectionDate),
      inspectedBy: selectedInspectorName,
      nameOfRink: f.nameOfRink.trim(),
      street: f.street.trim(),
      city: f.city.trim(),
      state: f.state.trim(),
      zip: f.zip.trim(),
      contact: f.contact.trim(),
      telephoneNumber: f.telephoneNumber.trim(),
      faxNumber: f.faxNumber.trim(),
      sections: _sections,
      answers: {
        for (final e in _answers.entries)
          if (e.value.hasStatus) e.key: e.value.status!.trim(),
      },
      photos: photos,
      comments: {
        for (final e in _answers.entries)
          if (e.value.comment.trim().isNotEmpty) e.key: e.value.comment.trim(),
      },
      resurfacingPrior: f.resurfacingPrior.trim(),
      resurfacingPerDay: f.resurfacingPerDay.trim(),
      weekdays: f.weekdays,
      supply: f.supply,
      supplyCapacity: f.supplyCapacity.trim(),
      exhaust: f.exhaust,
      exhaustCapacity: f.exhaustCapacity.trim(),
      squareFeet: f.squareFeet.trim(),
      ceilingHeight: f.ceilingHeight.trim(),
      airSamples: Map<String, IceRinkAirSample>.from(_airSamples),
      inspectorName: selectedInspectorName,
      inspectorSignature: await _readFile(_inspectorSignPath),
      inspectorSignDate: IceRinkReportPdf.usDate(_inspectorSignDate),
      personInChargeName: _picName.trim(),
      personInChargeSignature: await _readFile(_picSignPath),
      personInChargeSignDate: IceRinkReportPdf.usDate(_picSignDate),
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
      _saveAirSamples();
      _saveFinal();
    }
    for (final t in _timers.values) {
      t.cancel();
    }
    _airTimer?.cancel();
    _finalTimer?.cancel();
    _disposed = true;
    super.dispose();
  }
}
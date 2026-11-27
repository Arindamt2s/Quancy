import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;

import 'package:quincy/API/RodentRepository.dart';
import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/HTTPS/apiConstants.dart';
import 'package:quincy/Inspections/Rodent/Database/RodentDB.dart';
import 'package:quincy/Inspections/Rodent/Model/RodentModels.dart';
import 'package:quincy/Inspections/Rodent/Model/RodentSubmitModels.dart';
import 'package:quincy/Inspections/Rodent/ViewModel/RodentDataViewModel.dart';
import 'package:quincy/Inspector/Model/InspectorModel.dart';
import 'package:quincy/Inspector/ViewModel/InspectorViewModel.dart';
import 'package:quincy/Login/ViewModel/LoginViewModel.dart';
import 'package:quincy/PDF/RodentReportPdf.dart';

/// Where the inspection was started from.
enum RodentEntryMode { newInspection, incomplete }

// Only the copy sent to the server is compressed and base64 encoded.
const _kUploadPhotoMaxSide = 1024;
const _kUploadPhotoQuality = 55;
const _kUploadSignWidth = 600;
const _kUploadSignHeight = 300;

/// true → print the full base64 of photos / signatures (very long!).
const _kLogFullBase64 = false;

/// Establishment tab values, as typed (the View owns the text controllers).
class RodentEstablishmentFields {
  final String establishmentType;
  final String establishmentAddress;
  final DateTime? dateOfComplaint;
  final String natureOfComplaint;
  final DateTime? dateOfInspection;
  final String complainantName;
  final String phone;

  const RodentEstablishmentFields({
    this.establishmentType = '',
    this.establishmentAddress = '',
    this.dateOfComplaint,
    this.natureOfComplaint = '',
    this.dateOfInspection,
    this.complainantName = '',
    this.phone = '',
  });
}

/// What the inspector entered for one item.
class RodentAnswerDraft {
  RodentAnswerDraft({required this.sectionId, required this.itemId});

  final int sectionId;
  final int itemId;
  String? status; // RodentAnswerModel.yes / .no
  String comment = '';
  String? photo; // RELATIVE path
  bool uploaded = false;

  factory RodentAnswerDraft.fromModel(RodentAnswerModel m) =>
      RodentAnswerDraft(sectionId: m.sectionId, itemId: m.itemId)
        ..status = m.status
        ..comment = m.comment
        ..photo = m.photo
        ..uploaded = m.uploaded;

  RodentAnswerModel toModel(String inspectionId) => RodentAnswerModel(
        inspectionId: inspectionId,
        sectionId: sectionId,
        itemId: itemId,
        status: status,
        comment: comment,
        photo: photo,
        uploaded: uploaded,
      );
}

class RodentSubmitResult {
  final bool success;
  final String message;
  const RodentSubmitResult(this.success, this.message);
}

/// State + logic of the Rodent inspection form (4 tabs). The View only
/// draws it and owns the text controllers.
class RodentInspectionFormViewModel extends ChangeNotifier {
  RodentInspectionFormViewModel({
    required this.mode,
    String? inspectionId,
    RodentScheduleModel? schedule,
    RodentRepository? repository,
  })  : _inspectionId = inspectionId,
        _openedSchedule = schedule,
        _repo = repository ?? RodentRepository();

  final RodentEntryMode mode;

  /// Schedule tapped in the Schedule list (null when opened from New).
  final RodentScheduleModel? _openedSchedule;

  /// Opened from the Schedule list → complaint / schedule are fixed.
  bool get fromSchedule => _openedSchedule != null;
  final RodentRepository _repo;

  bool get isNew => mode == RodentEntryMode.newInspection;

  // ---------------- State ----------------
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isSubmitting = false;
  bool _isDownloading = false;
  bool _completed = false; // submitted + deleted locally
  bool _disposed = false;

  int? _userId;
  String? _inspectionId;
  int? _serverInspectionId;
  RodentInspectionModel? _saved;
  int _maxReachedStep = 0;
  String _baseDir = '';

  // Establishment: complaint
  bool _withComplaint = true;
  List<RodentComplaintModel> _complaints = [];
  RodentComplaintModel? _complaint;
  RodentScheduleModel? _schedule;
  int? _complaintId;
  int? _scheduleId;
  String _complaintNumber = '';

  // Inspectors
  List<InspectorModel> _inspectors = [];
  int? _selectedInspectorId;

  // Inspection form
  List<RodentSectionModel> _sections = [];
  final Map<int, RodentAnswerDraft> _answers = {};
  final Set<int> _dirty = {};
  final Map<int, Timer> _timers = {};

  // Final Submit
  String _arsScore = '';
  String _notes = '';
  String _lat = '';
  String _long = '';
  String _baiting = '';
  String? _signPath; // relative
  Timer? _finalTimer;

  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  bool get isSubmitting => _isSubmitting;
  bool get isDownloading => _isDownloading;
  bool get completed => _completed;
  int? get userId => _userId;
  String? get inspectionId => _inspectionId;
  RodentInspectionModel? get saved => _saved;
  int get maxReachedStep => _maxReachedStep;

  bool get withComplaint => _withComplaint;
  List<RodentComplaintModel> get complaints => _complaints;
  RodentComplaintModel? get complaint => _complaint;
  RodentScheduleModel? get schedule => _schedule;
  int? get scheduleId => _scheduleId;
  String get complaintNumber => _complaintNumber;

  /// Complaint fields come from the server and stay read-only.
  bool get fieldsLocked => _withComplaint && _complaintId != null;

  List<InspectorModel> get inspectors => _inspectors;
  int? get selectedInspectorId => _selectedInspectorId;
  List<RodentSectionModel> get sections => _sections;

  String get arsScore => _arsScore;
  String get notes => _notes;
  String get lat => _lat;
  String get long => _long;
  String get baiting => _baiting;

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
    _baseDir = await RodentDB.fileBaseDir();

    await _loadInspectors(
      inspectorVM: inspectorVM,
      firstName: user?.firstName ?? '',
      lastName: user?.lastName ?? '',
    );

    try {
      _complaints = await RodentDB.getComplaints();
      _sections = await RodentDB.getChecklist();
    } catch (e) {
      debugPrint('❌ Load rodent data error: $e');
    }

    // Nothing saved yet → try to download it now (needs internet).
    if (_complaints.isEmpty || _sections.isEmpty) {
      await downloadData(notify: false);
    }

    final opened = _openedSchedule;
    if (isNew && opened != null) await _applySchedule(opened);

    if (!isNew && _inspectionId != null) {
      final s = await RodentDB.getInspectionById(_inspectionId!);
      if (s != null) await _applySaved(s);
      try {
        final list = await RodentDB.getAnswers(_inspectionId!);
        _answers
          ..clear()
          ..addEntries(
              list.map((m) => MapEntry(m.itemId, RodentAnswerDraft.fromModel(m))));
      } catch (e) {
        debugPrint('❌ Load rodent answers error: $e');
      }
    }

    _isLoading = false;
    _notify();
  }

  /// Downloads complaints, schedules and the checklist (Download button and
  /// first start). Returns true when everything was downloaded.
  Future<bool> downloadData({bool notify = true}) async {
    if (_isDownloading) return false;
    _isDownloading = true;
    if (notify) _notify();
    final vm = RodentDataViewModel(repository: _repo);
    try {
      final ok = await vm.sync();
      _complaints = await RodentDB.getComplaints();
      _sections = await RodentDB.getChecklist();
      return ok;
    } catch (e) {
      debugPrint('❌ Download rodent data error: $e');
      return false;
    } finally {
      vm.dispose();
      _isDownloading = false;
      if (notify) _notify();
    }
  }

  Future<void> _applySaved(RodentInspectionModel s) async {
    _saved = s;
    _inspectionId = s.inspectionId;
    _serverInspectionId = s.serverInspectionId;
    _withComplaint = s.withComplaint;
    _complaintId = s.complaintId;
    _scheduleId = s.scheduleId;
    _complaintNumber = s.complaintNumber;
    if (s.complaintId != null) {
      _complaint = await RodentDB.getComplaintById(s.complaintId!);
    }
    _arsScore = s.totalArsScore;
    _notes = s.notes;
    _lat = s.lat;
    _long = s.long;
    _baiting = s.baiting;
    _signPath = s.inspectorSignPath;
    _maxReachedStep = s.currentStep.clamp(0, 3);
    _restoreInspector(id: s.inspectorId, name: s.inspectorName);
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
    _selectedInspectorId = null; // must be chosen (or comes from the complaint)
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
      RodentDB.saveInspector(insp, realInspectorId, selectedInspectorName)
          .catchError((e) => debugPrint('❌ Save inspector error: $e'));
    }
  }

  // =====================================================================
  // Establishment: complaint
  // =====================================================================

  /// Complaints whose number / complainant / address contain [query]
  /// (dropdown under "Complainant Number").
  List<RodentComplaintModel> searchComplaints(String query) {
    final q = query.trim().toLowerCase();
    return q.isEmpty
        ? _complaints
        : _complaints.where((c) => c.matches(q)).toList();
  }

  void setWithComplaint(bool value) {
    if (fromSchedule || _withComplaint == value) return;
    _withComplaint = value;
    if (!value) {
      _complaint = null;
      _schedule = null;
      _complaintId = null;
      _scheduleId = null;
      _complaintNumber = '';
    }
    _notify();
  }

  /// Picks a complaint and finds its schedule (complaint.id ==
  /// schedule.complaint_id → schedule_id). The inspector is preselected
  /// from the complaint ("investigated_by") or the schedule.
  Future<void> selectComplaint(RodentComplaintModel c) async {
    _complaint = c;
    _complaintId = c.id;
    _complaintNumber = c.label;
    try {
      _schedule = await RodentDB.getScheduleForComplaint(c.id);
    } catch (e) {
      debugPrint('❌ Find rodent schedule error: $e');
      _schedule = null;
    }
    _scheduleId = _schedule?.id;
    final inspector = c.investigatedBy ?? _schedule?.inspectorId;
    if (inspector != null && inspector > 0) _restoreInspector(id: inspector);
    _notify();
  }

  /// Schedule list → details: the tapped schedule decides schedule_id and
  /// its complaint (schedule.complaint_id → complaint.id) fills the
  /// Establishment tab.
  Future<void> _applySchedule(RodentScheduleModel s) async {
    RodentComplaintModel? downloaded;
    final cid = s.complaintId;
    if (cid != null) {
      try {
        downloaded = await RodentDB.getComplaintById(cid);
      } catch (e) {
        debugPrint('❌ Find rodent complaint error: $e');
      }
    }
    final c = s.complaintOr(downloaded);
    _withComplaint = true;
    _complaint = c;
    _complaintId = c.id;
    _complaintNumber = c.label;
    _schedule = s;
    _scheduleId = s.id;
    final inspector = s.inspectorId ?? c.investigatedBy;
    if (inspector != null && inspector > 0) _restoreInspector(id: inspector);
  }

  void clearComplaint() {
    if (fromSchedule) return;
    _complaint = null;
    _schedule = null;
    _complaintId = null;
    _scheduleId = null;
    _complaintNumber = '';
    _notify();
  }

  // =====================================================================
  // Establishment: save
  // =====================================================================

  static String dbDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  Future<bool> saveEstablishment(
    RodentEstablishmentFields f, {
    required int nextStep,
  }) async {
    if (_userId == null || f.dateOfInspection == null || _completed) {
      return false;
    }
    _inspectionId ??= RodentInspectionModel.generateId(_userId!);
    final step = nextStep > _maxReachedStep ? nextStep : _maxReachedStep;

    final model = RodentInspectionModel(
      inspectionId: _inspectionId!,
      userId: _userId!,
      withComplaint: _withComplaint,
      complaintId: _withComplaint ? _complaintId : null,
      scheduleId: _withComplaint ? _scheduleId : null,
      complaintNumber: _withComplaint ? _complaintNumber : '',
      establishmentType: f.establishmentType,
      establishmentAddress: f.establishmentAddress.trim(),
      dateOfComplaint:
          f.dateOfComplaint == null ? '' : dbDate(f.dateOfComplaint!),
      natureOfComplaint: f.natureOfComplaint.trim(),
      dateOfInspection: dbDate(f.dateOfInspection!),
      inspectorId: realInspectorId,
      inspectorName: selectedInspectorName,
      complainantName: f.complainantName.trim(),
      phone: f.phone.trim(),
      currentStep: step,
    );

    _isSaving = true;
    _notify();
    try {
      await RodentDB.saveInspection(model);
      _maxReachedStep = step;
      return true;
    } catch (e) {
      debugPrint('❌ Save rodent inspection error: $e');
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
    if (id != null && !_completed) await RodentDB.updateStep(id, step);
  }

  // =====================================================================
  // Inspection Form: answers
  // =====================================================================

  RodentAnswerDraft? answer(int itemId) => _answers[itemId];

  RodentAnswerDraft _draft(int sectionId, int itemId) =>
      _answers.putIfAbsent(
          itemId, () => RodentAnswerDraft(sectionId: sectionId, itemId: itemId));

  /// Absolute path of a stored (relative) file, for Image.file.
  String? fileOf(String? relative) {
    if (relative == null || relative.isEmpty) return null;
    final full = p.isAbsolute(relative) ? relative : p.join(_baseDir, relative);
    return File(full).existsSync() ? full : null;
  }

  int answeredIn(RodentSectionModel s) =>
      s.items.where((i) => _answers[i.id]?.status != null).length;

  int get totalQuestions => _sections.fold(0, (n, s) => n + s.items.length);

  int get answeredQuestions => _sections.fold(0, (n, s) => n + answeredIn(s));

  /// Tap to select, tap again to clear.
  void toggleStatus(int sectionId, int itemId, String code) {
    final a = _draft(sectionId, itemId);
    a.status = a.status == code ? null : code;
    a.uploaded = false;
    _notify();
    _persist(a, immediate: true);
  }

  void setComment(int sectionId, int itemId, String text) {
    final a = _draft(sectionId, itemId);
    if (a.comment == text) return;
    a.comment = text;
    a.uploaded = false;
    _persist(a); // debounced, no rebuild needed
  }

  /// Marks every unanswered item of [s] as ✓.
  int markRemainingYes(RodentSectionModel s) {
    var n = 0;
    for (final item in s.items) {
      final a = _draft(s.id, item.id);
      if (a.status != null) continue;
      a.status = RodentAnswerModel.yes;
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

  void _persist(RodentAnswerDraft a, {bool immediate = false}) {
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
      await RodentDB.saveAnswers(models);
    } catch (e) {
      debugPrint('❌ Save rodent answers error: $e');
    }
  }

  // ---------------- Photo (one per item) ----------------

  Future<String?> setPhoto({
    required int sectionId,
    required int itemId,
    required String sourcePath,
  }) async {
    final id = _inspectionId;
    if (id == null) return 'Save the Establishment tab first.';
    try {
      final rel = await RodentDB.storePhoto(
          inspectionId: id, itemId: itemId, sourcePath: sourcePath);
      final a = _draft(sectionId, itemId);
      final old = a.photo;
      a.photo = rel;
      a.uploaded = false;
      _notify();
      _persist(a, immediate: true);
      await RodentDB.deleteFile(old);
      return null;
    } catch (e) {
      debugPrint('❌ Add rodent photo error: $e');
      return 'Could not add the photo.';
    }
  }

  Future<void> removePhoto(int sectionId, int itemId) async {
    final a = _draft(sectionId, itemId);
    final old = a.photo;
    a.photo = null;
    a.uploaded = false;
    _notify();
    _persist(a, immediate: true);
    await RodentDB.deleteFile(old);
  }

  // =====================================================================
  // Final Submit
  // =====================================================================

  String? get signatureFile => fileOf(_signPath);

  /// Text fields: saved 600 ms after the last keystroke (no rebuild).
  void setArsScore(String v) => _setFinalText(() => _arsScore = v);
  void setNotes(String v) => _setFinalText(() => _notes = v);
  void setLat(String v) => _setFinalText(() => _lat = v);
  void setLong(String v) => _setFinalText(() => _long = v);

  void _setFinalText(void Function() change) {
    change();
    _finalTimer?.cancel();
    _finalTimer = Timer(const Duration(milliseconds: 600), _saveFinal);
  }

  void setBaiting(String? value) {
    _baiting = value ?? '';
    _notify();
    _saveFinal();
  }

  Future<String?> setSignature(Uint8List png) async {
    final id = _inspectionId;
    if (id == null) return 'Save the Establishment tab first.';
    try {
      final rel = await RodentDB.storeSignature(inspectionId: id, bytes: png);
      final old = _signPath;
      _signPath = rel;
      _notify();
      await _saveFinal();
      if (old != null && old != rel) await RodentDB.deleteFile(old);
      return null;
    } catch (e) {
      debugPrint('❌ Save rodent signature error: $e');
      return 'Could not save the signature.';
    }
  }

  Future<void> clearSignature() async {
    final old = _signPath;
    _signPath = null;
    _notify();
    await _saveFinal();
    await RodentDB.deleteFile(old);
  }

  Future<void> _saveFinal() async {
    _finalTimer?.cancel();
    final id = _inspectionId;
    if (id == null || _completed) return;
    try {
      await RodentDB.saveFinalSubmit(
        id,
        totalArsScore: _arsScore.trim(),
        notes: _notes.trim(),
        lat: _lat.trim(),
        long: _long.trim(),
        baiting: _baiting,
        inspectorSignPath: _signPath,
      );
    } catch (e) {
      debugPrint('❌ Save rodent final submit error: $e');
    }
  }

  /// Required Final Submit values that are still missing.
  List<String> missingFinalFields() => [
        if (realInspectorId == null) 'Inspector',
        if (signatureFile == null) 'Inspector signature',
      ];

  // =====================================================================
  // Submit
  // =====================================================================

  Future<RodentSubmitResult> submit() async {
    if (_isSubmitting) return const RodentSubmitResult(false, 'Submitting…');
    final missing = missingFinalFields();
    if (missing.isNotEmpty) {
      return RodentSubmitResult(false, 'Please fill: ${missing.join(', ')}.');
    }
    final id = _inspectionId;
    if (id == null) {
      return const RodentSubmitResult(false, 'Inspection not saved yet.');
    }

    _isSubmitting = true;
    _notify();
    try {
      final token = await DBManager.instance.getAccessToken();
      if (token == null || token.trim().isEmpty) {
        return const RodentSubmitResult(
            false, 'Session expired. Please log in again.');
      }

      await flushAnswers();
      await _saveFinal();

      // ---- API 1 – skipped on retry if it already succeeded ----
      if (_serverInspectionId == null) {
        final inspection = await RodentDB.getInspectionById(id);
        if (inspection == null) {
          return const RodentSubmitResult(
              false, 'Saved inspection data not found.');
        }
        final request = RodentInspectionRequest.fromInspection(
          inspection,
          inspectorId: realInspectorId!,
          // schedule_id = id of the selected complaint number
          // (CR-000009 → 9); 0 without a complaint.
          scheduleId:
              inspection.withComplaint ? (inspection.complaintId ?? 0) : 0,
          inspectorSignBase64: await _signatureBase64(_signPath),
        );
        _logPayload('POST ${URLConstants.rodentInspection}', request.toJson());

        final result = await _repo.submitInspection(request, token: token);
        if (!result.isSuccess) {
          return RodentSubmitResult(false, result.error ?? 'Submission failed.');
        }
        _serverInspectionId = result.data;
        await RodentDB.setServerInspectionId(id, result.data!);
      }

      // ---- API 2 – items not sent yet ----
      final answers = (await RodentDB.getAnswers(id))
          .where((a) => !a.uploaded)
          .toList();
      final requests = <RodentInspectionItemRequest>[];
      for (final a in answers) {
        final req = RodentInspectionItemRequest.fromAnswer(
          a,
          _serverInspectionId!,
          imageBase64: await _photoBase64(a.photo),
        );
        if (req.hasData) requests.add(req);
      }

      final batches = RodentRepository.batchItems(requests);
      for (var b = 0; b < batches.length; b++) {
        final batch = batches[b];
        _logPayload(
          'POST ${URLConstants.rodentItemListSubmit} '
          '(batch ${b + 1}/${batches.length}, ${batch.length} items)',
          RodentRepository.buildItemsBody(batch),
        );
        final r = await _repo.submitItems(items: batch, token: token);
        if (!r.isSuccess) {
          return RodentSubmitResult(
            false,
            'Inspection saved, but items failed: ${r.error}. '
            'Tap Submit to retry.',
          );
        }
        await RodentDB.markAnswersUploaded(
            id, [for (final req in batch) req.itemId]);
      }

      // ---- Everything is on the server → remove it from Incomplete ----
      _completed = true;
      for (final t in _timers.values) {
        t.cancel();
      }
      _timers.clear();
      _finalTimer?.cancel();
      try {
        await RodentDB.deleteInspection(id);
      } catch (e) {
        debugPrint('❌ Delete local rodent inspection error: $e');
      }
      return const RodentSubmitResult(true, 'Inspection submitted successfully.');
    } catch (e, st) {
      debugPrint('❌ Submit rodent inspection error: $e\n$st');
      return const RodentSubmitResult(false, 'Could not submit the inspection.');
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
      debugPrint('❌ Compress rodent photo error: $e');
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
      debugPrint('❌ Compress rodent signature error: $e');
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

  Future<Uint8List> buildReport(RodentEstablishmentFields f) async {
    await _saveFinal();
    return RodentReportPdf.build(RodentReportData(
      establishmentType: f.establishmentType,
      address: f.establishmentAddress.trim(),
      dateOfComplaint: RodentReportPdf.usDate(f.dateOfComplaint),
      natureOfComplaint: f.natureOfComplaint.trim(),
      dateOfInspection: RodentReportPdf.usDate(f.dateOfInspection),
      complainantName: f.complainantName.trim(),
      phone: f.phone.trim(),
      inspectorName: selectedInspectorName,
      sections: _sections,
      answers: {
        for (final e in _answers.entries)
          e.key: RodentReportAnswer(
            status: e.value.status,
            comment: e.value.comment.trim(),
          ),
      },
      totalArsScore: _arsScore.trim(),
      notes: _notes.trim(),
      lat: _lat.trim(),
      long: _long.trim(),
      baiting: _baiting,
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
    _finalTimer?.cancel();
    _disposed = true;
    super.dispose();
  }
}

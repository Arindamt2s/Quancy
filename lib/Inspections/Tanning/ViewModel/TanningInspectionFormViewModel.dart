import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;

import 'package:quincy/API/TanningRepository.dart';
import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/HTTPS/apiConstants.dart';
import 'package:quincy/Inspections/Tanning/Model/TanningAnswerModel.dart';
import 'package:quincy/Inspections/Tanning/Model/TanningChecklistModels.dart';
import 'package:quincy/Inspections/Tanning/Model/TanningInspectionModel.dart';
import 'package:quincy/Inspections/Tanning/Model/TanningPermitModel.dart';
import 'package:quincy/Inspections/Tanning/Model/TanningSubmitModels.dart';
import 'package:quincy/Inspections/Tanning/ViewModel/TanningChecklistViewModel.dart';
import 'package:quincy/Inspector/Model/InspectorModel.dart';
import 'package:quincy/Inspector/ViewModel/InspectorViewModel.dart';
import 'package:quincy/Login/ViewModel/LoginViewModel.dart';
import 'package:quincy/PDF/TanningReportPdf.dart';

/// Where the inspection was started from.
enum TanningEntryMode { newInspection, incomplete }

// The database keeps file paths. Only the copy sent to the server is
// compressed and base64 encoded.
const _kUploadPhotoMaxSide = 1024;
const _kUploadPhotoQuality = 55;
const _kUploadSignWidth = 600;
const _kUploadSignHeight = 300;

/// true → print the full base64 of photos / signatures (very long!).
const _kLogFullBase64 = false;

/// Establishment tab values, as typed (the View owns the text controllers).
class TanningEstablishmentFields {
  final String permitNumber;
  final String establishmentName;
  final String address;
  final String personInCharge;
  final String phone;
  final DateTime? inspectionDate;
  final String tanningDevices;
  final int? purposeId;

  const TanningEstablishmentFields({
    this.permitNumber = '',
    this.establishmentName = '',
    this.address = '',
    this.personInCharge = '',
    this.phone = '',
    this.inspectionDate,
    this.tanningDevices = '',
    this.purposeId,
  });
}

/// What the inspector entered for one item.
class TanningAnswerDraft {
  TanningAnswerDraft({required this.itemId});

  final int itemId;
  String? status; // TanningAnswerModel.yes / .no
  String comment = '';
  bool uploaded = false;

  /// RELATIVE file paths, one per photo slot.
  final List<String?> photos =
      List<String?>.filled(TanningAnswerModel.photoSlots, null);

  factory TanningAnswerDraft.fromModel(TanningAnswerModel m) {
    final a = TanningAnswerDraft(itemId: m.itemId)
      ..status = m.status
      ..comment = m.comment
      ..uploaded = m.uploaded;
    for (var i = 0; i < a.photos.length && i < m.photos.length; i++) {
      a.photos[i] = m.photos[i];
    }
    return a;
  }

  TanningAnswerModel toModel(String inspectionId) => TanningAnswerModel(
        inspectionId: inspectionId,
        itemId: itemId,
        status: status,
        comment: comment,
        photos: List<String?>.from(photos),
        uploaded: uploaded,
      );
}

class TanningSubmitResult {
  final bool success;
  final String message;
  const TanningSubmitResult(this.success, this.message);
}

/// State + logic of the Tanning inspection form (4 tabs). The View only
/// draws it and owns the text controllers of the Establishment tab.
class TanningInspectionFormViewModel extends ChangeNotifier {
  TanningInspectionFormViewModel({
    required this.mode,
    TanningPermitModel? permit,
    int? permitId,
    int? scheduleId,
    String? inspectionId,
    TanningRepository? repository,
  })  : _permit = permit,
        _permitId = permitId ?? permit?.id,
        _scheduleId = scheduleId,
        _inspectionId = inspectionId,
        _repo = repository ?? TanningRepository();

  final TanningEntryMode mode;
  final TanningRepository _repo;

  bool get isNew => mode == TanningEntryMode.newInspection;

  // ---------------- State ----------------
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isSubmitting = false;
  bool _completed = false; // submitted + deleted locally
  bool _disposed = false;

  int? _userId;
  TanningPermitModel? _permit;
  int? _permitId;
  int? _scheduleId;
  String? _inspectionId;
  int? _serverInspectionId;
  TanningInspectionModel? _saved;
  int _maxReachedStep = 0;

  List<InspectorModel> _inspectors = [];
  int? _selectedInspectorId;

  List<TanningItemModel> _items = [];
  final Map<int, TanningAnswerDraft> _answers = {};
  final Set<int> _dirty = {};
  final Map<int, Timer> _timers = {};

  DateTime? _reinspectionDate;
  DateTime? _signDate;
  String? _inspectorSignPath; // relative
  String? _picSignPath; // relative – person in charge
  String _baseDir = '';

  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  bool get isSubmitting => _isSubmitting;
  bool get completed => _completed;
  int? get userId => _userId;
  TanningPermitModel? get permit => _permit;
  int? get permitId => _permitId;
  String? get inspectionId => _inspectionId;
  TanningInspectionModel? get saved => _saved;
  int get maxReachedStep => _maxReachedStep;
  List<InspectorModel> get inspectors => _inspectors;
  int? get selectedInspectorId => _selectedInspectorId;
  List<TanningItemModel> get items => _items;
  DateTime? get reinspectionDate => _reinspectionDate;
  DateTime? get signDate => _signDate;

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
    _baseDir = await DBManager.instance.tanningInspectionFileBaseDir();

    await _loadInspectors(
      inspectorVM: inspectorVM,
      firstName: user?.firstName ?? '',
      lastName: user?.lastName ?? '',
    );

    if (isNew) {
      if (_permit == null && _permitId != null) {
        _permit = await DBManager.instance.getTanningPermitById(_permitId!);
      }
    } else if (_inspectionId != null) {
      final s = await DBManager.instance.getTanningInspectionById(_inspectionId!);
      if (s != null) _applySaved(s);
    }

    _items = await _loadChecklist();

    if (_inspectionId != null) {
      try {
        final list = await DBManager.instance.getTanningAnswers(_inspectionId!);
        _answers
          ..clear()
          ..addEntries(
              list.map((m) => MapEntry(m.itemId, TanningAnswerDraft.fromModel(m))));
      } catch (e) {
        debugPrint('❌ Load tanning answers error: $e');
      }
    }

    _isLoading = false;
    _notify();
  }

  Future<List<TanningItemModel>> _loadChecklist() async {
    final vm = TanningChecklistViewModel(repository: _repo);
    try {
      var list = await vm.loadChecklist();
      // Nothing saved yet → try to download it now (needs internet).
      if (list.isEmpty && await vm.sync()) list = vm.items;
      return list;
    } catch (e) {
      debugPrint('❌ Load tanning checklist error: $e');
      return [];
    } finally {
      vm.dispose();
    }
  }

  /// Reloads the checklist from the API (button on the empty Form tab).
  Future<bool> downloadChecklist() async {
    final vm = TanningChecklistViewModel(repository: _repo);
    try {
      final ok = await vm.sync();
      if (ok) {
        _items = vm.items;
        _notify();
      }
      return ok;
    } finally {
      vm.dispose();
    }
  }

  void _applySaved(TanningInspectionModel s) {
    _saved = s;
    _inspectionId = s.inspectionId;
    _permitId = s.permitId;
    _scheduleId = s.scheduleId;
    _serverInspectionId = s.serverInspectionId;
    _reinspectionDate = DateTime.tryParse(s.reinspectionDate);
    _signDate = DateTime.tryParse(s.signDate);
    _inspectorSignPath = s.inspectorSignPath;
    _picSignPath = s.personInChargeSignPath;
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
      DBManager.instance
          .saveTanningInspector(insp, realInspectorId, selectedInspectorName)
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
    TanningEstablishmentFields f, {
    required int nextStep,
  }) async {
    if (_userId == null || f.inspectionDate == null || _completed) {
      return false;
    }
    _inspectionId ??= TanningInspectionModel.generateId(_userId!);
    final step = nextStep > _maxReachedStep ? nextStep : _maxReachedStep;

    final model = TanningInspectionModel(
      inspectionId: _inspectionId!,
      userId: _userId!,
      permitId: _permitId,
      scheduleId: _scheduleId,
      permitNumber: f.permitNumber.trim(),
      establishmentName: f.establishmentName.trim(),
      address: f.address.trim(),
      personInCharge: f.personInCharge.trim(),
      phone: f.phone.trim(),
      inspectionDate: dbDate(f.inspectionDate!),
      tanningDevices: f.tanningDevices.trim(),
      inspector: selectedInspectorName,
      inspectorId: realInspectorId,
      purposeId: f.purposeId,
      currentStep: step,
    );

    _isSaving = true;
    _notify();
    try {
      await DBManager.instance.saveTanningInspection(model);
      _maxReachedStep = step;
      if (_signDate == null) {
        _signDate = f.inspectionDate;
        await _saveFinal();
      }
      return true;
    } catch (e) {
      debugPrint('❌ Save tanning inspection error: $e');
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
      await DBManager.instance.updateTanningInspectionStep(id, step);
    }
  }

  // =====================================================================
  // Inspection Form: answers
  // =====================================================================

  TanningAnswerDraft? answer(int itemId) => _answers[itemId];

  TanningAnswerDraft _draft(int itemId) =>
      _answers.putIfAbsent(itemId, () => TanningAnswerDraft(itemId: itemId));

  /// Absolute path of a stored (relative) file, for Image.file.
  String? fileOf(String? relative) {
    if (relative == null || relative.isEmpty) return null;
    final full =
        p.isAbsolute(relative) ? relative : p.join(_baseDir, relative);
    return File(full).existsSync() ? full : null;
  }

  int get totalQuestions => _items.length;

  int get answeredQuestions =>
      _items.where((i) => _answers[i.id]?.status != null).length;

  int get violationCount => _items
      .where((i) => _answers[i.id]?.status == TanningAnswerModel.no)
      .length;

  /// Tap to select, tap again to clear.
  void toggleStatus(int itemId, String code) {
    final a = _draft(itemId);
    a.status = a.status == code ? null : code;
    a.uploaded = false;
    _notify();
    _persist(a, immediate: true);
  }

  void setComment(int itemId, String text) {
    final a = _draft(itemId);
    if (a.comment == text) return;
    a.comment = text;
    a.uploaded = false;
    _persist(a); // debounced, no rebuild needed
  }

  /// Marks every unanswered item as ✓.
  int markRemainingYes() {
    var n = 0;
    for (final item in _items) {
      final a = _draft(item.id);
      if (a.status != null) continue;
      a.status = TanningAnswerModel.yes;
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

  void _persist(TanningAnswerDraft a, {bool immediate = false}) {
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
      await DBManager.instance.saveTanningAnswers(models);
    } catch (e) {
      debugPrint('❌ Save tanning answers error: $e');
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
      final rel = await DBManager.instance.storeTanningPhoto(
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
      await DBManager.instance.deleteTanningFile(old);
      return null;
    } catch (e) {
      debugPrint('❌ Add tanning photo error: $e');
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
    await DBManager.instance.deleteTanningFile(old);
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

  void setSignDate(DateTime d) {
    _signDate = d;
    _notify();
    _saveFinal();
  }

  /// Saves a signature PNG. [personInCharge] = the "Person in charge" pad,
  /// otherwise the "Inspector" pad.
  Future<String?> setSignature(Uint8List png,
      {bool personInCharge = false}) async {
    final id = _inspectionId;
    if (id == null) return 'Save the Establishment tab first.';
    try {
      final rel = await DBManager.instance.storeTanningSignature(
        inspectionId: id,
        bytes: png,
        who: personInCharge ? 'pic' : 'inspector',
      );
      final old = personInCharge ? _picSignPath : _inspectorSignPath;
      if (personInCharge) {
        _picSignPath = rel;
      } else {
        _inspectorSignPath = rel;
      }
      _notify();
      await _saveFinal();
      if (old != null && old != rel) {
        await DBManager.instance.deleteTanningFile(old);
      }
      return null;
    } catch (e) {
      debugPrint('❌ Save tanning signature error: $e');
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
    await DBManager.instance.deleteTanningFile(old);
  }

  Future<void> _saveFinal() async {
    final id = _inspectionId;
    if (id == null || _completed) return;
    try {
      await DBManager.instance.saveTanningFinalSubmit(
        id,
        reinspectionDate:
            _reinspectionDate == null ? '' : dbDate(_reinspectionDate!),
        signDate: _signDate == null ? '' : dbDate(_signDate!),
        inspectorSignPath: _inspectorSignPath,
        personInChargeSignPath: _picSignPath,
      );
    } catch (e) {
      debugPrint('❌ Save tanning final submit error: $e');
    }
  }

  /// Required Final Submit values that are still missing. The person in
  /// charge signature is optional (they may refuse to sign).
  List<String> missingFinalFields() => [
        if (realInspectorId == null) 'Inspector',
        if (_signDate == null) 'Date',
        if (inspectorSignatureFile == null) 'Inspector signature',
      ];

  // =====================================================================
  // Submit
  // =====================================================================

  Future<TanningSubmitResult> submit() async {
    if (_isSubmitting) return const TanningSubmitResult(false, 'Submitting…');
    final missing = missingFinalFields();
    if (missing.isNotEmpty) {
      return TanningSubmitResult(false, 'Please fill: ${missing.join(', ')}.');
    }
    final id = _inspectionId;
    if (id == null) {
      return const TanningSubmitResult(false, 'Inspection not saved yet.');
    }

    _isSubmitting = true;
    _notify();
    try {
      final token = await DBManager.instance.getAccessToken();
      if (token == null || token.trim().isEmpty) {
        return const TanningSubmitResult(
            false, 'Session expired. Please log in again.');
      }

      await flushAnswers();
      await _saveFinal();

      // ---- API 1 – skipped on retry if it already succeeded ----
      if (_serverInspectionId == null) {
        final inspection = await DBManager.instance.getTanningInspectionById(id);
        if (inspection == null) {
          return const TanningSubmitResult(
              false, 'Saved inspection data not found.');
        }
        final scheduleId = inspection.scheduleId ??
            await DBManager.instance.getTanningScheduleIdForPermit(
                inspection.permitId, inspection.inspectionDate);

        final request = TanningInspectionRequest.fromInspection(
          inspection,
          inspectorId: realInspectorId!,
          scheduleId: scheduleId ?? 0,
          inspectorSignBase64: await _signatureBase64(_inspectorSignPath),
          personInChargeSignBase64: await _signatureBase64(_picSignPath),
        );
        _logPayload('POST ${URLConstants.tanningInspection}', request.toJson());

        final result = await _repo.submitInspection(request, token: token);
        if (!result.isSuccess) {
          return TanningSubmitResult(false, result.error ?? 'Submission failed.');
        }
        _serverInspectionId = result.data;
        await DBManager.instance.setTanningServerInspectionId(id, result.data!);
      }

      // ---- API 2 – one request per item not yet sent ----
      final answers = (await DBManager.instance.getTanningAnswers(id))
          .where((a) => !a.uploaded && (a.status ?? '').isNotEmpty)
          .toList();

      for (var n = 0; n < answers.length; n++) {
        final a = answers[n];
        final req = TanningInspectionItemRequest.fromAnswer(
          a,
          _serverInspectionId!,
          images: await _photosJpeg(a),
        );
        _logPayload(
          'POST ${URLConstants.tanningItemListSubmit} '
          '(item ${n + 1}/${answers.length})',
          req.toLog(),
        );
        final r = await _repo.submitItem(item: req, token: token);
        if (!r.isSuccess) {
          return TanningSubmitResult(
            false,
            'Inspection saved, but items failed: '
            '${(r.error ?? '').trim().replaceAll(RegExp(r'\.+$'), '')}. '
            'Tap Submit to retry.',
          );
        }
        // Not sent again when Submit is tapped after a later failure.
        await DBManager.instance.markTanningAnswersUploaded(id, [a]);
      }

      // ---- Everything is on the server → remove it from Incomplete ----
      _completed = true;
      for (final t in _timers.values) {
        t.cancel();
      }
      _timers.clear();
      try {
        await DBManager.instance.deleteTanningInspection(id);
      } catch (e) {
        debugPrint('❌ Delete local tanning inspection error: $e');
      }
      return const TanningSubmitResult(
          true, 'Inspection submitted successfully.');
    } catch (e, st) {
      debugPrint('❌ Submit tanning inspection error: $e\n$st');
      return const TanningSubmitResult(false, 'Could not submit the inspection.');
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
      debugPrint('❌ Compress tanning photo error: $e');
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
      debugPrint('❌ Compress tanning signature error: $e');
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
  Future<List<Uint8List?>> _photosJpeg(TanningAnswerModel a) async => [
        for (var i = 0; i < TanningInspectionItemRequest.imageKeys.length; i++)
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

  Future<Uint8List> buildReport(TanningEstablishmentFields f) async {
    final answers = <int, TanningReportAnswer>{};
    for (final e in _answers.entries) {
      final photos = <Uint8List>[];
      for (final path in e.value.photos) {
        final bytes = await _readFile(path);
        if (bytes != null) photos.add(bytes);
      }
      answers[e.key] = TanningReportAnswer(
        status: e.value.status,
        comment: e.value.comment.trim(),
        photos: photos,
      );
    }

    return TanningReportPdf.build(TanningReportData(
      establishmentName: f.establishmentName.trim(),
      address: f.address.trim(),
      personInCharge: f.personInCharge.trim(),
      phone: f.phone.trim(),
      inspectionDate: TanningReportPdf.usDate(f.inspectionDate),
      tanningDevices: f.tanningDevices.trim(),
      inspectedBy: selectedInspectorName,
      purposeId: f.purposeId,
      items: _items,
      answers: answers,
      reinspectionDate: TanningReportPdf.usDate(_reinspectionDate),
      signDate: TanningReportPdf.usDate(_signDate),
      inspectorSignature: await _readFile(_inspectorSignPath),
      personInChargeSignature: await _readFile(_picSignPath),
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
    _disposed = true;
    super.dispose();
  }
}
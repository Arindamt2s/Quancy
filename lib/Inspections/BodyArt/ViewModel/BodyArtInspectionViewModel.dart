import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';


import 'package:quincy/API/BodyArtApiClient.dart';
import 'package:quincy/API/BodyArtItemRepository.dart';
import 'package:quincy/API/BodyArtLocalRepository.dart';
import 'package:quincy/API/BodyArtPermitRepository.dart';
import 'package:quincy/API/BodyArtSubmitRepository.dart';
import 'package:quincy/HTTPS/apiConstants.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtAnswerModel.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtInspectionModel.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtItemModel.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtPermitModel.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtSubmitModels.dart';
import 'package:quincy/Inspector/Model/InspectorModel.dart';
import 'package:quincy/PDF/BodyArtReportPdf.dart';

/// Result of [BodyArtInspectionViewModel.submit].
class BodyArtSubmitOutcome {
  final bool success;
  final String message;
  const BodyArtSubmitOutcome(this.success, this.message);
}

/// The whole Body Art inspection form (all tabs).
///
/// The View only shows this state and forwards taps / text to it.
/// Everything is saved to the database as it changes, so an unfinished
/// inspection can be resumed from "Incomplete inspections".
class BodyArtInspectionViewModel extends ChangeNotifier {
  BodyArtInspectionViewModel({
    BodyArtLocalRepository? local,
    BodyArtPermitRepository? permitRepo,
    BodyArtItemRepository? itemRepo,
    BodyArtInspectionSubmitRepository? submitRepo,
    BodyArtInspectionItemSubmitRepository? itemSubmitRepo,
  })  : _local = local ?? BodyArtLocalRepository(),
        _permitRepo = permitRepo ?? BodyArtPermitRepository(),
        _itemRepo = itemRepo ?? BodyArtItemRepository(),
        _submitRepo = submitRepo ?? BodyArtInspectionSubmitRepository(),
        _itemSubmitRepo =
            itemSubmitRepo ?? BodyArtInspectionItemSubmitRepository();

  final BodyArtLocalRepository _local;
  final BodyArtPermitRepository _permitRepo;
  final BodyArtItemRepository _itemRepo;
  final BodyArtInspectionSubmitRepository _submitRepo;
  final BodyArtInspectionItemSubmitRepository _itemSubmitRepo;

  // TODO: confirm these ids with the web "Inspection Type" dropdown.
  static const inspectionTypes = [
    'Routine',
    'Follow-up',
    'Complaint',
    'Licensure',
    'Other',
  ];
  static const inspectionTypeIds = {
    'Routine': 1,
    'Follow-up': 2,
    'Complaint': 3,
    'Licensure': 4,
    'Other': 5,
  };

  /// true → print full base64 in the debug payload log.
  static const _logFullBase64 = false;

  // ---------------- State ----------------

  bool isLoading = true;
  bool isSaving = false;
  bool isSubmitting = false;

  /// Everything is on the server and the local rows are gone.
  bool completed = false;

  String? inspectionId;
  int? userId;
  int? permitId;
  BodyArtPermitModel? permit;

  // Establishment
  String facilityName = '';
  String permitNumber = '';
  String address = '';
  String personInCharge = '';
  bool bodyPiercing = false;
  bool scarification = false;
  bool tattooing = false;
  bool branding = false;
  String? inspectionType;
  DateTime? inspectionDate;

  List<InspectorModel> inspectors = [];
  int? selectedInspectorId;

  // Inspection Items
  List<BodyArtItemModel> items = [];
  final Map<int, BodyArtAnswerModel> answers = {};
  final Map<int, Timer> _commentTimers = {};

  // Final Submit
  String? operatorSignPath;
  DateTime? operatorSignDate;
  String? healthSignPath;
  DateTime? healthSignDate;

  int maxReachedStep = 0;

  // Submit progress (retry skips steps that already succeeded)
  int? _serverInspectionId;
  bool _itemsSubmitted = false;

  bool _disposed = false;

  bool get lockPermitFields => permitId != null;

  InspectorModel? get selectedInspector {
    for (final i in inspectors) {
      if (i.id == selectedInspectorId) return i;
    }
    return null;
  }

  String get selectedInspectorName => selectedInspector?.fullName ?? '';

  /// Real inspector id (placeholders for unknown saved names are negative).
  int? get realInspectorId {
    final id = selectedInspectorId;
    return (id != null && id > 0) ? id : null;
  }

  int get answeredCount => items.where((i) {
        final a = answers[i.id];
        if (a == null) return false;
        return i.hasYesNo
            ? (a.status ?? '').isNotEmpty
            : a.comment.trim().isNotEmpty;
      }).length;

  // ---------------- Load ----------------

  Future<void> load({
    required int? userId,
    required List<InspectorModel> inspectors,
    BodyArtPermitModel? permit,
    int? permitId,
    String? inspectionId,
  }) async {
    this.userId = userId;
    this.inspectors = List.of(inspectors);
    selectedInspectorId = null; // must be chosen

    if (inspectionId != null) {
      // ---- Resume an incomplete inspection ----
      final saved = await _local.getInspection(inspectionId);
      if (saved != null) _applySaved(saved);
    } else if (permit != null || permitId != null) {
      // ---- New inspection: pre-fill from the permit ----
      final p = permit ?? await _permitRepo.byId(permitId!);
      if (p != null) _applyPermit(p);
    }

    // Checklist items (download now if nothing is saved yet)
    try {
      items = await _itemRepo.loadSaved();
      if (items.isEmpty) {
        final token = await BodyArtApiClient.accessToken();
        if (token != null) {
          final res = await _itemRepo.fetch(token: token);
          if (res.isSuccess && (res.data?.isNotEmpty ?? false)) {
            await _itemRepo.save(res.data!);
            items = res.data!.where((i) => i.isActive).toList();
          }
        }
      }
    } catch (e) {
      debugPrint('❌ Load Body Art items error: $e');
    }

    // Saved answers
    if (this.inspectionId != null) {
      try {
        final saved = await _local.loadAnswers(this.inspectionId!);
        for (final a in saved.values) {
          for (var i = 0; i < a.photos.length; i++) {
            if (!BodyArtLocalRepository.fileExists(a.photos[i])) {
              a.photos[i] = null; // file removed from the device
            }
          }
        }
        answers
          ..clear()
          ..addAll(saved);
      } catch (e) {
        debugPrint('❌ Load Body Art answers error: $e');
      }
    }

    isLoading = false;
    _notify();
  }

  void _applyPermit(BodyArtPermitModel p) {
    permit = p;
    permitId = p.id;
    facilityName = p.facilityName ?? '';
    permitNumber = p.permitNumber ?? '';
    address = p.fullAddress;
    personInCharge = p.personInCharge;
    bodyPiercing = p.bodyPiercing;
    scarification = p.scarification;
    tattooing = p.tattooing;
    branding = p.branding;
  }

  void _applySaved(BodyArtInspectionModel s) {
    inspectionId = s.inspectionId;
    permitId = s.permitId;
    facilityName = s.facilityName;
    permitNumber = s.permitNumber;
    address = s.address;
    personInCharge = s.personInCharge;
    bodyPiercing = s.bodyPiercing;
    scarification = s.scarification;
    tattooing = s.tattooing;
    branding = s.branding;
    inspectionType =
        inspectionTypes.contains(s.inspectionType) ? s.inspectionType : null;
    inspectionDate = DateTime.tryParse(s.inspectionDate ?? '');
    _restoreInspector(s.inspectorId, s.inspectorName);

    operatorSignPath = BodyArtLocalRepository.fileExists(s.operatorSignPath)
        ? s.operatorSignPath
        : null;
    healthSignPath = BodyArtLocalRepository.fileExists(s.healthSignPath)
        ? s.healthSignPath
        : null;
    operatorSignDate = DateTime.tryParse(s.operatorSignDate ?? '');
    healthSignDate = DateTime.tryParse(s.healthSignDate ?? '');
    maxReachedStep = s.currentStep;
  }

  /// Saved id wins; an id missing from the synced list is added back so the
  /// API still gets it. A name without an id becomes a placeholder that
  /// has to be picked again.
  void _restoreInspector(int? id, String name) {
    if (id != null && id > 0) {
      if (!inspectors.any((i) => i.id == id)) {
        inspectors = [
          ...inspectors,
          InspectorModel(
            id: id,
            firstName: name.trim().isEmpty ? 'Inspector #$id' : name.trim(),
            lastName: '',
          ),
        ];
      }
      selectedInspectorId = id;
      return;
    }
    final n = name.trim().toLowerCase();
    if (n.isEmpty) return;
    for (final i in inspectors) {
      if (i.fullName.trim().toLowerCase() == n) {
        selectedInspectorId = i.id;
        return;
      }
    }
  }

  // ---------------- Establishment ----------------

  /// Type of Body Art Performed checkboxes. Start from the permit's
  /// license_type_* values (1 = checked); the inspector can change them.
  static const typeBodyPiercing = 'Body Piercing';
  static const typeScarification = 'Scarification';
  static const typeTattooing = 'Tattooing';
  static const typeBranding = 'Branding';

  bool isBodyArtTypeSelected(String type) => switch (type) {
        typeBodyPiercing => bodyPiercing,
        typeScarification => scarification,
        typeTattooing => tattooing,
        typeBranding => branding,
        _ => false,
      };

  void setBodyArtType(String type, bool selected) {
    switch (type) {
      case typeBodyPiercing:
        bodyPiercing = selected;
      case typeScarification:
        scarification = selected;
      case typeTattooing:
        tattooing = selected;
      case typeBranding:
        branding = selected;
      default:
        return;
    }
    _notify();
    _autoSave(); // saved with the inspection (and used in the PDF)
  }

  void setInspectionType(String? v) {
    inspectionType = v;
    _notify();
    _autoSave();
  }

  void setInspectionDate(DateTime d) {
    inspectionDate = d;
    _notify();
    _autoSave();
  }

  void selectInspector(int? id) {
    if (id == null || id == selectedInspectorId) return;
    selectedInspectorId = id;
    _notify();
    _autoSave();
  }

  /// Missing required Establishment fields (empty = OK).
  List<String> missingEstablishment() => [
        if (inspectionType == null) 'Inspection Type',
        if (inspectionDate == null) 'Inspection Date',
        if (realInspectorId == null) 'Inspector',
      ];

  // ---------------- Save ----------------

  BodyArtInspectionModel? _snapshot([int? step]) {
    final id = inspectionId;
    final uid = userId;
    if (id == null || uid == null) return null;
    final s = step == null || step < maxReachedStep ? maxReachedStep : step;
    return BodyArtInspectionModel(
      inspectionId: id,
      userId: uid,
      permitId: permitId,
      facilityName: facilityName,
      permitNumber: permitNumber,
      address: address,
      personInCharge: personInCharge,
      bodyPiercing: bodyPiercing,
      scarification: scarification,
      tattooing: tattooing,
      branding: branding,
      inspectionType: inspectionType,
      inspectionDate: inspectionDate == null ? null : dbDate(inspectionDate!),
      inspectorId: realInspectorId,
      inspectorName: selectedInspectorName,
      operatorSignPath: operatorSignPath,
      operatorSignDate:
          operatorSignDate == null ? null : dbDate(operatorSignDate!),
      healthSignPath: healthSignPath,
      healthSignDate: healthSignDate == null ? null : dbDate(healthSignDate!),
      currentStep: s,
    );
  }

  /// Creates the inspection row the first time, updates it afterwards.
  Future<bool> saveInspection({int? step}) async {
    if (completed) return true;
    if (userId == null) return false;
    inspectionId ??= BodyArtInspectionModel.generateId(userId!);
    final data = _snapshot(step);
    if (data == null) return false;

    isSaving = true;
    _notify();
    try {
      await _local.saveInspection(data);
      if (data.currentStep > maxReachedStep) maxReachedStep = data.currentStep;
      return true;
    } catch (e) {
      debugPrint('❌ Save Body Art inspection error: $e');
      return false;
    } finally {
      isSaving = false;
      _notify();
    }
  }

  /// Keeps an existing row up to date (does not create one).
  void _autoSave() {
    if (inspectionId != null && !completed) saveInspection();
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

  // ---------------- Inspection Items ----------------

  BodyArtAnswerModel answerFor(int itemId) => answers.putIfAbsent(
        itemId,
        () => BodyArtAnswerModel(inspectionId: inspectionId ?? '', itemId: itemId),
      );

  /// YES / NO – tap the selected one again to clear it.
  void toggleStatus(int itemId, String code) {
    final a = answerFor(itemId);
    a.status = a.status == code ? null : code;
    _notify();
    _persist(itemId);
  }

  /// Called on every keystroke; saved 600 ms after typing stops.
  void setComment(int itemId, String text) {
    final a = answerFor(itemId);
    if (a.comment == text) return;
    final wasEmpty = a.comment.trim().isEmpty;
    a.comment = text;
    // Refresh the "answered" counter only when the box becomes (non-)empty.
    if (wasEmpty != text.trim().isEmpty) _notify();
    _commentTimers[itemId]?.cancel();
    _commentTimers[itemId] =
        Timer(const Duration(milliseconds: 600), () => _persist(itemId));
  }

  Future<void> setPhoto(int itemId, int slot, String sourcePath) async {
    final id = inspectionId;
    if (id == null) throw StateError('Inspection not saved yet');
    final saved = await _local.storePhoto(
      inspectionId: id,
      itemId: itemId,
      slot: slot,
      sourcePath: sourcePath,
    );
    final a = answerFor(itemId);
    final old = a.photos[slot];
    a.photos[slot] = saved;
    _notify();
    await _persist(itemId);
    await _local.deleteFile(old);
  }

  Future<void> removePhoto(int itemId, int slot) async {
    final a = answerFor(itemId);
    final old = a.photos[slot];
    a.photos[slot] = null;
    _notify();
    await _persist(itemId);
    await _local.deleteFile(old);
  }

  Future<void> _persist(int itemId) async {
    final id = inspectionId;
    final a = answers[itemId];
    if (completed || id == null || a == null) return;
    try {
      await _local.saveAnswers([_withId(a, id)]);
    } catch (e) {
      debugPrint('❌ Save Body Art answer error: $e');
    }
  }

  /// Answers created before the inspection id existed get it now.
  BodyArtAnswerModel _withId(BodyArtAnswerModel a, String id) =>
      a.inspectionId == id
          ? a
          : BodyArtAnswerModel(
              inspectionId: id,
              itemId: a.itemId,
              status: a.status,
              comment: a.comment,
              photos: a.photos,
            );

  Future<void> saveAllAnswers() async {
    for (final t in _commentTimers.values) {
      t.cancel();
    }
    _commentTimers.clear();
    final id = inspectionId;
    if (completed || id == null || answers.isEmpty) return;
    try {
      await _local.saveAnswers(answers.values.map((a) => _withId(a, id)).toList());
    } catch (e) {
      debugPrint('❌ Save Body Art answers error: $e');
    }
  }

  // ---------------- Final Submit ----------------

  Future<void> setSignature({required bool operator, required Uint8List png}) async {
    final id = inspectionId;
    if (id == null) return;
    final path = await _local.storeSignature(
      inspectionId: id,
      who: operator ? 'operator' : 'health',
      bytes: png,
    );
    final String? old;
    if (operator) {
      old = operatorSignPath;
      operatorSignPath = path;
    } else {
      old = healthSignPath;
      healthSignPath = path;
    }
    _notify();
    await saveInspection();
    if (old != null && old != path) await _local.deleteFile(old);
  }

  Future<void> clearSignature({required bool operator}) async {
    final String? old;
    if (operator) {
      old = operatorSignPath;
      operatorSignPath = null;
    } else {
      old = healthSignPath;
      healthSignPath = null;
    }
    _notify();
    await saveInspection();
    await _local.deleteFile(old);
  }

  void setSignDate({required bool operator, required DateTime date}) {
    if (operator) {
      operatorSignDate = date;
    } else {
      healthSignDate = date;
    }
    _notify();
    _autoSave();
  }

  List<String> missingFinal() => [
        if (operatorSignPath == null) 'Operator signature',
        if (operatorSignDate == null) 'Operator sign date',
        if (healthSignPath == null) 'Quincy Health Department signature',
        if (healthSignDate == null) 'Quincy Health Department sign date',
      ];

  /// Writes every pending change to the database.
  Future<void> flush() async {
    await saveAllAnswers();
    if (inspectionId != null) await saveInspection();
  }

  // ---------------- Submit ----------------

  Future<BodyArtSubmitOutcome> submit() async {
    if (isSubmitting) {
      return const BodyArtSubmitOutcome(false, 'Already submitting.');
    }
    final missing = [...missingEstablishment(), ...missingFinal()];
    if (missing.isNotEmpty) {
      return BodyArtSubmitOutcome(false, 'Please fill: ${missing.join(', ')}.');
    }
    final id = inspectionId;
    if (id == null) {
      return const BodyArtSubmitOutcome(false, 'Inspection not saved yet.');
    }

    isSubmitting = true;
    _notify();
    try {
      final token = await BodyArtApiClient.accessToken();
      if (token == null) {
        return const BodyArtSubmitOutcome(
            false, 'Session expired. Please log in again.');
      }

      await flush();

      // ---- API 1: /body-art/inspection ----
      if (_serverInspectionId == null) {
        final request = BodyArtInspectionRequest(
          scheduleId: 0, // Body Art has no schedules
          bodyArtPermitId: permitId ?? 0,
          permitNumber: permitNumber,
          inspectionPurposeId: inspectionTypeIds[inspectionType],
          inspectionDate: apiDate(inspectionDate!),
          operatorSignDate: apiDate(operatorSignDate!),
          quincyHealthDeptSignDate: apiDate(healthSignDate!),
          inspectorId: realInspectorId,
          operatorSign: await _local.signatureBase64(operatorSignPath),
          quincyHealthDeptSign: await _local.signatureBase64(healthSignPath),
        );
        _logPayload('POST ${URLConstants.nursingBodyArtInspection}',
            request.toJson());

        final res = await _submitRepo.submitInspection(request, token: token);
        if (!res.isSuccess) {
          return BodyArtSubmitOutcome(false, res.message);
        }
        _serverInspectionId = res.data!.inspectionId;
        debugPrint('✅ Body Art inspection submitted: $_serverInspectionId');
      }

      // ---- API 2: /body-art/inspection-item ----
      if (!_itemsSubmitted) {
        final requests = <BodyArtInspectionItemRequest>[];
        for (final item in items) {
          final a = answers[item.id];
          if (a == null) continue;
          final req = BodyArtInspectionItemRequest(
            inspectionId: _serverInspectionId!,
            itemId: item.id,
            status: item.hasYesNo ? (a.status ?? '') : '',
            comment: a.comment.trim(),
            images: [for (final p in a.photos) await _local.photoBase64(p)],
          );
          if (req.hasData) requests.add(req);
        }
        _logPayload(
          'POST ${URLConstants.nursingBodyArtItemListSubmit} (${requests.length} items)',
          BodyArtInspectionItemSubmitRepository.buildBody(requests),
        );

        final res =
            await _itemSubmitRepo.submitItems(items: requests, token: token);
        if (!res.isSuccess) {
          return BodyArtSubmitOutcome(
            false,
            'Inspection saved, but items failed: ${res.message} '
            'Tap Submit to retry.',
          );
        }
        _itemsSubmitted = true;
        debugPrint('✅ Body Art items submitted '
            '(inspection $_serverInspectionId, response Id ${res.data?.id})');
      }

      // ---- Done → remove from Incomplete ----
      completed = true;
      for (final t in _commentTimers.values) {
        t.cancel();
      }
      _commentTimers.clear();
      try {
        await _local.deleteInspection(id);
      } catch (e) {
        debugPrint('❌ Delete local Body Art inspection error: $e');
      }
      return const BodyArtSubmitOutcome(
          true, 'Inspection submitted successfully.');
    } catch (e, st) {
      debugPrint('❌ Body Art submit error: $e\n$st');
      return const BodyArtSubmitOutcome(
          false, 'Could not submit the inspection.');
    } finally {
      isSubmitting = false;
      _notify();
    }
  }

  // ---------------- Report (Email tab) ----------------

  Future<BodyArtReportData> buildReportData() async {
    final reportItems = <BodyArtReportItem>[];
    for (final item in items) {
      final a = answers[item.id];
      final photos = <Uint8List>[];
      for (final p in a?.photos ?? const <String?>[]) {
        final bytes = await _local.readFile(p);
        if (bytes != null) photos.add(bytes);
      }
      reportItems.add(BodyArtReportItem(
        name: item.name,
        hasYesNo: item.hasYesNo,
        status: a?.status,
        comment: a?.comment.trim() ?? '',
        photos: photos,
      ));
    }

    return BodyArtReportData(
      facilityName: facilityName,
      address: address,
      personInCharge: personInCharge,
      bodyPiercing: bodyPiercing,
      tattooing: tattooing,
      inspectionType: inspectionType,
      inspectionDate: inspectionDate == null ? '' : apiDate(inspectionDate!),
      inspectorName: selectedInspectorName,
      items: reportItems,
      operatorSignature: await _local.readFile(operatorSignPath),
      operatorSignDate:
          operatorSignDate == null ? '' : apiDate(operatorSignDate!),
      healthSignature: await _local.readFile(healthSignPath),
      healthSignDate: healthSignDate == null ? '' : apiDate(healthSignDate!),
    );
  }

  String reportFileName() {
    final name = facilityName
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return '${name.isEmpty ? 'Body_Art_Inspection' : name}.pdf';
  }

  // ---------------- Helpers ----------------

  static String _two(int v) => v.toString().padLeft(2, '0');

  /// yyyy-MM-dd (database)
  static String dbDate(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

  /// MM-dd-yyyy (API, screen and PDF)
  static String apiDate(DateTime d) => '${_two(d.month)}-${_two(d.day)}-${d.year}';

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
    // Flush pending saves (state is read synchronously before disposal).
    if (!completed) flush();
    _disposed = true;
    super.dispose();
  }
}
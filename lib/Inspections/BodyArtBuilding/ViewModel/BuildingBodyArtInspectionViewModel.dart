import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import 'package:quincy/API/BodyArtApiClient.dart';
import 'package:quincy/API/BuildingBodyArtLocalRepository.dart';
import 'package:quincy/API/BuildingBodyArtRepository.dart';
import 'package:quincy/HTTPS/apiConstants.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtAnswerModel.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtPermitModel.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtSubmitModels.dart';
import 'package:quincy/Inspections/BodyArtBuilding/Model/BuildingBodyArtInspectionModel.dart';
import 'package:quincy/Inspections/BodyArtBuilding/Model/BuildingBodyArtModels.dart';
import 'package:quincy/Inspections/BodyArtBuilding/Model/BuildingBodyArtSubmitModels.dart';
import 'package:quincy/Inspector/Model/InspectorModel.dart';
import 'package:quincy/PDF/BodyArtReportPdf.dart';

/// Result of [BuildingBodyArtInspectionViewModel.submit].
class BuildingBodyArtSubmitOutcome {
  final bool success;
  final String message;
  const BuildingBodyArtSubmitOutcome(this.success, this.message);
}

/// Items of one section (section == null → items without a known section).
typedef BuildingBodyArtItemGroup = ({
  BuildingBodyArtSectionModel? section,
  List<BuildingBodyArtItemModel> items,
});

/// The whole Body Art Building inspection form (all tabs).
///
/// The View only shows this state and forwards taps / text to it.
/// Everything is saved to the device as it changes, so an unfinished
/// inspection can be resumed from "Incomplete inspections".
class BuildingBodyArtInspectionViewModel extends ChangeNotifier {
  BuildingBodyArtInspectionViewModel({
    BuildingBodyArtLocalRepository? local,
    BuildingBodyArtSectionRepository? sectionRepo,
    BuildingBodyArtItemRepository? itemRepo,
    BuildingBodyArtInspectionSubmitRepository? submitRepo,
    BuildingBodyArtItemSubmitRepository? itemSubmitRepo,
  })  : _local = local ?? BuildingBodyArtLocalRepository(),
        _sectionRepo = sectionRepo ?? BuildingBodyArtSectionRepository(),
        _itemRepo = itemRepo ?? BuildingBodyArtItemRepository(),
        _submitRepo = submitRepo ?? BuildingBodyArtInspectionSubmitRepository(),
        _itemSubmitRepo = itemSubmitRepo ?? BuildingBodyArtItemSubmitRepository();

  final BuildingBodyArtLocalRepository _local;
  final BuildingBodyArtSectionRepository _sectionRepo;
  final BuildingBodyArtItemRepository _itemRepo;
  final BuildingBodyArtInspectionSubmitRepository _submitRepo;
  final BuildingBodyArtItemSubmitRepository _itemSubmitRepo;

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

  static const typeBodyPiercing = 'Body Piercing';
  static const typeScarification = 'Scarification';
  static const typeTattooing = 'Tattooing';
  static const typeBranding = 'Branding';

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
  List<BuildingBodyArtSectionModel> sections = [];
  List<BuildingBodyArtItemModel> items = [];
  final Map<int, BodyArtAnswerModel> answers = {};
  final Map<int, Timer> _commentTimers = {};

  // Final Submit
  String? operatorSignPath;
  DateTime? operatorSignDate;
  String? healthSignPath;
  DateTime? healthSignDate;

  /// Document browsed on the Final Submit tab → "document" (base64).
  String? documentPath;
  String? documentName;
  bool get hasDocument => documentPath != null;

  int maxReachedStep = 0;

  // Submit progress (a retry skips the steps that already succeeded)
  int? _serverInspectionId;
  bool _itemsSubmitted = false;

  bool _disposed = false;

  bool get lockPermitFields => permitId != null;
  bool get fromSchedule => scheduleId != null;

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

  bool isAnswered(BuildingBodyArtItemModel item) {
    final a = answers[item.id];
    if (a == null) return false;
    return item.hasYesNo
        ? (a.status ?? '').isNotEmpty
        : a.comment.trim().isNotEmpty;
  }

  int get answeredCount => items.where(isAnswered).length;

  /// Items grouped by section, in section order. Items whose section is
  /// unknown are shown last under "Other items".
  List<BuildingBodyArtItemGroup> get groupedItems {
    if (items.isEmpty) return const [];
    final byId = {for (final s in sections) s.id: s};
    final order = <int?>[];
    final map = <int?, List<BuildingBodyArtItemModel>>{};
    for (final i in items) {
      final key = byId.containsKey(i.sectionId) ? i.sectionId : null;
      map.putIfAbsent(key, () {
        order.add(key);
        return [];
      }).add(i);
    }
    order.sort((a, b) {
      if (a == null) return 1;
      if (b == null) return -1;
      return byId[a]!.sortOrder.compareTo(byId[b]!.sortOrder);
    });
    return [
      for (final k in order) (section: k == null ? null : byId[k], items: map[k]!),
    ];
  }

  // ---------------- Load ----------------

  /// * New from a permit:   pass [permit] or [permitId]
  /// * New from a schedule: pass [schedule]
  /// * Resume:              pass [inspectionId]
  Future<void> load({
    required int? userId,
    required List<InspectorModel> inspectors,
    BodyArtPermitModel? permit,
    int? permitId,
    BuildingBodyArtScheduleModel? schedule,
    String? inspectionId,
  }) async {
    this.userId = userId;
    this.inspectors = List.of(inspectors);
    selectedInspectorId = null; // must be chosen

    try {
      if (inspectionId != null) {
        final saved = await _local.getInspection(inspectionId);
        if (saved != null) {
          _applySaved(saved);
          // Inspection already created on the server by an earlier submit
          // → a retry only sends the items.
          _serverInspectionId = await _local.getServerInspectionId(inspectionId);
        }
      } else {
        var p = permit;
        final pid = permitId ?? schedule?.permitId;
        if (p == null && pid != null) p = await _local.permitById(pid);
        if (p != null) _applyPermit(p);
        if (schedule != null) _applySchedule(schedule, hasPermit: p != null);
      }
    } catch (e) {
      debugPrint('❌ Load Building Body Art inspection error: $e');
    }

    await _loadChecklist();

    if (this.inspectionId != null) {
      try {
        final saved = await _local.loadAnswers(this.inspectionId!);
        for (final a in saved.values) {
          for (var i = 0; i < a.photos.length; i++) {
            if (!BuildingBodyArtLocalRepository.fileExists(a.photos[i])) {
              a.photos[i] = null; // file removed from the device
            }
          }
        }
        answers
          ..clear()
          ..addAll(saved);
      } catch (e) {
        debugPrint('❌ Load Building Body Art answers error: $e');
      }
    }

    isLoading = false;
    _notify();
  }

  Future<void> _loadChecklist() async {
    try {
      sections = await _local.loadSections();
      items = await _local.loadItems();
      if (items.isNotEmpty) return;

      // Nothing saved yet → download now (needs internet).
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
      debugPrint('❌ Load Building Body Art checklist error: $e');
    }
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

  void _applySchedule(BuildingBodyArtScheduleModel s, {required bool hasPermit}) {
    scheduleId = s.id;
    if (!hasPermit) {
      permitId = s.permitId;
      facilityName = s.facilityName ?? '';
      permitNumber = s.permitNumber ?? '';
      address = s.facilityAddress ?? '';
    }
    inspectionType = matchInspectionType(s.inspectionPurpose);
    inspectionDate = parseDate(s.scheduleDate);
    final iid = s.inspectorId;
    if (iid != null && inspectors.any((i) => i.id == iid)) {
      selectedInspectorId = iid;
    }
  }

  void _applySaved(BuildingBodyArtInspectionModel s) {
    inspectionId = s.inspectionId;
    permitId = s.permitId;
    scheduleId = s.scheduleId;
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

    operatorSignPath = BuildingBodyArtLocalRepository.fileExists(s.operatorSignPath)
        ? s.operatorSignPath
        : null;
    healthSignPath = BuildingBodyArtLocalRepository.fileExists(s.healthSignPath)
        ? s.healthSignPath
        : null;
    operatorSignDate = DateTime.tryParse(s.operatorSignDate ?? '');
    healthSignDate = DateTime.tryParse(s.healthSignDate ?? '');
    if (BuildingBodyArtLocalRepository.fileExists(s.documentPath)) {
      documentPath = s.documentPath;
      documentName = s.documentName;
    }
    maxReachedStep = s.currentStep;
  }

  /// Saved id wins; an id missing from the synced list is added back so the
  /// API still gets it. A name without an id is matched by name.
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
    _autoSave();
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

  List<String> missingEstablishment() => [
        if (inspectionType == null) 'Inspection Type',
        if (inspectionDate == null) 'Inspection Date',
        if (realInspectorId == null) 'Inspector',
      ];

  // ---------------- Save ----------------

  BuildingBodyArtInspectionModel? _snapshot([int? step]) {
    final id = inspectionId;
    final uid = userId;
    if (id == null || uid == null) return null;
    final s = step == null || step < maxReachedStep ? maxReachedStep : step;
    return BuildingBodyArtInspectionModel(
      inspectionId: id,
      userId: uid,
      permitId: permitId,
      scheduleId: scheduleId,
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
      operatorSignDate: operatorSignDate == null ? null : dbDate(operatorSignDate!),
      healthSignPath: healthSignPath,
      healthSignDate: healthSignDate == null ? null : dbDate(healthSignDate!),
      documentPath: documentPath,
      documentName: documentName,
      currentStep: s,
    );
  }

  /// Creates the inspection row the first time, updates it afterwards.
  Future<bool> saveInspection({int? step}) async {
    if (completed) return true;
    if (userId == null) return false;
    inspectionId ??= BuildingBodyArtInspectionModel.generateId(userId!);
    final data = _snapshot(step);
    if (data == null) return false;

    isSaving = true;
    _notify();
    try {
      await _local.saveInspection(data);
      if (data.currentStep > maxReachedStep) maxReachedStep = data.currentStep;
      return true;
    } catch (e) {
      debugPrint('❌ Save Building Body Art inspection error: $e');
      return false;
    } finally {
      isSaving = false;
      _notify();
    }
  }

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
      debugPrint('❌ Save Building Body Art answer error: $e');
    }
  }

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
      debugPrint('❌ Save Building Body Art answers error: $e');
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

  /// Copies the browsed file into the inspection folder and saves it.
  /// Replaces (and deletes) the previous document.
  Future<void> setDocument({required String sourcePath, required String name}) async {
    final id = inspectionId;
    if (id == null) throw StateError('Inspection not saved yet');
    final saved = await _local.storeDocument(inspectionId: id, sourcePath: sourcePath);
    final old = documentPath;
    documentPath = saved;
    documentName = name;
    _notify();
    await saveInspection();
    if (old != null && old != saved) await _local.deleteFile(old);
  }

  Future<void> clearDocument() async {
    final old = documentPath;
    documentPath = null;
    documentName = null;
    _notify();
    await saveInspection();
    await _local.deleteFile(old);
  }

  List<String> missingFinal() => [
        if (operatorSignPath == null) 'Operator signature',
        if (operatorSignDate == null) 'Operator sign date',
        if (healthSignPath == null) 'Quincy Health Department signature',
        if (healthSignDate == null) 'Quincy Health Department sign date',
      ];

  Future<void> flush() async {
    await saveAllAnswers();
    if (inspectionId != null) await saveInspection();
  }

  // ---------------- Submit ----------------

  Future<BuildingBodyArtSubmitOutcome> submit() async {
    if (isSubmitting) {
      return const BuildingBodyArtSubmitOutcome(false, 'Already submitting.');
    }
    final missing = [...missingEstablishment(), ...missingFinal()];
    if (missing.isNotEmpty) {
      return BuildingBodyArtSubmitOutcome(false, 'Please fill: ${missing.join(', ')}.');
    }
    final id = inspectionId;
    if (id == null) {
      return const BuildingBodyArtSubmitOutcome(false, 'Inspection not saved yet.');
    }

    isSubmitting = true;
    _notify();
    try {
      final token = await BodyArtApiClient.accessToken();
      if (token == null) {
        return const BuildingBodyArtSubmitOutcome(
            false, 'Session expired. Please log in again.');
      }

      await flush();

      // ---- API 1: /body-art/inspection ----
      if (_serverInspectionId == null) {
        final request = BuildingBodyArtInspectionRequest(
          scheduleId: scheduleId ?? 0,
          bodyArtPermitId: permitId ?? 0,
          permitNumber: permitNumber,
          inspectionPurposeId: inspectionTypeIds[inspectionType],
          inspectionDate: apiDate(inspectionDate!),
          operatorSignDate: apiDate(operatorSignDate!),
          quincyHealthDeptSignDate: apiDate(healthSignDate!),
          inspectorId: realInspectorId,
          operatorSign: await _local.signatureBase64(operatorSignPath),
          quincyHealthDeptSign: await _local.signatureBase64(healthSignPath),
          document: await _local.documentBase64(documentPath),
        );
        _logPayload('POST ${URLConstants.buildingBodyArtInspection}', request.toJson());

        final res = await _submitRepo.submitInspection(request, token: token);
        if (!res.isSuccess) {
          return BuildingBodyArtSubmitOutcome(false, res.message);
        }
        _serverInspectionId = res.data!.inspectionId;
        try {
          await _local.setServerInspectionId(id, _serverInspectionId);
        } catch (e) {
          debugPrint('⚠️ Save server inspection id error: $e');
        }
        debugPrint('✅ Building Body Art inspection submitted: $_serverInspectionId');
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
          'POST ${URLConstants.buildingBodyArtItemListSubmit} (${requests.length} items)',
          BuildingBodyArtItemSubmitRepository.buildBody(requests),
        );

        final res = await _itemSubmitRepo.submitItems(items: requests, token: token);
        if (!res.isSuccess) {
          return BuildingBodyArtSubmitOutcome(
            false,
            'Inspection saved, but items failed: ${res.message} Tap Submit to retry.',
          );
        }
        _itemsSubmitted = true;
        debugPrint('✅ Building Body Art items submitted '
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
        debugPrint('❌ Delete local Building Body Art inspection error: $e');
      }
      return const BuildingBodyArtSubmitOutcome(true, 'Inspection submitted successfully.');
    } catch (e, st) {
      debugPrint('❌ Building Body Art submit error: $e\n$st');
      return const BuildingBodyArtSubmitOutcome(false, 'Could not submit the inspection.');
    } finally {
      isSubmitting = false;
      _notify();
    }
  }

  // ---------------- Report (Email tab) ----------------

  /// Uses the same PDF as Nursing. Item names get their section and item
  /// code in front ("Section: 60.1 > Item") like the inspection screen.
  Future<BodyArtReportData> buildReportData() async {
    final reportItems = <BodyArtReportItem>[];
    for (final group in groupedItems) {
      final sectionName = group.section?.name.trim() ?? '';
      for (final item in group.items) {
        final code = item.code?.trim() ?? '';
        final title = code.isEmpty || item.name.startsWith(code)
            ? item.name
            : '$code > ${item.name}';
        final a = answers[item.id];
        final photos = <Uint8List>[];
        for (final p in a?.photos ?? const <String?>[]) {
          final bytes = await _local.readFile(p);
          if (bytes != null) photos.add(bytes);
        }
        reportItems.add(BodyArtReportItem(
          name: sectionName.isEmpty ? title : '$sectionName: $title',
          hasYesNo: item.hasYesNo,
          status: a?.status,
          comment: a?.comment.trim() ?? '',
          photos: photos,
        ));
      }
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
      operatorSignDate: operatorSignDate == null ? '' : apiDate(operatorSignDate!),
      healthSignature: await _local.readFile(healthSignPath),
      healthSignDate: healthSignDate == null ? '' : apiDate(healthSignDate!),
    );
  }

  String reportFileName() {
    final name = facilityName
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return '${name.isEmpty ? 'Body_Art_Building_Inspection' : name}.pdf';
  }

  // ---------------- Helpers ----------------

  static String _two(int v) => v.toString().padLeft(2, '0');

  /// yyyy-MM-dd (database)
  static String dbDate(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

  /// MM-dd-yyyy (API, screen and PDF)
  static String apiDate(DateTime d) => '${_two(d.month)}-${_two(d.day)}-${d.year}';

  /// Accepts yyyy-MM-dd (+ time), MM-dd-yyyy and MM/dd/yyyy.
  static DateTime? parseDate(String? raw) {
    final t = raw?.trim() ?? '';
    if (t.isEmpty) return null;
    final iso = DateTime.tryParse(t);
    if (iso != null) return DateTime(iso.year, iso.month, iso.day);
    final m = RegExp(r'^(\d{1,2})[-/](\d{1,2})[-/](\d{4})').firstMatch(t);
    if (m == null) return null;
    return DateTime(int.parse(m[3]!), int.parse(m[1]!), int.parse(m[2]!));
  }

  /// "routine", "Follow Up", "2" … → one of [inspectionTypes] (or null).
  static String? matchInspectionType(String? raw) {
    String norm(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final r = norm(raw ?? '');
    if (r.isEmpty) return null;
    final asId = int.tryParse(r);
    if (asId != null) {
      for (final e in inspectionTypeIds.entries) {
        if (e.value == asId) return e.key;
      }
      return null;
    }
    for (final t in inspectionTypes) {
      final n = norm(t);
      if (r == n || r.contains(n)) return t;
    }
    return null;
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

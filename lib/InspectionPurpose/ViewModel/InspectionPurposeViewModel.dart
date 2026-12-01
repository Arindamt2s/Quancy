import 'package:flutter/foundation.dart';

import 'package:quincy/API/InspectionPurposeRepository.dart';
import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/InspectionPurpose/Model/InspectionPurposeModel.dart';

/// Inspection purposes of every inspection type (15 APIs) →
/// inspection_purposes table. Synced on the Dashboard with the rest.
class InspectionPurposeViewModel extends ChangeNotifier {
  InspectionPurposeViewModel({InspectionPurposeRepository? repository})
      : _repo = repository ?? InspectionPurposeRepository();

  final InspectionPurposeRepository _repo;

  final Map<InspectionPurposeModule, List<InspectionPurposeModel>> _byModule =
      {};
  final Map<InspectionPurposeModule, String> _errors = {};
  bool _isLoading = false;
  bool _disposed = false;

  bool get isLoading => _isLoading;

  /// Lists of all types together (for the sync row).
  int get totalCount =>
      _byModule.values.fold<int>(0, (n, l) => n + l.length);
  bool get hasData => totalCount > 0;

  /// null when every list downloaded, else e.g. "3 of 15 lists failed: …".
  String? get error {
    if (_errors.isEmpty) return null;
    final first = _errors.values.first;
    return '${_errors.length} of ${InspectionPurposeModule.values.length} '
        'purpose lists failed: $first';
  }

  /// Types whose download failed in the last sync.
  List<InspectionPurposeModule> get failedModules => _errors.keys.toList();

  List<InspectionPurposeModel> purposesFor(InspectionPurposeModule m) =>
      _byModule[m] ?? const [];

  /// Saved lists → memory. Never throws.
  Future<void> loadFromDb() async {
    try {
      final all = await DBManager.instance.getAllInspectionPurposes();
      _byModule
        ..clear()
        ..addAll(all);
    } catch (e) {
      debugPrint('❌ Load inspection purposes error: $e');
    }
    _notify();
  }

  /// Downloads all 15 lists in parallel. A failed list keeps what was saved.
  Future<bool> sync() async {
    if (_isLoading) return false;
    _isLoading = true;
    _errors.clear();
    _notify();

    await Future.wait(InspectionPurposeModule.values.map((m) async {
      final r = await _repo.fetch(m);
      if (!r.isSuccess) {
        _errors[m] = r.error ?? 'Failed';
        debugPrint('⚠️ ${m.label} purposes: ${r.error}');
        return;
      }
      try {
        await DBManager.instance.saveInspectionPurposes(m, r.data!);
        _byModule[m] = r.data!;
      } catch (e) {
        _errors[m] = 'Could not save.';
        debugPrint('❌ Save ${m.label} purposes error: $e');
      }
    }));

    _isLoading = false;
    _notify();
    return _errors.isEmpty;
  }

  // ------------------------------------------------------------------
  // Helpers for screens / ViewModels that only need one list.
  // ------------------------------------------------------------------

  /// The saved list of [module]; downloads it once when nothing is saved
  /// yet (e.g. the Dashboard sync has not run). Never throws.
  static Future<List<InspectionPurposeModel>> loadFor(
    InspectionPurposeModule module, {
    InspectionPurposeRepository? repository,
  }) async {
    try {
      final saved = await DBManager.instance.getInspectionPurposes(module);
      if (saved.isNotEmpty) return saved;
      final r = await (repository ?? InspectionPurposeRepository()).fetch(module);
      if (r.isSuccess && r.data!.isNotEmpty) {
        await DBManager.instance.saveInspectionPurposes(module, r.data!);
        return r.data!;
      }
    } catch (e) {
      debugPrint('❌ Load ${module.label} purposes error: $e');
    }
    return const [];
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

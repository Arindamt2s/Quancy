import 'package:flutter/foundation.dart';

import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/Pool/Model/PoolInspectionModel.dart';
import 'package:quincy/Inspections/Pool/Model/PoolPermitModel.dart';

/// Saved (not submitted) Pool inspections.
class PoolInspectionViewModel extends ChangeNotifier {
  final DBManager _db = DBManager.instance;

  List<PoolInspectionModel> _all = [];
  Map<String, int> _answered = {};
  String _query = '';
  bool _isLoading = false;
  int? _userId;
  bool _disposed = false;

  bool get isLoading => _isLoading;
  bool get hasData => _all.isNotEmpty;
  int get totalCount => _all.length;

  List<PoolInspectionModel> get incomplete => _query.isEmpty
      ? _all
      : _all.where((i) => i.matches(_query)).toList();

  int answeredCount(String inspectionId) => _answered[inspectionId] ?? 0;

  void setQuery(String value) {
    _query = value.trim().toLowerCase();
    _notify();
  }

  Future<int?> getLoggedInUserId() => _db.getLoggedInUserId();

  Future<PoolPermitModel?> getPermitById(int id) => _db.getPoolPermitById(id);

  Future<PoolInspectionModel?> getById(String inspectionId) =>
      _db.getPoolInspectionById(inspectionId);

  Future<void> saveEstablishment(PoolInspectionModel inspection) =>
      _db.savePoolInspection(inspection);

  Future<void> updateStep(String inspectionId, int step) =>
      _db.updatePoolInspectionStep(inspectionId, step);

  Future<void> setServerInspectionId(String inspectionId, int serverId) =>
      _db.setPoolServerInspectionId(inspectionId, serverId);

  Future<void> loadIncomplete(int userId) async {
    _userId = userId;
    _isLoading = true;
    _notify();
    try {
      _all = await _db.getIncompletePoolInspections(userId);
      _answered = await _db.getPoolAnsweredCounts(userId);
    } catch (e) {
      debugPrint('❌ Load incomplete pool inspections error: $e');
    }
    _isLoading = false;
    _notify();
  }

  Future<void> delete(String inspectionId) async {
    await _db.deletePoolInspection(inspectionId);
    final id = _userId;
    if (id != null) await loadIncomplete(id);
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

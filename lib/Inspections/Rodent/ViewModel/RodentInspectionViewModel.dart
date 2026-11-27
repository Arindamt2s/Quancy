import 'package:flutter/foundation.dart';

import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/Rodent/Database/RodentDB.dart';
import 'package:quincy/Inspections/Rodent/Model/RodentModels.dart';

/// Saved (not submitted) Rodent inspections of one user.
class RodentInspectionViewModel extends ChangeNotifier {
  List<RodentInspectionModel> _all = [];
  Map<String, int> _answered = {};
  int _itemCount = 0;
  String _query = '';
  bool _isLoading = false;
  int? _userId;
  bool _disposed = false;

  bool get isLoading => _isLoading;
  bool get hasData => _all.isNotEmpty;
  int get totalCount => _all.length;
  int get totalItems => _itemCount;

  List<RodentInspectionModel> get incomplete => _query.isEmpty
      ? _all
      : _all.where((i) => i.matches(_query)).toList();

  int answeredCount(String inspectionId) => _answered[inspectionId] ?? 0;

  void setQuery(String value) {
    _query = value.trim().toLowerCase();
    _notify();
  }

  Future<int?> getLoggedInUserId() => DBManager.instance.getLoggedInUserId();

  Future<void> loadIncomplete(int userId) async {
    _userId = userId;
    _isLoading = true;
    _notify();
    try {
      _all = await RodentDB.getIncompleteInspections(userId);
      _answered = await RodentDB.getAnsweredCounts(userId);
      _itemCount = await RodentDB.countActiveItems();
    } catch (e) {
      debugPrint('❌ Load incomplete rodent inspections error: $e');
    }
    _isLoading = false;
    _notify();
  }

  Future<void> delete(String inspectionId) async {
    await RodentDB.deleteInspection(inspectionId);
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

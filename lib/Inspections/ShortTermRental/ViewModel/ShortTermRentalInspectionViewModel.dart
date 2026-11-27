import 'package:flutter/foundation.dart';

import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/ShortTermRental/Model/ShortTermRentalInspectionModel.dart';

/// Saved (not submitted) Short Term Rental inspections of one user.
class ShortTermRentalInspectionViewModel extends ChangeNotifier {
  List<ShortTermRentalInspectionModel> _all = [];
  Map<String, int> _answered = {};
  Map<int, int> _itemsPerSection = {};
  String _query = '';
  bool _isLoading = false;
  int? _userId;
  bool _disposed = false;

  bool get isLoading => _isLoading;
  bool get hasData => _all.isNotEmpty;
  int get totalCount => _all.length;

  List<ShortTermRentalInspectionModel> get incomplete => _query.isEmpty
      ? _all
      : _all.where((i) => i.matches(_query)).toList();

  int answeredCount(String inspectionId) => _answered[inspectionId] ?? 0;

  /// Items of every section × the copies added in this inspection.
  int totalItems(ShortTermRentalInspectionModel i) {
    var total = 0;
    for (final e in _itemsPerSection.entries) {
      total += e.value * i.loopsOf(e.key);
    }
    return total;
  }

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
      _all = await DBManager.instance.getIncompleteShortTermRentalInspections(userId);
      _answered = await DBManager.instance.getShortTermRentalAnsweredCounts(userId);
      _itemsPerSection = await DBManager.instance.getShortTermRentalItemCountsBySection();
    } catch (e) {
      debugPrint('❌ Load incomplete shortTermRental inspections error: $e');
    }
    _isLoading = false;
    _notify();
  }

  Future<void> delete(String inspectionId) async {
    await DBManager.instance.deleteShortTermRentalInspection(inspectionId);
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

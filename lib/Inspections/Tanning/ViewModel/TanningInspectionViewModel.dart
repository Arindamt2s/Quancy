import 'package:flutter/foundation.dart';

import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/Tanning/Model/TanningInspectionModel.dart';

/// Saved (not submitted) Tanning inspections of one user.
class TanningInspectionViewModel extends ChangeNotifier {
  List<TanningInspectionModel> _all = [];
  Map<String, int> _answered = {};
  int _itemCount = 0;
  String _query = '';
  bool _isLoading = false;
  int? _userId;
  bool _disposed = false;

  bool get isLoading => _isLoading;
  bool get hasData => _all.isNotEmpty;
  int get totalCount => _all.length;

  List<TanningInspectionModel> get incomplete => _query.isEmpty
      ? _all
      : _all.where((i) => i.matches(_query)).toList();

  int answeredCount(String inspectionId) => _answered[inspectionId] ?? 0;

  /// Every inspection has the same items (no sections / copies).
  int totalItems(TanningInspectionModel i) => _itemCount;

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
      _all = await DBManager.instance.getIncompleteTanningInspections(userId);
      _answered = await DBManager.instance.getTanningAnsweredCounts(userId);
      _itemCount = await DBManager.instance.getTanningItemCount();
    } catch (e) {
      debugPrint('❌ Load incomplete tanning inspections error: $e');
    }
    _isLoading = false;
    _notify();
  }

  Future<void> delete(String inspectionId) async {
    await DBManager.instance.deleteTanningInspection(inspectionId);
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

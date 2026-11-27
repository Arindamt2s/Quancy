import 'package:flutter/foundation.dart';

import 'package:quincy/API/BuildingBodyArtLocalRepository.dart';
import 'package:quincy/Inspections/BodyArtBuilding/Model/BuildingBodyArtInspectionModel.dart';

/// Saved (not yet submitted) Body Art Building inspections of one user.
class BuildingBodyArtIncompleteViewModel extends ChangeNotifier {
  BuildingBodyArtIncompleteViewModel({BuildingBodyArtLocalRepository? repository})
      : _repo = repository ?? BuildingBodyArtLocalRepository();

  final BuildingBodyArtLocalRepository _repo;

  List<BuildingBodyArtInspectionModel> _all = [];
  Map<String, int> _answered = {};
  int _totalItems = 0;
  String _query = '';
  bool _isLoading = false;
  int? _userId;
  bool _disposed = false;

  bool get isLoading => _isLoading;
  bool get hasData => _all.isNotEmpty;
  int get totalCount => _all.length;
  int get totalItems => _totalItems;

  List<BuildingBodyArtInspectionModel> get incomplete {
    if (_query.isEmpty) return List.unmodifiable(_all);
    return _all.where((i) {
      final text = [
        i.facilityName,
        i.permitNumber,
        i.address,
        i.inspectorName,
        i.personInCharge,
      ].join(' ').toLowerCase();
      return text.contains(_query);
    }).toList();
  }

  int answeredCount(String inspectionId) => _answered[inspectionId] ?? 0;

  void setQuery(String q) {
    _query = q.trim().toLowerCase();
    _notify();
  }

  Future<void> load(int userId) async {
    _userId = userId;
    _isLoading = true;
    _notify();
    try {
      _all = await _repo.getIncomplete(userId);
      _answered = await _repo.answeredCounts(userId);
      _totalItems = await _repo.itemCount();
    } catch (e) {
      debugPrint('❌ Load Building Body Art incomplete error: $e');
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  Future<void> delete(String inspectionId) async {
    await _repo.deleteInspection(inspectionId);
    final id = _userId;
    if (id != null) await load(id);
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

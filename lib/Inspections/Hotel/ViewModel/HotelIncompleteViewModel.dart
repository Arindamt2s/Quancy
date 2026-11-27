import 'package:flutter/foundation.dart';

import 'package:quincy/API/HotelLocalRepository.dart';
import 'package:quincy/Inspections/Hotel/Model/HotelModels.dart';

/// Saved (not yet submitted) Hotel inspections of one user.
class HotelIncompleteViewModel extends ChangeNotifier {
  HotelIncompleteViewModel({HotelLocalRepository? repository})
      : _repo = repository ?? HotelLocalRepository();

  final HotelLocalRepository _repo;

  List<HotelInspectionModel> _all = [];
  Map<String, int> _answered = {};
  Map<String, int> _rooms = {};
  ({int general, int perRoom}) _counts = (general: 0, perRoom: 0);
  String _query = '';
  bool _isLoading = false;
  int? _userId;
  bool _disposed = false;

  bool get isLoading => _isLoading;
  bool get hasData => _all.isNotEmpty;
  int get totalCount => _all.length;

  List<HotelInspectionModel> get incomplete {
    if (_query.isEmpty) return List.unmodifiable(_all);
    return _all.where((i) {
      final text = [
        i.establishmentName,
        i.permitNumber,
        i.address,
        i.inspectorName,
        i.propertyOwner,
      ].join(' ').toLowerCase();
      return text.contains(_query);
    }).toList();
  }

  int answeredCount(String id) => _answered[id] ?? 0;
  int roomCount(String id) => _rooms[id] ?? 0;

  /// Items to answer = general items + items per room × rooms.
  int totalItems(String id) => _counts.general + _counts.perRoom * roomCount(id);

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
      _rooms = await _repo.roomCounts(userId);
      _counts = await _repo.itemCounts();
    } catch (e) {
      debugPrint('❌ Load Hotel incomplete error: $e');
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
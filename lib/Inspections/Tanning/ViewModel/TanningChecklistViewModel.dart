import 'package:flutter/foundation.dart';

import 'package:quincy/API/TanningRepository.dart';
import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/Tanning/Model/TanningChecklistModels.dart';

/// Tanning questions: GET /tanning/items-list (one flat list, no sections).
class TanningChecklistViewModel extends ChangeNotifier {
  TanningChecklistViewModel({TanningRepository? repository})
      : _repo = repository ?? TanningRepository();

  final TanningRepository _repo;

  List<TanningItemModel> _items = [];
  bool _isLoading = false;
  String? _error;
  bool _disposed = false;

  List<TanningItemModel> get items => _items;
  bool get isLoading => _isLoading;
  bool get hasData => _items.isNotEmpty;
  String? get error => _error;
  int get itemCount => _items.length;

  /// Reads what is saved. Never throws, so the Dashboard can run it with
  /// the other startup loads.
  Future<void> loadLocal() async {
    try {
      await loadChecklist();
    } catch (e) {
      debugPrint('❌ Load tanning checklist error: $e');
    }
  }

  Future<List<TanningItemModel>> loadChecklist() async {
    _items = await DBManager.instance.getTanningItems();
    _notify();
    return _items;
  }

  /// Downloads the items. The saved list stays if the download fails.
  Future<bool> sync() async {
    if (_isLoading) return false;
    _isLoading = true;
    _error = null;
    _notify();

    var ok = false;
    try {
      final res = await _repo.fetchItems();
      if (!res.isSuccess) {
        _error = res.error;
      } else if (res.data!.isEmpty) {
        _error = 'No inspection items received.';
      } else {
        await DBManager.instance.saveTanningItems(res.data!);
        _items = await DBManager.instance.getTanningItems();
        ok = true;
      }
    } catch (e) {
      debugPrint('❌ Sync tanning checklist error: $e');
      _error = 'Could not save the inspection items.';
    }

    _isLoading = false;
    _notify();
    return ok;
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

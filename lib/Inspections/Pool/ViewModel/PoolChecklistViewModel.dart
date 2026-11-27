import 'package:flutter/foundation.dart';

import 'package:quincy/API/PoolReposiratory.dart';
import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/Pool/Model/PoolItemModel.dart';

/// Pool questions from GET /pool/items-list.
class PoolChecklistViewModel extends ChangeNotifier {
  final PoolRepository _repo = PoolRepository();

  List<PoolItemModel> _tree = [];
  bool _isLoading = false;
  String? _error;
  bool _disposed = false;

  List<PoolItemModel> get tree => _tree;
  bool get isLoading => _isLoading;
  bool get hasData => _tree.isNotEmpty;
  String? get error => _error;
  int get itemCount => _tree.length;

  /// Reads what is saved. Never throws, so the Dashboard can run it with
  /// the other startup loads.
  Future<void> loadLocal() async {
    try {
      await loadTree();
    } catch (e) {
      debugPrint('❌ Load pool items error: $e');
    }
  }

  Future<List<PoolItemModel>> loadTree() async {
    _tree = await DBManager.instance.getPoolItemTree();
    _notify();
    return _tree;
  }

  Future<bool> sync() async {
    if (_isLoading) return false;
    _isLoading = true;
    _error = null;
    _notify();

    var ok = false;
    try {
      final result = await _repo.fetchItems();
      if (result.isSuccess && result.data!.isNotEmpty) {
        await DBManager.instance.savePoolItems(result.data!);
        _tree = await DBManager.instance.getPoolItemTree();
        ok = true;
      } else {
        _error = result.error ?? 'No inspection items received.';
      }
    } catch (e) {
      debugPrint('❌ Sync pool items error: $e');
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
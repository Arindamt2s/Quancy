import 'package:flutter/foundation.dart';

import 'package:quincy/API/PoolReposiratory.dart';
import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/Pool/Model/PoolPermitModel.dart';

/// Pool permits: offline-first (database, then API).
class PoolPermitViewModel extends ChangeNotifier {
  final PoolRepository _repo = PoolRepository();

  List<PoolPermitModel> _all = [];
  String _query = '';
  bool _isLoading = false;
  bool _initialised = false;
  bool _isOffline = false;
  String? _error;
  bool _disposed = false;

  bool get isLoading => _isLoading;
  bool get initialised => _initialised;
  bool get isOffline => _isOffline;
  String? get error => _error;
  bool get hasData => _all.isNotEmpty;
  int get totalCount => _all.length;

  List<PoolPermitModel> get permits => _query.isEmpty
      ? _all
      : _all.where((p) => p.matches(_query)).toList();

  PoolPermitModel? byId(int id) {
    for (final p in _all) {
      if (p.id == id) return p;
    }
    return null;
  }

  void setQuery(String value) {
    _query = value.trim().toLowerCase();
    _notify();
  }

  Future<void> init() async {
    await loadFromDb();
    await refresh();
  }

  Future<void> loadFromDb() async {
    try {
      _all = await DBManager.instance.getPoolPermits();
    } catch (e) {
      debugPrint('❌ Load pool permits error: $e');
    }
    _initialised = true;
    _notify();
  }

  /// Downloads the list. Saved permits stay if the download fails.
  Future<bool> refresh() async {
    if (_isLoading) return false;
    _isLoading = true;
    _error = null;
    _notify();

    var ok = false;
    try {
      final result = await _repo.fetchPermits();
      if (result.isSuccess) {
        await DBManager.instance.savePoolPermits(result.data!);
        _all = await DBManager.instance.getPoolPermits();
        _isOffline = false;
        ok = true;
      } else {
        _error = result.error;
        _isOffline = result.isOffline;
      }
    } catch (e) {
      debugPrint('❌ Sync pool permits error: $e');
      _error = 'Could not save the permits.';
    }

    _isLoading = false;
    _initialised = true;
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

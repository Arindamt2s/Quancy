import 'package:flutter/foundation.dart';
import 'package:quincy/API/CampApiRepository.dart';
import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/Camp/Database/CampDB.dart';
import 'package:quincy/Inspections/Camp/Model/CampPermitModel.dart';

/// Camp permits: offline-first (SQLite), synced from the API.
class CampPermitViewModel extends ChangeNotifier {
  final CampApiRepository _api;
  final DBManager _db;

  CampPermitViewModel({CampApiRepository? api, DBManager? db})
      : _api = api ?? CampApiRepository(),
        _db = db ?? DBManager.instance;

  List<CampPermitModel> _all = [];
  String _query = '';
  bool _isLoading = false;
  bool _initialised = false;
  bool _disposed = false;
  String? _error;
  int _fetchedCount = 0;

  /// Permits matching the search box.
  List<CampPermitModel> get permits =>
      _query.isEmpty ? _all : _all.where((p) => p.matches(_query)).toList();
  List<CampPermitModel> get allPermits => _all;

  String get query => _query;
  bool get isLoading => _isLoading;
  bool get initialised => _initialised;
  String? get error => _error;
  bool get hasData => _all.isNotEmpty;
  int get totalCount => _all.length;
  int get fetchedCount => _fetchedCount;

  /// Sync failed but saved permits are shown.
  bool get isOffline => _error != null && hasData;

  CampPermitModel? byId(int id) {
    for (final p in _all) {
      if (p.id == id) return p;
    }
    return null;
  }

  void setQuery(String q) {
    final v = q.trim().toLowerCase();
    if (v == _query) return;
    _query = v;
    _notify();
  }

  /// DB first, then the API.
  Future<void> init() async {
    await loadFromDb();
    await syncPermits();
  }

  Future<void> loadFromDb() async {
    try {
      _all = await _db.getCampPermits();
    } catch (e) {
      debugPrint('❌ Camp permits DB read error: $e');
    }
    _initialised = true;
    _notify();
  }

  /// Downloads every page and replaces the camp_permits table.
  Future<bool> syncPermits() async {
    if (_isLoading) return false;
    _isLoading = true;
    _error = null;
    _fetchedCount = 0;
    _notify();
    try {
      final list = await _api.fetchPermits(onProgress: (n) {
        _fetchedCount = n;
        _notify();
      });
      await _db.saveCampPermits(list);
      _all = await _db.getCampPermits();
      debugPrint('✅ Camp permits synced: ${_all.length}');
      return true;
    } catch (e) {
      _error = e is CampApiException ? e.message : 'Could not load permits.';
      debugPrint('❌ Camp permits sync error: $e');
      return false;
    } finally {
      _isLoading = false;
      _initialised = true;
      _notify();
    }
  }

  Future<void> refresh() async {
    await syncPermits();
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

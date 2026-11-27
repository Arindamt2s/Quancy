import 'package:flutter/foundation.dart';

import 'package:quincy/API/ShortTermRentalRepository.dart';
import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/ShortTermRental/Model/ShortTermRentalPermitModel.dart';

/// Short Term Rental permits: offline-first (database, then API).
class ShortTermRentalPermitViewModel extends ChangeNotifier {
  ShortTermRentalPermitViewModel({ShortTermRentalRepository? repository})
      : _repo = repository ?? ShortTermRentalRepository();

  final ShortTermRentalRepository _repo;

  List<ShortTermRentalPermitModel> _all = [];
  String _query = '';
  bool _isLoading = false;
  bool _initialised = false;
  bool _isOffline = false;
  int _fetchedCount = 0;
  String? _error;
  bool _disposed = false;

  bool get isLoading => _isLoading;
  bool get initialised => _initialised;
  bool get isOffline => _isOffline;
  int get fetchedCount => _fetchedCount;
  String? get error => _error;
  bool get hasData => _all.isNotEmpty;
  int get totalCount => _all.length;

  /// Every saved permit, ignoring the search (voice name matching).
  List<ShortTermRentalPermitModel> get allPermits => _all;

  List<ShortTermRentalPermitModel> get permits => _query.isEmpty
      ? _all
      : _all.where((p) => p.matches(_query)).toList();

  ShortTermRentalPermitModel? byId(int id) {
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
      _all = await DBManager.instance.getShortTermRentalPermits();
    } catch (e) {
      debugPrint('❌ Load shortTermRental permits error: $e');
    }
    _initialised = true;
    _notify();
  }

  /// Downloads the list. Saved permits stay if the download fails.
  Future<bool> refresh() async {
    if (_isLoading) return false;
    _isLoading = true;
    _fetchedCount = 0;
    _error = null;
    _notify();

    var ok = false;
    try {
      final result = await _repo.fetchPermits(onProgress: (n) {
        _fetchedCount = n;
        _notify();
      });
      if (result.isSuccess) {
        await DBManager.instance.saveShortTermRentalPermits(result.data!);
        _all = await DBManager.instance.getShortTermRentalPermits();
        _isOffline = false;
        ok = true;
      } else {
        _error = result.error;
        _isOffline = result.isOffline;
      }
    } catch (e) {
      debugPrint('❌ Sync shortTermRental permits error: $e');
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

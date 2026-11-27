import 'package:flutter/foundation.dart';

import 'package:quincy/API/BodyArtApiClient.dart';
import 'package:quincy/API/HotelLocalRepository.dart';
import 'package:quincy/API/HotelRepository.dart';
import 'package:quincy/Inspections/Hotel/Model/HotelModels.dart';
import 'package:quincy/Inspections/Hotel/ViewModel/HotelChecklistViewModel.dart';

/// Hotel permit list (offline-first).
class HotelPermitViewModel extends ChangeNotifier {
  HotelPermitViewModel({
    HotelPermitRepository? api,
    HotelLocalRepository? local,
    HotelChecklistViewModel? checklist,
  })  : _api = api ?? HotelPermitRepository(),
        _local = local ?? HotelLocalRepository(),
        _ownsChecklist = checklist == null,
        _checklist = checklist ?? HotelChecklistViewModel();

  final HotelPermitRepository _api;
  final HotelLocalRepository _local;
  final HotelChecklistViewModel _checklist;
  final bool _ownsChecklist;

  List<HotelPermitModel> _all = [];
  String _query = '';
  bool _initialised = false;
  bool _isLoading = false;
  bool _isOffline = false;
  String? _error;
  bool _disposed = false;

  bool get initialised => _initialised;
  bool get isLoading => _isLoading;
  bool get isOffline => _isOffline;
  String? get error => _error;
  bool get hasData => _all.isNotEmpty;
  int get totalCount => _all.length;
  List<HotelPermitModel> get allPermits => List.unmodifiable(_all);

  /// Dashboard sync: permits only.
  Future<void> syncPermits() => refresh(withChecklist: false);

  List<HotelPermitModel> get permits {
    if (_query.isEmpty) return List.unmodifiable(_all);
    return _all.where((p) => p.searchText.contains(_query)).toList();
  }

  HotelPermitModel? byId(int id) {
    for (final p in _all) {
      if (p.id == id) return p;
    }
    return null;
  }

  void setQuery(String q) {
    _query = q.trim().toLowerCase();
    _notify();
  }

  Future<void> init() async {
    await loadFromDb();
    await refresh();
  }

  Future<void> loadFromDb() async {
    try {
      _all = await _local.loadPermits();
    } catch (e) {
      debugPrint('❌ Load Hotel permits error: $e');
    }
    _initialised = true;
    _notify();
  }

  Future<void> refresh({bool withChecklist = true}) async {
    if (_isLoading) return;
    _isLoading = true;
    _error = null;
    _notify();
    try {
      final token = await BodyArtApiClient.accessToken();
      if (token == null) {
        _error = 'Session expired. Please log in again.';
        _isOffline = true;
        return;
      }
      final res = await _api.fetchAll(token: token);
      if (res.isSuccess) {
        await _local.savePermits(res.data ?? []);
        _all = await _local.loadPermits();
        _isOffline = false;
      } else {
        _error = res.message;
        _isOffline = true;
      }
      if (withChecklist) await _checklist.sync(token: token);
    } catch (e) {
      debugPrint('❌ Refresh Hotel permits error: $e');
      _error = 'Could not download permits.';
      _isOffline = true;
    } finally {
      _isLoading = false;
      _initialised = true;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    if (_ownsChecklist) _checklist.dispose();
    super.dispose();
  }
}

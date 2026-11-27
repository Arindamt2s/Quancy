import 'package:flutter/foundation.dart';

import 'package:quincy/API/BodyArtApiClient.dart';
import 'package:quincy/API/BuildingBodyArtLocalRepository.dart';
import 'package:quincy/API/BuildingBodyArtRepository.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtPermitModel.dart';
import 'package:quincy/Inspections/BodyArtBuilding/ViewModel/BuildingBodyArtChecklistViewModel.dart';

/// Body Art Building permit list (offline-first).
///
/// * [loadFromDb] shows the saved permits right away.
/// * [refresh] downloads permits (and the checklist) and saves them.
///   Without internet the saved list stays and [isOffline] is true.
class BuildingBodyArtPermitViewModel extends ChangeNotifier {
  BuildingBodyArtPermitViewModel({
    BuildingBodyArtPermitRepository? api,
    BuildingBodyArtLocalRepository? local,
    BuildingBodyArtChecklistViewModel? checklist,
  })  : _api = api ?? BuildingBodyArtPermitRepository(),
        _local = local ?? BuildingBodyArtLocalRepository(),
        _ownsChecklist = checklist == null,
        _checklist = checklist ?? BuildingBodyArtChecklistViewModel();

  final BuildingBodyArtPermitRepository _api;
  final BuildingBodyArtLocalRepository _local;
  final BuildingBodyArtChecklistViewModel _checklist;
  final bool _ownsChecklist;

  List<BodyArtPermitModel> _all = [];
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
  String get query => _query;

  List<BodyArtPermitModel> get allPermits => List.unmodifiable(_all);

  /// Dashboard sync: permits only.
  Future<void> syncPermits() => refresh(withChecklist: false);

  List<BodyArtPermitModel> get permits {
    if (_query.isEmpty) return List.unmodifiable(_all);
    return _all.where((p) => p.searchText.contains(_query)).toList();
  }

  BodyArtPermitModel? byId(int id) {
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
      debugPrint('❌ Load Building Body Art permits error: $e');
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

      final result = await _api.fetchAll(token: token);
      if (result.isSuccess) {
        await _local.savePermits(result.data ?? []);
        _all = await _local.loadPermits(); // sorted by facility name
        _isOffline = false;
      } else {
        _error = result.message;
        _isOffline = true;
      }

      if (withChecklist) await _checklist.sync(token: token);
    } catch (e) {
      debugPrint('❌ Refresh Building Body Art permits error: $e');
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

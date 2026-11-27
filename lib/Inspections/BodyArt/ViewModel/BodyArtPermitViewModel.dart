import 'package:flutter/foundation.dart';


import 'package:quincy/API/BodyArtApiClient.dart';
import 'package:quincy/API/BodyArtPermitRepository.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtPermitModel.dart';
import 'package:quincy/Inspections/BodyArt/ViewModel/BodyArtChecklistViewModel.dart';

/// Body Art permit list (offline-first).
///
/// * [loadFromDb] shows the saved permits right away.
/// * [refresh] downloads permits (and the checklist items) and saves them.
///   Without internet the saved list stays and [isOffline] is true.
class BodyArtPermitViewModel extends ChangeNotifier {
  BodyArtPermitViewModel({
    BodyArtPermitRepository? repository,
    BodyArtChecklistViewModel? checklist,
  })  : _repo = repository ?? BodyArtPermitRepository(),
        _checklist = checklist ?? BodyArtChecklistViewModel();

  final BodyArtPermitRepository _repo;
  final BodyArtChecklistViewModel _checklist;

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

  /// Every saved permit (voice name matching on the Dashboard).
  List<BodyArtPermitModel> get allPermits => List.unmodifiable(_all);

  /// Dashboard sync: permits only (the Dashboard syncs the checklist
  /// with its own BodyArtChecklistViewModel).
  Future<void> syncPermits() => refresh(withChecklist: false);

  /// Permits matching the search box.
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

  /// Saved permits first, then a refresh from the server.
  Future<void> init() async {
    await loadFromDb();
    await refresh();
  }

  Future<void> loadFromDb() async {
    try {
      _all = await _repo.loadSaved();
    } catch (e) {
      debugPrint('❌ Load Body Art permits error: $e');
    }
    _initialised = true;
    _notify();
  }

  /// Downloads permits (and, when [withChecklist], the checklist items).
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

      final result = await _repo.fetchAll(token: token);
      if (result.isSuccess) {
        _all = result.data ?? [];
        await _repo.save(_all);
        _isOffline = false;
      } else {
        _error = result.error;
        _isOffline = true;
      }

      // Checklist items are needed offline too → sync them with the permits.
      if (withChecklist) await _checklist.sync(token: token);
    } catch (e) {
      debugPrint('❌ Refresh Body Art permits error: $e');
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
    super.dispose();
  }
}

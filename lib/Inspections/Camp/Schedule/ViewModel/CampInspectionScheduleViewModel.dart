import 'package:flutter/foundation.dart';
import 'package:quincy/API/CampApiRepository.dart';
import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/Camp/Database/CampDB.dart';
import 'package:quincy/Inspections/Camp/Schedule/Model/CampInspectionScheduleModel.dart';

/// Filter chips on the Camp schedules screen.
enum CampScheduleFilter {
  upcoming('Upcoming'),
  today('Today'),
  past('Past'),
  all('All');

  final String label;
  const CampScheduleFilter(this.label);
}

/// Camp inspection schedules: offline-first, paged download.
class CampInspectionScheduleViewModel extends ChangeNotifier {
  final CampApiRepository _api;
  final DBManager _db;
  final int? inspectorId;

  CampInspectionScheduleViewModel({
    this.inspectorId,
    CampApiRepository? api,
    DBManager? db,
  })  : _api = api ?? CampApiRepository(),
        _db = db ?? DBManager.instance;

  List<CampInspectionScheduleModel> _all = [];
  String _query = '';
  CampScheduleFilter _filter = CampScheduleFilter.upcoming;
  bool _isLoading = false;
  bool _initialised = false;
  bool _disposed = false;
  String? _error;
  int _fetchedCount = 0;

  List<CampInspectionScheduleModel> get schedules => _all;
  String get query => _query;
  CampScheduleFilter get filter => _filter;
  bool get isLoading => _isLoading;
  bool get initialised => _initialised;
  String? get error => _error;
  bool get hasData => _all.isNotEmpty;
  int get totalCount => _all.length;
  int get fetchedCount => _fetchedCount;

  /// Sync failed, saved rows are shown.
  bool get showingCached => _error != null && hasData;

  void setQuery(String q) {
    _query = q.trim();
    _notify();
  }

  void setFilter(CampScheduleFilter f) {
    if (f == _filter) return;
    _filter = f;
    _notify();
  }

  /// Filtered + searched schedules grouped by date (yyyy-MM-dd).
  /// Upcoming / Today ascending, Past / All newest first.
  Map<String, List<CampInspectionScheduleModel>> get grouped {
    final now = DateTime.now();
    final today =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final q = _query.toLowerCase();

    final list = _all.where((s) {
      if (!s.matches(q)) return false;
      final d = s.dateKey;
      return switch (_filter) {
        CampScheduleFilter.upcoming => d.isEmpty || d.compareTo(today) >= 0,
        CampScheduleFilter.today => d == today,
        CampScheduleFilter.past => d.isNotEmpty && d.compareTo(today) < 0,
        CampScheduleFilter.all => true,
      };
    }).toList();

    final desc = _filter == CampScheduleFilter.past ||
        _filter == CampScheduleFilter.all;
    list.sort((a, b) =>
        desc ? b.dateKey.compareTo(a.dateKey) : a.dateKey.compareTo(b.dateKey));

    final map = <String, List<CampInspectionScheduleModel>>{};
    for (final s in list) {
      map.putIfAbsent(s.dateKey, () => []).add(s);
    }
    return map;
  }

  Future<void> init() async {
    await loadFromDb();
    await syncSchedules();
  }

  Future<void> loadFromDb() async {
    try {
      _all = await _db.getCampInspectionSchedules(inspectorId: inspectorId);
    } catch (e) {
      debugPrint('❌ Camp schedules DB read error: $e');
    }
    _initialised = true;
    _notify();
  }

  Future<bool> syncSchedules() async {
    if (_isLoading) return false;
    _isLoading = true;
    _error = null;
    _fetchedCount = 0;
    _notify();
    try {
      final list = await _api.fetchSchedules(onProgress: (n) {
        _fetchedCount = n;
        _notify();
      });
      await _db.saveCampInspectionSchedules(list);
      _all = await _db.getCampInspectionSchedules(inspectorId: inspectorId);
      return true;
    } catch (e) {
      _error =
          e is CampApiException ? e.message : 'Could not load schedules.';
      debugPrint('❌ Camp schedules sync error: $e');
      return false;
    } finally {
      _isLoading = false;
      _initialised = true;
      _notify();
    }
  }

  Future<void> refresh() async {
    await syncSchedules();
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

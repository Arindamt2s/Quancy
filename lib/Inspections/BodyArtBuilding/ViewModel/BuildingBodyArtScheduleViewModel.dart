import 'package:flutter/foundation.dart';

import 'package:quincy/API/BodyArtApiClient.dart';
import 'package:quincy/API/BuildingBodyArtLocalRepository.dart';
import 'package:quincy/API/BuildingBodyArtRepository.dart';
import 'package:quincy/Inspections/BodyArtBuilding/Model/BuildingBodyArtModels.dart';

/// Schedule list date filter (chips under the search box).
enum BuildingBodyArtScheduleRange {
  /// Today and later (+ schedules without a date). Default.
  upcoming('Upcoming'),

  /// Only today.
  today('Today'),

  /// Before today.
  past('Past'),

  /// Everything.
  all('All');

  const BuildingBodyArtScheduleRange(this.label);
  final String label;
}

/// Body Art Building inspection schedules (offline-first).
class BuildingBodyArtScheduleViewModel extends ChangeNotifier {
  BuildingBodyArtScheduleViewModel({
    BuildingBodyArtScheduleRepository? api,
    BuildingBodyArtLocalRepository? local,
  })  : _api = api ?? BuildingBodyArtScheduleRepository(),
        _local = local ?? BuildingBodyArtLocalRepository();

  final BuildingBodyArtScheduleRepository _api;
  final BuildingBodyArtLocalRepository _local;

  List<BuildingBodyArtScheduleModel> _all = [];
  String _query = '';
  BuildingBodyArtScheduleRange _range = BuildingBodyArtScheduleRange.upcoming;
  int? _userId;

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

  BuildingBodyArtScheduleRange get range => _range;

  /// Schedules matching the date chip and the search.
  /// Upcoming / Today: soonest first. Past: most recent first.
  /// All: upcoming first (soonest first), then past (most recent first).
  List<BuildingBodyArtScheduleModel> get schedules {
    final today = _today();
    final list = _all.where((s) {
      if (!_inRange(_dateOf(s), today, _range)) return false;
      return _query.isEmpty || s.searchText.contains(_query);
    }).toList();

    int byDate(BuildingBodyArtScheduleModel a, BuildingBodyArtScheduleModel b,
        {bool desc = false}) {
      final da = _dateOf(a), db = _dateOf(b);
      if (da == null && db == null) return a.id.compareTo(b.id);
      if (da == null) return 1; // no date → last
      if (db == null) return -1;
      final c = desc ? db.compareTo(da) : da.compareTo(db);
      return c != 0 ? c : a.id.compareTo(b.id);
    }

    list.sort((a, b) {
      switch (_range) {
        case BuildingBodyArtScheduleRange.past:
          return byDate(a, b, desc: true);
        case BuildingBodyArtScheduleRange.all:
          final pa = _isPast(_dateOf(a), today), pb = _isPast(_dateOf(b), today);
          if (pa != pb) return pa ? 1 : -1;
          return byDate(a, b, desc: pa);
        default:
          return byDate(a, b);
      }
    });
    return list;
  }

  /// How many schedules a chip would show (search applied).
  int countFor(BuildingBodyArtScheduleRange r) {
    final today = _today();
    return _all.where((s) {
      if (!_inRange(_dateOf(s), today, r)) return false;
      return _query.isEmpty || s.searchText.contains(_query);
    }).length;
  }

  void setRange(BuildingBodyArtScheduleRange r) {
    if (_range == r) return;
    _range = r;
    _notify();
  }

  // ---------------- Date helpers ----------------

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  static bool _isPast(DateTime? d, DateTime today) =>
      d != null && d.isBefore(today);

  static bool _inRange(
      DateTime? d, DateTime today, BuildingBodyArtScheduleRange r) {
    switch (r) {
      case BuildingBodyArtScheduleRange.all:
        return true;
      case BuildingBodyArtScheduleRange.today:
        return d != null && d == today;
      case BuildingBodyArtScheduleRange.past:
        return _isPast(d, today);
      case BuildingBodyArtScheduleRange.upcoming:
        return d == null || !d.isBefore(today); // no date → keep visible
    }
  }

  /// Schedule day (time ignored). Accepts yyyy-MM-dd (+ time),
  /// MM-dd-yyyy and MM/dd/yyyy.
  static DateTime? _dateOf(BuildingBodyArtScheduleModel s) {
    final t = s.scheduleDate?.trim() ?? '';
    if (t.isEmpty) return null;
    final iso = DateTime.tryParse(t);
    if (iso != null) {
      final local = iso.isUtc ? iso.toLocal() : iso;
      return DateTime(local.year, local.month, local.day);
    }
    final m = RegExp(r'^(\d{1,2})[-/](\d{1,2})[-/](\d{4})').firstMatch(t);
    if (m == null) return null;
    return DateTime(int.parse(m[3]!), int.parse(m[1]!), int.parse(m[2]!));
  }

  void setQuery(String q) {
    _query = q.trim().toLowerCase();
    _notify();
  }

  Future<void> init({int? userId}) async {
    _userId = userId;
    await loadFromDb();
    await refresh();
  }

  /// Logged-in user (kept for the Dashboard; the list shows all schedules).
  void setUserId(int? userId) {
    if (_userId == userId) return;
    _userId = userId;
    _notify();
  }

  /// Dashboard sync (same name as the other schedule ViewModels).
  Future<void> syncSchedules() => refresh();

  Future<void> loadFromDb() async {
    try {
      _all = await _local.loadSchedules();
    } catch (e) {
      debugPrint('❌ Load Building Body Art schedules error: $e');
    }
    _initialised = true;
    _notify();
  }

  Future<void> refresh() async {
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
        _all = res.data ?? [];
        await _local.saveSchedules(_all);
        _isOffline = false;
      } else {
        _error = res.message;
        _isOffline = true;
      }
    } catch (e) {
      debugPrint('❌ Refresh Building Body Art schedules error: $e');
      _error = 'Could not download schedules.';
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

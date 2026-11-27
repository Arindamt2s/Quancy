import 'package:flutter/foundation.dart';

import 'package:quincy/API/BodyArtApiClient.dart';
import 'package:quincy/API/HotelLocalRepository.dart';
import 'package:quincy/API/HotelRepository.dart';
import 'package:quincy/Inspections/Hotel/Model/HotelModels.dart';

/// Schedule list date filter (chips under the search box).
enum HotelScheduleRange {
  upcoming('Upcoming'), // today and later (+ no date). Default.
  today('Today'),
  past('Past'),
  all('All');

  const HotelScheduleRange(this.label);
  final String label;
}

/// Hotel inspection schedules (offline-first).
class HotelScheduleViewModel extends ChangeNotifier {
  HotelScheduleViewModel({
    HotelScheduleRepository? api,
    HotelLocalRepository? local,
  })  : _api = api ?? HotelScheduleRepository(),
        _local = local ?? HotelLocalRepository();

  final HotelScheduleRepository _api;
  final HotelLocalRepository _local;

  List<HotelScheduleModel> _all = [];
  String _query = '';
  HotelScheduleRange _range = HotelScheduleRange.upcoming;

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
  HotelScheduleRange get range => _range;

  /// Schedules matching the date chip and the search.
  List<HotelScheduleModel> get schedules {
    final today = _today();
    final list = _all
        .where((s) =>
            _inRange(_dateOf(s), today, _range) &&
            (_query.isEmpty || s.searchText.contains(_query)))
        .toList();

    int byDate(HotelScheduleModel a, HotelScheduleModel b, {bool desc = false}) {
      final da = _dateOf(a), db = _dateOf(b);
      if (da == null && db == null) return a.id.compareTo(b.id);
      if (da == null) return 1;
      if (db == null) return -1;
      final c = desc ? db.compareTo(da) : da.compareTo(db);
      return c != 0 ? c : a.id.compareTo(b.id);
    }

    list.sort((a, b) {
      switch (_range) {
        case HotelScheduleRange.past:
          return byDate(a, b, desc: true);
        case HotelScheduleRange.all:
          final pa = _isPast(_dateOf(a), today), pb = _isPast(_dateOf(b), today);
          if (pa != pb) return pa ? 1 : -1;
          return byDate(a, b, desc: pa);
        default:
          return byDate(a, b);
      }
    });
    return list;
  }

  int countFor(HotelScheduleRange r) {
    final today = _today();
    return _all
        .where((s) =>
            _inRange(_dateOf(s), today, r) &&
            (_query.isEmpty || s.searchText.contains(_query)))
        .length;
  }

  void setRange(HotelScheduleRange r) {
    if (_range == r) return;
    _range = r;
    _notify();
  }

  void setQuery(String q) {
    _query = q.trim().toLowerCase();
    _notify();
  }

  /// Dashboard sync (same name as the other schedule ViewModels).
  Future<void> syncSchedules() => refresh();

  Future<void> init() async {
    await loadFromDb();
    await refresh();
  }

  Future<void> loadFromDb() async {
    try {
      _all = await _local.loadSchedules();
    } catch (e) {
      debugPrint('❌ Load Hotel schedules error: $e');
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
        await _local.saveSchedules(res.data ?? []);
        _all = await _local.loadSchedules(); // joined with the permits
        _isOffline = false;
      } else {
        _error = res.message;
        _isOffline = true;
      }
    } catch (e) {
      debugPrint('❌ Refresh Hotel schedules error: $e');
      _error = 'Could not download schedules.';
      _isOffline = true;
    } finally {
      _isLoading = false;
      _initialised = true;
      _notify();
    }
  }

  // ---------------- Date helpers ----------------

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  static bool _isPast(DateTime? d, DateTime today) => d != null && d.isBefore(today);

  static bool _inRange(DateTime? d, DateTime today, HotelScheduleRange r) {
    switch (r) {
      case HotelScheduleRange.all:
        return true;
      case HotelScheduleRange.today:
        return d != null && d == today;
      case HotelScheduleRange.past:
        return _isPast(d, today);
      case HotelScheduleRange.upcoming:
        return d == null || !d.isBefore(today);
    }
  }

  /// yyyy-MM-dd (+ time), MM-dd-yyyy or MM/dd/yyyy → day.
  static DateTime? _dateOf(HotelScheduleModel s) {
    final t = s.scheduleDate?.trim() ?? '';
    if (t.isEmpty) return null;
    final iso = DateTime.tryParse(t);
    if (iso != null) {
      final l = iso.isUtc ? iso.toLocal() : iso;
      return DateTime(l.year, l.month, l.day);
    }
    final m = RegExp(r'^(\d{1,2})[-/](\d{1,2})[-/](\d{4})').firstMatch(t);
    if (m == null) return null;
    return DateTime(int.parse(m[3]!), int.parse(m[1]!), int.parse(m[2]!));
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

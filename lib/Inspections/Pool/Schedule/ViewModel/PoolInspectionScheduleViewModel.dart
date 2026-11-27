import 'package:flutter/foundation.dart';

import 'package:quincy/API/PoolReposiratory.dart';
import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/Pool/Schedule/Model/PoolInspectionScheduleModel.dart';

enum PoolScheduleFilter {
  upcoming('Upcoming'),
  today('Today'),
  past('Past'),
  all('All');

  const PoolScheduleFilter(this.label);
  final String label;
}

/// Pool inspection schedules: database first, then API.
class PoolInspectionScheduleViewModel extends ChangeNotifier {
  PoolInspectionScheduleViewModel({this.inspectorId});

  final int? inspectorId;
  final PoolRepository _repo = PoolRepository();

  List<PoolInspectionScheduleModel> _all = [];
  PoolScheduleFilter _filter = PoolScheduleFilter.upcoming;
  String _query = '';
  bool _isLoading = false;
  bool _initialised = false;
  int _fetchedCount = 0;
  String? _error;
  bool _disposed = false;

  PoolScheduleFilter get filter => _filter;
  String get query => _query;
  bool get isLoading => _isLoading;
  bool get initialised => _initialised;
  int get fetchedCount => _fetchedCount;
  String? get error => _error;
  bool get hasData => _all.isNotEmpty;
  int get totalCount => _all.length;
  bool get showingCached => _error != null && hasData;

  String _todayKey() {
    final d = DateTime.now();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }

  bool _passesFilter(PoolInspectionScheduleModel s, String today) {
    switch (_filter) {
      case PoolScheduleFilter.upcoming:
        return s.dateKey.isEmpty || s.dateKey.compareTo(today) > 0;
      case PoolScheduleFilter.today:
        return s.dateKey == today;
      case PoolScheduleFilter.past:
        return s.dateKey.isNotEmpty && s.dateKey.compareTo(today) < 0;
      case PoolScheduleFilter.all:
        return true;
    }
  }

  /// Date → schedules. Past dates are shown newest first.
  Map<String, List<PoolInspectionScheduleModel>> get grouped {
    final today = _todayKey();
    final lower = _query.toLowerCase();
    final list = _all
        .where((s) => _passesFilter(s, today) && s.matches(lower))
        .toList();
    if (_filter == PoolScheduleFilter.past) {
      list.sort((a, b) => b.dateKey.compareTo(a.dateKey));
    }
    final map = <String, List<PoolInspectionScheduleModel>>{};
    for (final s in list) {
      map.putIfAbsent(s.dateKey, () => []).add(s);
    }
    return map;
  }

  void setQuery(String value) {
    _query = value;
    _notify();
  }

  void setFilter(PoolScheduleFilter value) {
    _filter = value;
    _notify();
  }

  Future<void> init() async {
    await loadFromDb();
    await refresh();
  }

  Future<void> loadFromDb() async {
    try {
      _all = await DBManager.instance
          .getPoolInspectionSchedules(inspectorId: inspectorId);
    } catch (e) {
      debugPrint('❌ Load pool schedules error: $e');
    }
    _initialised = true;
    _notify();
  }

  Future<void> refresh() async {
    if (_isLoading) return;
    _isLoading = true;
    _fetchedCount = 0;
    _error = null;
    _notify();

    try {
      final result = await _repo.fetchSchedules(onProgress: (count) {
        _fetchedCount = count;
        _notify();
      });
      if (result.isSuccess) {
        await DBManager.instance.savePoolInspectionSchedules(result.data!);
        _all = await DBManager.instance
            .getPoolInspectionSchedules(inspectorId: inspectorId);
      } else {
        _error = result.error;
      }
    } catch (e) {
      debugPrint('❌ Sync pool schedules error: $e');
      _error = 'Could not save the schedules.';
    }

    _isLoading = false;
    _initialised = true;
    _notify();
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
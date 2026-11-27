import 'package:flutter/foundation.dart';

import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/Rodent/Database/RodentDB.dart';
import 'package:quincy/Inspections/Rodent/Model/RodentModels.dart';
import 'package:quincy/Inspections/Rodent/ViewModel/RodentDataViewModel.dart';

/// Filter chips of the Schedule list.
enum RodentScheduleFilter { all, pending, inspected }

/// One row of the Schedule list: the schedule and its complaint
/// (schedule.complaint_id == complaint.id).
class RodentScheduleEntry {
  final RodentScheduleModel schedule;
  final RodentComplaintModel? complaint;
  final String inspectorName;

  /// A saved, not-yet-submitted inspection of this schedule on this device.
  final RodentInspectionModel? draft;

  const RodentScheduleEntry({
    required this.schedule,
    this.complaint,
    this.inspectorName = '',
    this.draft,
  });

  String get complaintNumber =>
      complaint?.complaintNumber ?? schedule.jobCode ?? 'Schedule #${schedule.id}';

  String get address => complaint?.establishmentAddress ?? '';
  String get complainant => complaint?.complainant ?? '';
  String get nature => complaint?.natureOfComplaint ?? '';

  bool matches(String q) {
    if (q.isEmpty) return true;
    return [
      complaintNumber,
      schedule.jobCode,
      address,
      complainant,
      nature,
      inspectorName,
      schedule.scheduleDate,
    ].any((v) => (v ?? '').toLowerCase().contains(q));
  }
}

/// Rodent → Schedule: list of schedules (offline), search, filter and
/// pull-to-refresh download. Tap → RodentDetailsScreen(schedule: …).
class RodentScheduleViewModel extends ChangeNotifier {
  List<RodentScheduleEntry> _all = [];
  String _query = '';
  RodentScheduleFilter _filter = RodentScheduleFilter.all;
  bool _isLoading = false;
  bool _isSyncing = false;
  String? _error;
  int? _userId;
  bool _disposed = false;

  bool get isLoading => _isLoading;
  bool get isSyncing => _isSyncing;
  String? get error => _error;
  String get query => _query;
  RodentScheduleFilter get filter => _filter;
  int? get userId => _userId;
  int get totalCount => _all.length;

  List<RodentScheduleEntry> get schedules {
    final q = _query.trim().toLowerCase();
    return _all.where((e) {
      switch (_filter) {
        case RodentScheduleFilter.pending:
          if (e.schedule.isInspected) return false;
          break;
        case RodentScheduleFilter.inspected:
          if (!e.schedule.isInspected) return false;
          break;
        case RodentScheduleFilter.all:
          break;
      }
      return e.matches(q);
    }).toList();
  }

  int countFor(RodentScheduleFilter f) {
    switch (f) {
      case RodentScheduleFilter.all:
        return _all.length;
      case RodentScheduleFilter.pending:
        return _all.where((e) => !e.schedule.isInspected).length;
      case RodentScheduleFilter.inspected:
        return _all.where((e) => e.schedule.isInspected).length;
    }
  }

  void setQuery(String v) {
    _query = v;
    _notify();
  }

  void setFilter(RodentScheduleFilter f) {
    if (_filter == f) return;
    _filter = f;
    _notify();
  }

  /// Reads schedules, complaints, inspectors and drafts from the device.
  /// Downloads first when nothing is saved yet.
  Future<void> load({int? userId}) async {
    _isLoading = true;
    _notify();
    _userId = userId ?? _userId ?? await DBManager.instance.getLoggedInUserId();
    await _readLocal();
    if (_all.isEmpty) await sync(showLoading: false);
    _isLoading = false;
    _notify();
  }

  /// Downloads complaints, schedules and the checklist, then re-reads.
  Future<bool> sync({bool showLoading = true}) async {
    if (_isSyncing) return false;
    _isSyncing = true;
    _error = null;
    if (showLoading) _notify();
    final vm = RodentDataViewModel();
    var ok = false;
    try {
      ok = await vm.sync();
      if (!ok) _error = vm.error ?? 'Download failed. Check the internet.';
    } catch (e) {
      debugPrint('❌ Sync rodent schedules error: $e');
      _error = 'Download failed. Check the internet.';
    } finally {
      vm.dispose();
    }
    await _readLocal();
    _isSyncing = false;
    _notify();
    return ok;
  }

  /// Re-reads after coming back from the details screen (drafts change).
  Future<void> refreshLocal() async {
    await _readLocal();
    _notify();
  }

  Future<void> _readLocal() async {
    try {
      final schedules = await RodentDB.getSchedules();
      final complaints = {
        for (final c in await RodentDB.getComplaints()) c.id: c,
      };

      final inspectorNames = <int, String>{};
      try {
        for (final i in await DBManager.instance.getInspectors()) {
          inspectorNames[i.id] = i.fullName.trim();
        }
      } catch (e) {
        debugPrint('❌ Load inspectors error: $e');
      }

      final drafts = <int, RodentInspectionModel>{};
      final uid = _userId;
      if (uid != null) {
        for (final d in await RodentDB.getIncompleteInspections(uid)) {
          final sid = d.scheduleId;
          // Newest first → keep the first one per schedule.
          if (sid != null && !drafts.containsKey(sid)) drafts[sid] = d;
        }
      }

      _all = schedules.map((s) {
        final c = s.complaintId == null ? null : complaints[s.complaintId];
        final inspectorId = s.inspectorId ?? c?.investigatedBy;
        return RodentScheduleEntry(
          schedule: s,
          complaint: c ?? s.embeddedComplaint,
          inspectorName:
              inspectorId == null ? '' : (inspectorNames[inspectorId] ?? ''),
          draft: drafts[s.id],
        );
      }).toList();
    } catch (e) {
      debugPrint('❌ Load rodent schedules error: $e');
      _all = [];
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

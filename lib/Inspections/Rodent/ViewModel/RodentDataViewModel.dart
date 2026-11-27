import 'package:flutter/foundation.dart';

import 'package:quincy/API/RodentRepository.dart';
import 'package:quincy/Inspections/Rodent/Database/RodentDB.dart';
import 'package:quincy/Inspections/Rodent/Model/RodentModels.dart';

/// Rodent offline data for the Dashboard: complaints (Establishment
/// dropdown), schedules (complaint → schedule_id) and the checklist.
///
/// Dashboard: `await rodentDataVM.loadLocal();` at start-up and
/// `await rodentDataVM.sync();` with the other syncs.
class RodentDataViewModel extends ChangeNotifier {
  RodentDataViewModel({RodentRepository? repository})
      : _repo = repository ?? RodentRepository();

  final RodentRepository _repo;

  List<RodentComplaintModel> _complaints = [];
  int _scheduleCount = 0;
  int _sectionCount = 0;
  int _itemCount = 0;
  bool _isLoading = false;
  String? _error;
  String _progress = '';
  bool _disposed = false;

  List<RodentComplaintModel> get complaints => _complaints;
  int get complaintCount => _complaints.length;
  int get scheduleCount => _scheduleCount;
  int get sectionCount => _sectionCount;
  int get itemCount => _itemCount;

  /// Something is saved (Dashboard loader: offline vs failed).
  bool get hasData => _complaints.isNotEmpty || _itemCount > 0;
  bool get hasChecklist => _itemCount > 0;
  bool get isLoading => _isLoading;
  String? get error => _error;

  /// "Complaints 12…" while syncing (for a status line).
  String get progress => _progress;

  /// Reads what is saved. Never throws.
  Future<void> loadLocal() async {
    try {
      _complaints = await RodentDB.getComplaints();
      _scheduleCount = (await RodentDB.getSchedules()).length;
      _sectionCount = (await RodentDB.getChecklist()).length;
      _itemCount = await RodentDB.countActiveItems();
    } catch (e) {
      debugPrint('❌ Load rodent data error: $e');
    }
    _notify();
  }

  /// Downloads complaints, schedules and the checklist. Each part that
  /// fails keeps its saved data; returns true when all three succeeded.
  Future<bool> sync() async {
    if (_isLoading) return false;
    _isLoading = true;
    _error = null;
    _notify();

    final errors = <String>[];
    try {
      _progress = 'Complaints…';
      _notify();
      final c = await _repo.fetchComplaints(onProgress: (n) {
        _progress = 'Complaints $n…';
        _notify();
      });
      if (c.isSuccess) {
        await RodentDB.saveComplaints(c.data!);
      } else {
        errors.add(c.error ?? 'Complaints failed.');
      }

      _progress = 'Schedules…';
      _notify();
      final s = await _repo.fetchSchedules(onProgress: (n) {
        _progress = 'Schedules $n…';
        _notify();
      });
      if (s.isSuccess) {
        await RodentDB.saveSchedules(s.data!);
      } else {
        errors.add(s.error ?? 'Schedules failed.');
      }

      _progress = 'Inspection items…';
      _notify();
      if (!await syncChecklist()) errors.add('Inspection items failed.');
    } catch (e) {
      debugPrint('❌ Sync rodent data error: $e');
      errors.add('Could not save the rodent data.');
    }

    await loadLocal();
    _error = errors.isEmpty ? null : errors.first;
    _progress = '';
    _isLoading = false;
    _notify();
    return errors.isEmpty;
  }

  /// Sections + items; both must succeed, otherwise the saved checklist
  /// is kept.
  Future<bool> syncChecklist() async {
    try {
      final sectionsFuture = _repo.fetchSections();
      final itemsFuture = _repo.fetchItems();
      final sections = await sectionsFuture;
      final items = await itemsFuture;
      if (!sections.isSuccess || !items.isSuccess) return false;
      if (sections.data!.isEmpty || items.data!.isEmpty) return false;
      await RodentDB.saveChecklist(sections.data!, items.data!);
      _itemCount = await RodentDB.countActiveItems();
      return true;
    } catch (e) {
      debugPrint('❌ Sync rodent checklist error: $e');
      return false;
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

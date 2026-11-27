import 'package:flutter/foundation.dart';

import 'package:quincy/API/RoomingRepository.dart';
import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/Rooming/Model/RoomingChecklistModels.dart';

/// Rooming questions: GET /rooming/section-list + /rooming/items-list,
/// saved together and read back as sections with their items.
class RoomingChecklistViewModel extends ChangeNotifier {
  RoomingChecklistViewModel({RoomingRepository? repository})
      : _repo = repository ?? RoomingRepository();

  final RoomingRepository _repo;

  List<RoomingSectionModel> _sections = [];
  bool _isLoading = false;
  String? _error;
  bool _disposed = false;

  List<RoomingSectionModel> get sections => _sections;
  bool get isLoading => _isLoading;
  bool get hasData => _sections.isNotEmpty;
  String? get error => _error;
  int get sectionCount => _sections.length;
  int get itemCount => _sections.fold(0, (s, e) => s + e.items.length);

  /// Reads what is saved. Never throws, so the Dashboard can run it with
  /// the other startup loads.
  Future<void> loadLocal() async {
    try {
      await loadChecklist();
    } catch (e) {
      debugPrint('❌ Load rooming checklist error: $e');
    }
  }

  Future<List<RoomingSectionModel>> loadChecklist() async {
    _sections = await DBManager.instance.getRoomingChecklist();
    _notify();
    return _sections;
  }

  /// Downloads sections and items. Both must succeed, otherwise the saved
  /// checklist is kept.
  Future<bool> sync() async {
    if (_isLoading) return false;
    _isLoading = true;
    _error = null;
    _notify();

    var ok = false;
    try {
      // Both requests run at the same time.
      final sectionsFuture = _repo.fetchSections();
      final itemsFuture = _repo.fetchItems();
      final RoomingApiResult<List<RoomingSectionModel>> sections =
          await sectionsFuture;
      final RoomingApiResult<List<RoomingItemModel>> items = await itemsFuture;

      if (!sections.isSuccess) {
        _error = sections.error;
      } else if (!items.isSuccess) {
        _error = items.error;
      } else if (sections.data!.isEmpty || items.data!.isEmpty) {
        _error = 'No inspection items received.';
      } else {
        await DBManager.instance.saveRoomingChecklist(sections.data!, items.data!);
        _sections = await DBManager.instance.getRoomingChecklist();
        ok = true;
      }
    } catch (e) {
      debugPrint('❌ Sync rooming checklist error: $e');
      _error = 'Could not save the inspection items.';
    }

    _isLoading = false;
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

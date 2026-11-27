import 'package:flutter/foundation.dart';

import 'package:quincy/API/IceRinkRepository.dart';
import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/IceRink/Model/IceRinkChecklistModels.dart';

/// Ice Rink checklist: GET /ice-rink/sections-list + /ice-rink/items-list.
class IceRinkChecklistViewModel extends ChangeNotifier {
  IceRinkChecklistViewModel({IceRinkRepository? repository})
      : _repo = repository ?? IceRinkRepository();

  final IceRinkRepository _repo;

  /// Active sections, each with its active items.
  List<IceRinkSectionModel> _sections = [];
  bool _isLoading = false;
  String? _error;
  bool _disposed = false;

  List<IceRinkSectionModel> get sections => _sections;
  List<IceRinkItemModel> get items =>
      [for (final s in _sections) ...s.items];
  bool get isLoading => _isLoading;
  bool get hasData => _sections.isNotEmpty;
  String? get error => _error;
  int get sectionCount => _sections.length;
  int get itemCount => items.length;

  /// Reads what is saved. Never throws, so the Dashboard can run it with
  /// the other startup loads.
  Future<void> loadLocal() async {
    try {
      await loadChecklist();
    } catch (e) {
      debugPrint('❌ Load ice rink checklist error: $e');
    }
  }

  Future<List<IceRinkSectionModel>> loadChecklist() async {
    _sections = await DBManager.instance.getIceRinkChecklist();
    _notify();
    return _sections;
  }

  /// Downloads sections and items. The saved checklist stays if either
  /// download fails.
  Future<bool> sync() async {
    if (_isLoading) return false;
    _isLoading = true;
    _error = null;
    _notify();

    var ok = false;
    try {
      final results =
          await Future.wait([_repo.fetchSections(), _repo.fetchItems()]);
      final sRes = results[0] as IceRinkApiResult<List<IceRinkSectionModel>>;
      final iRes = results[1] as IceRinkApiResult<List<IceRinkItemModel>>;
      if (!sRes.isSuccess) {
        _error = sRes.error;
      } else if (!iRes.isSuccess) {
        _error = iRes.error;
      } else if (iRes.data!.isEmpty) {
        _error = 'No inspection items received.';
      } else {
        await DBManager.instance
            .saveIceRinkChecklist(sRes.data!, iRes.data!);
        _sections = await DBManager.instance.getIceRinkChecklist();
        ok = true;
      }
    } catch (e) {
      debugPrint('❌ Sync ice rink checklist error: $e');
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

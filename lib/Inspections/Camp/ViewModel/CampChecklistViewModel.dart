import 'package:flutter/foundation.dart';
import 'package:quincy/API/CampApiRepository.dart';
import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/Camp/Database/CampDB.dart';
import 'package:quincy/Inspections/Camp/Model/CampChecklistModel.dart';

/// Camp sections + items (sections-list + items-list → SQLite).
class CampChecklistViewModel extends ChangeNotifier {
  final CampApiRepository _api;
  final DBManager _db;

  CampChecklistViewModel({CampApiRepository? api, DBManager? db})
      : _api = api ?? CampApiRepository(),
        _db = db ?? DBManager.instance;

  List<CampChecklistSectionNode> _tree = [];
  bool _isLoading = false;
  bool _disposed = false;
  String? _error;

  List<CampChecklistSectionNode> get tree => _tree;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get hasData => _tree.isNotEmpty;
  bool get hasLocalData => hasData;
  int get sectionCount => _tree.length;
  int get itemCount => _tree.fold(0, (s, n) => s + n.itemCount);

  /// Reads the saved checklist.
  Future<void> loadLocal() async {
    await loadTree();
  }

  Future<List<CampChecklistSectionNode>> loadTree() async {
    try {
      _tree = await _db.getCampChecklistTree();
    } catch (e) {
      debugPrint('❌ Camp checklist DB read error: $e');
    }
    _notify();
    return _tree;
  }

  /// Downloads sections + items and replaces the local tables.
  Future<bool> sync() async {
    if (_isLoading) return false;
    _isLoading = true;
    _error = null;
    _notify();
    try {
      final data = await _api.fetchChecklist();
      await _db.saveCampChecklist(data);
      _tree = await _db.getCampChecklistTree();
      return true;
    } catch (e) {
      _error =
          e is CampApiException ? e.message : 'Could not load camp items.';
      debugPrint('❌ Camp checklist sync error: $e');
      return false;
    } finally {
      _isLoading = false;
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

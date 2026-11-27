import 'package:flutter/foundation.dart';


import 'package:quincy/API/BodyArtApiClient.dart';
import 'package:quincy/API/BodyArtItemRepository.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtItemModel.dart';

/// Body Art inspection items (/body-art/items-list), saved for offline use.
class BodyArtChecklistViewModel extends ChangeNotifier {
  BodyArtChecklistViewModel({BodyArtItemRepository? repository})
      : _repo = repository ?? BodyArtItemRepository();

  final BodyArtItemRepository _repo;

  List<BodyArtItemModel> _items = [];
  bool _isSyncing = false;
  String? _error;
  bool _disposed = false;

  List<BodyArtItemModel> get items => List.unmodifiable(_items);
  bool get isSyncing => _isSyncing;

  /// Same names as the other checklist ViewModels (Dashboard sync loader).
  bool get isLoading => _isSyncing;
  int get itemCount => _items.length;
  Future<void> loadLocal() => loadItems();
  bool get hasData => _items.isNotEmpty;
  String? get error => _error;

  Future<List<BodyArtItemModel>> loadItems() async {
    try {
      _items = await _repo.loadSaved();
    } catch (e) {
      debugPrint('❌ Load Body Art items error: $e');
    }
    _notify();
    return _items;
  }

  /// Downloads the items and replaces the saved copy.
  /// Returns true when the server answered with at least one item.
  Future<bool> sync({String? token}) async {
    if (_isSyncing) return false;
    _isSyncing = true;
    _error = null;
    _notify();
    try {
      final t = token ?? await BodyArtApiClient.accessToken();
      if (t == null) {
        _error = 'Session expired. Please log in again.';
        return false;
      }
      final res = await _repo.fetch(token: t);
      if (!res.isSuccess) {
        _error = res.error;
        return false;
      }
      final list = res.data ?? [];
      if (list.isEmpty) return false; // keep the saved copy
      await _repo.save(list);
      _items = list.where((i) => i.isActive).toList();
      return true;
    } catch (e) {
      debugPrint('❌ Sync Body Art items error: $e');
      _error = 'Could not download inspection items.';
      return false;
    } finally {
      _isSyncing = false;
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

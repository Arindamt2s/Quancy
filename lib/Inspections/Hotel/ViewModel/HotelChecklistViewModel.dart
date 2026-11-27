import 'package:flutter/foundation.dart';

import 'package:quincy/API/BodyArtApiClient.dart';
import 'package:quincy/API/HotelLocalRepository.dart';
import 'package:quincy/API/HotelRepository.dart';
import 'package:quincy/Inspections/Hotel/Model/HotelModels.dart';

/// Hotel checklist (/hotel/sections-list + /hotel/items-list), saved offline.
class HotelChecklistViewModel extends ChangeNotifier {
  HotelChecklistViewModel({
    HotelLocalRepository? local,
    HotelSectionRepository? sectionRepo,
    HotelItemRepository? itemRepo,
  })  : _local = local ?? HotelLocalRepository(),
        _sectionRepo = sectionRepo ?? HotelSectionRepository(),
        _itemRepo = itemRepo ?? HotelItemRepository();

  final HotelLocalRepository _local;
  final HotelSectionRepository _sectionRepo;
  final HotelItemRepository _itemRepo;

  List<HotelSectionModel> _sections = [];
  List<HotelItemModel> _items = [];
  bool _isSyncing = false;
  String? _error;
  bool _disposed = false;

  List<HotelSectionModel> get sections => List.unmodifiable(_sections);
  List<HotelItemModel> get items => List.unmodifiable(_items);
  bool get isSyncing => _isSyncing;
  bool get isLoading => _isSyncing;
  int get itemCount => _items.length;
  int get sectionCount => _sections.length;
  bool get hasData => _items.isNotEmpty;
  String? get error => _error;

  Future<void> loadLocal() async {
    try {
      _sections = await _local.loadSections();
      _items = await _local.loadItems();
    } catch (e) {
      debugPrint('❌ Load Hotel checklist error: $e');
    }
    _notify();
  }

  /// Downloads sections + items and replaces the saved copy.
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

      final s = await _sectionRepo.fetch(token: t);
      if (s.isSuccess && (s.data?.isNotEmpty ?? false)) {
        await _local.saveSections(s.data!);
        _sections = s.data!.where((x) => x.isActive).toList();
      } else if (!s.isSuccess) {
        debugPrint('⚠️ Hotel sections: ${s.message}');
      }

      final i = await _itemRepo.fetch(token: t);
      if (!i.isSuccess) {
        _error = i.message;
        return false;
      }
      final list = i.data ?? [];
      if (list.isEmpty) return false; // keep the saved copy
      await _local.saveItems(list);
      _items = list.where((x) => x.isActive).toList();
      return true;
    } catch (e) {
      debugPrint('❌ Sync Hotel checklist error: $e');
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

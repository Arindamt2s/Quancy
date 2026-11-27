import 'package:flutter/material.dart';

import 'package:quincy/Inspections/BodyArtBuilding/View/BuildingBodyArtUi.dart';
import 'package:quincy/Inspections/Hotel/Model/HotelModels.dart';
import 'package:quincy/Inspections/Hotel/View/HotelDetailsScreen.dart';
import 'package:quincy/Inspections/Hotel/ViewModel/HotelPermitViewModel.dart';

/// Hotel permits (offline-first). Tap a permit → details → Start New Inspection.
class HotelPermitListScreen extends StatefulWidget {
  const HotelPermitListScreen({
    super.key,
    this.viewModel,
    this.initialQuery,
    this.highlightPermitId,
  });

  /// Pass the Dashboard's ViewModel to reuse already-synced data.
  final HotelPermitViewModel? viewModel;
  final String? initialQuery;
  final int? highlightPermitId;

  @override
  State<HotelPermitListScreen> createState() => _HotelPermitListScreenState();
}

class _HotelPermitListScreenState extends State<HotelPermitListScreen> {
  late final HotelPermitViewModel _vm;
  late final bool _ownsVm;
  final TextEditingController _searchCtrl = TextEditingController();

  String get _query => _searchCtrl.text.trim();

  @override
  void initState() {
    super.initState();
    _ownsVm = widget.viewModel == null;
    _vm = widget.viewModel ?? HotelPermitViewModel();
    final q = widget.initialQuery ?? '';
    _searchCtrl.text = q;
    _vm.setQuery(q);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (_ownsVm) {
        await _vm.init();
      } else if (!_vm.initialised) {
        await _vm.loadFromDb();
      }
      if (!mounted) return;
      final id = widget.highlightPermitId;
      final permit = id == null ? null : _vm.byId(id);
      if (permit != null) {
        await Future.delayed(const Duration(milliseconds: 300));
        if (mounted) _showDetails(permit);
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    if (_ownsVm) _vm.dispose();
    super.dispose();
  }

  void _showDetails(HotelPermitModel permit) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => HotelPermitDetailsSheet(
        permit: permit,
        onStartInspection: () {
          Navigator.pop(sheetContext);
          Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => HotelDetailsScreen(
              mode: HotelEntryMode.newInspection,
              permit: permit,
              permitId: permit.id,
            ),
          ));
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBbaBackground,
      body: ListenableBuilder(
        listenable: _vm,
        builder: (context, _) {
          final list = _vm.permits;
          return Column(
            children: [
              BbaListHeader(
                title: 'Hotel Permits',
                subtitle: 'Select a permit to start a new inspection',
                total: _vm.totalCount,
                shown: list.length,
                controller: _searchCtrl,
                hint: 'Search establishment, permit #, address, owner',
                onChanged: _vm.setQuery,
                onClear: () {
                  _searchCtrl.clear();
                  _vm.setQuery('');
                  FocusScope.of(context).unfocus();
                },
              ),
              if (_vm.isLoading && _vm.hasData)
                const LinearProgressIndicator(minHeight: 2, color: kBbaPrimary),
              if (_vm.isOffline && _vm.hasData)
                const BbaOfflineBanner(text: 'Offline – showing saved permits'),
              Expanded(child: _buildBody(list)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBody(List<HotelPermitModel> list) {
    if (!_vm.initialised || (_vm.isLoading && !_vm.hasData)) {
      return const Center(child: CircularProgressIndicator(color: kBbaPrimary));
    }
    if (!_vm.hasData) {
      return BbaEmptyState(
        icon: Icons.hotel_outlined,
        title: 'No permits saved',
        message: _vm.error ?? 'Pull down to download hotel permits.',
        onRefresh: _vm.refresh,
      );
    }
    if (list.isEmpty) {
      return BbaEmptyState(
        icon: Icons.search_off,
        title: 'No matching permits',
        message: 'Nothing matches "$_query". Try another search.',
      );
    }
    return RefreshIndicator(
      color: kBbaPrimary,
      onRefresh: _vm.refresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        itemCount: list.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          final p = list[i];
          return BbaListCard(
            highlighted: p.id == widget.highlightPermitId,
            onTap: () => _showDetails(p),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BbaCardTitle(
                  icon: Icons.hotel_outlined,
                  title: p.establishmentName ?? 'Unnamed establishment',
                  chipText: p.permitNumber ?? 'No permit #',
                ),
                const SizedBox(height: 12),
                const Divider(height: 1, color: Color(0xFFEEF2F7)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: BbaInfoItem(
                        icon: Icons.location_on_outlined,
                        label: 'Address',
                        value: p.fullAddress,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: BbaInfoItem(
                        icon: Icons.person_outline,
                        label: 'Property Owner',
                        value: p.propertyOwner ?? '',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: BbaInfoItem(
                        icon: Icons.layers_outlined,
                        label: 'Floors / Rooms',
                        value: [p.floors, p.rooms]
                                .every((e) => (e ?? '').isEmpty)
                            ? ''
                            : '${p.floors ?? '–'} / ${p.rooms ?? '–'}',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: BbaInfoItem(
                        icon: Icons.phone_outlined,
                        label: 'Phone',
                        value: p.phone ?? '',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ---------------- Permit details sheet ----------------

class HotelPermitDetailsSheet extends StatelessWidget {
  final HotelPermitModel permit;
  final VoidCallback? onStartInspection;

  const HotelPermitDetailsSheet({
    super.key,
    required this.permit,
    this.onStartInspection,
  });

  @override
  Widget build(BuildContext context) {
    final p = permit;
    final rows = <String, String>{
      'Permit Number': p.permitNumber ?? '',
      'Address': p.fullAddress,
      'Number of Floors': p.floors ?? '',
      'Number of Rooms': p.rooms ?? '',
      'Property Owner': p.propertyOwner ?? '',
      'Owner Address': p.ownerAddress ?? '',
      'Phone Number': p.phone ?? '',
      'Email': p.email ?? '',
      'Status': p.status ?? '',
      'Date': bbaFormatDate(p.date ?? p.createdAt),
    }..removeWhere((_, v) => v.trim().isEmpty);

    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, scrollCtrl) => Container(
        decoration: const BoxDecoration(
          color: kBbaBackground,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 10, 12, 20),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [kBbaPrimaryLight, kBbaPrimary],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: Colors.white54,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.hotel_outlined,
                            color: Colors.white, size: 26),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          p.establishmentName ?? 'Unnamed establishment',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: scrollCtrl,
                padding: const EdgeInsets.all(16),
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: kBbaCardBorder),
                    ),
                    child: Column(
                      children: [
                        for (final e in rows.entries)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: 130,
                                  child: Text(e.key,
                                      style: const TextStyle(
                                          fontSize: 13, color: kBbaTextMuted)),
                                ),
                                Expanded(
                                  child: Text(e.value,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        color: kBbaTextDark,
                                        fontWeight: FontWeight.w500,
                                      )),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (onStartInspection != null)
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: kBbaPrimary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        textStyle: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600),
                      ),
                      onPressed: onStartInspection,
                      icon: const Icon(Icons.play_circle_outline),
                      label: const Text('Start New Inspection'),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

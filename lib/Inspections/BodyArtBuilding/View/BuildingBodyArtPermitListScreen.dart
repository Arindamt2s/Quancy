import 'package:flutter/material.dart';

import 'package:quincy/Inspections/BodyArt/Model/BodyArtPermitModel.dart';
import 'package:quincy/Inspections/BodyArt/View/BodyArtPermitListScreen.dart'
    show BodyArtPermitDetailsSheet;
import 'package:quincy/Inspections/BodyArtBuilding/View/BuildingBodyArtDetailsScreen.dart';
import 'package:quincy/Inspections/BodyArtBuilding/View/BuildingBodyArtUi.dart';
import 'package:quincy/Inspections/BodyArtBuilding/ViewModel/BuildingBodyArtPermitViewModel.dart';

/// Body Art Building permits (offline-first). Tap a permit → details sheet
/// → "Start New Inspection".
class BuildingBodyArtPermitListScreen extends StatefulWidget {
  const BuildingBodyArtPermitListScreen({
    super.key,
    this.viewModel,
    this.initialQuery,
    this.highlightPermitId,
  });

  /// Pass the Dashboard's ViewModel to reuse already-synced data.
  final BuildingBodyArtPermitViewModel? viewModel;
  final String? initialQuery;
  final int? highlightPermitId;

  @override
  State<BuildingBodyArtPermitListScreen> createState() =>
      _BuildingBodyArtPermitListScreenState();
}

class _BuildingBodyArtPermitListScreenState
    extends State<BuildingBodyArtPermitListScreen> {
  late final BuildingBodyArtPermitViewModel _vm;
  late final bool _ownsVm;
  final TextEditingController _searchCtrl = TextEditingController();

  String get _query => _searchCtrl.text.trim();

  @override
  void initState() {
    super.initState();
    _ownsVm = widget.viewModel == null;
    _vm = widget.viewModel ?? BuildingBodyArtPermitViewModel();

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

  void _showDetails(BodyArtPermitModel permit) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => BodyArtPermitDetailsSheet(
        permit: permit,
        onStartInspection: () {
          Navigator.pop(sheetContext);
          Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => BuildingBodyArtDetailsScreen(
              mode: BuildingBodyArtEntryMode.newInspection,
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
                title: 'Body Art Building Permits',
                subtitle: 'Select a permit to start a new inspection',
                total: _vm.totalCount,
                shown: list.length,
                controller: _searchCtrl,
                hint: 'Search facility, permit #, address, applicant',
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

  Widget _buildBody(List<BodyArtPermitModel> list) {
    if (!_vm.initialised || (_vm.isLoading && !_vm.hasData)) {
      return const Center(child: CircularProgressIndicator(color: kBbaPrimary));
    }
    if (!_vm.hasData) {
      return BbaEmptyState(
        icon: Icons.inventory_2_outlined,
        title: 'No permits saved',
        message: _vm.error ?? 'Pull down to download permits.',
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
        itemBuilder: (context, i) => _PermitCard(
          permit: list[i],
          highlighted: list[i].id == widget.highlightPermitId,
          onTap: () => _showDetails(list[i]),
        ),
      ),
    );
  }
}

class _PermitCard extends StatelessWidget {
  final BodyArtPermitModel permit;
  final bool highlighted;
  final VoidCallback onTap;

  const _PermitCard({
    required this.permit,
    required this.highlighted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final types = permit.bodyArtTypes;
    return BbaListCard(
      onTap: onTap,
      highlighted: highlighted,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BbaCardTitle(
            icon: Icons.domain_outlined,
            title: permit.facilityName ?? 'Unnamed facility',
            chipText: permit.permitNumber ?? 'No permit #',
            trailing: permit.isActive
                ? null
                : Container(
                    margin: const EdgeInsets.only(right: 4),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(permit.status ?? 'Inactive',
                        style:
                            const TextStyle(fontSize: 11, color: kBbaTextMuted)),
                  ),
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: Color(0xFFEEF2F7)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: BbaInfoItem(
                  icon: Icons.calendar_today_outlined,
                  label: 'Date',
                  value: bbaFormatDate(permit.date ?? permit.createdAt),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: BbaInfoItem(
                  icon: Icons.location_on_outlined,
                  label: 'Location',
                  value: permit.cityStateZip,
                ),
              ),
            ],
          ),
          if (types.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: types
                  .map((t) => Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0F5FC),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFFD5E2F2)),
                        ),
                        child: Text(t,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: kBbaPrimary,
                            )),
                      ))
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }
}

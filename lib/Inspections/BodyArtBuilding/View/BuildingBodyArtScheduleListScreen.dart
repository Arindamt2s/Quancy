import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/BodyArtBuilding/Model/BuildingBodyArtModels.dart';
import 'package:quincy/Inspections/BodyArtBuilding/View/BuildingBodyArtDetailsScreen.dart';
import 'package:quincy/Inspections/BodyArtBuilding/View/BuildingBodyArtUi.dart';
import 'package:quincy/Inspections/BodyArtBuilding/ViewModel/BuildingBodyArtScheduleViewModel.dart';
import 'package:quincy/Login/ViewModel/LoginViewModel.dart';

/// Scheduled Body Art Building inspections. Tap one → start the inspection
/// pre-filled from the schedule (permit, date, type, inspector).
class BuildingBodyArtScheduleListScreen extends StatefulWidget {
  const BuildingBodyArtScheduleListScreen({
    super.key,
    this.viewModel,
    this.initialQuery,
  });

  /// Pass the Dashboard's ViewModel to reuse already-synced schedules.
  final BuildingBodyArtScheduleViewModel? viewModel;
  final String? initialQuery;

  @override
  State<BuildingBodyArtScheduleListScreen> createState() =>
      _BuildingBodyArtScheduleListScreenState();
}

class _BuildingBodyArtScheduleListScreenState
    extends State<BuildingBodyArtScheduleListScreen> {
  late final BuildingBodyArtScheduleViewModel _vm;
  late final bool _ownsVm;
  final TextEditingController _searchCtrl = TextEditingController();

  String get _query => _searchCtrl.text.trim();

  @override
  void initState() {
    super.initState();
    _ownsVm = widget.viewModel == null;
    _vm = widget.viewModel ?? BuildingBodyArtScheduleViewModel();
    final q = widget.initialQuery ?? '';
    _searchCtrl.text = q;
    _vm.setQuery(q);
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  Future<void> _init() async {
    LoginViewModel? loginVM;
    try {
      loginVM = Provider.of<LoginViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      loginVM = null;
    }
    final userId =
        loginVM?.user?.id ?? (await DBManager.instance.getLoggedInUser())?.id;
    if (!mounted) return;
    if (_ownsVm) {
      await _vm.init(userId: userId); // saved list, then download
    } else {
      _vm.setUserId(userId);
      if (!_vm.initialised) await _vm.loadFromDb(); // Dashboard syncs it
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    if (_ownsVm) _vm.dispose();
    super.dispose();
  }

  Future<void> _confirmStart(BuildingBodyArtScheduleModel s) async {
    final start = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Start inspection?'),
        content: Text(
          '${s.facilityName ?? 'This facility'}'
          '${(s.scheduleDate ?? '').isEmpty ? '' : '\nScheduled: ${bbaFormatDate(s.scheduleDate)}'}',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Start')),
        ],
      ),
    );
    if (start != true || !mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => BuildingBodyArtDetailsScreen(
        mode: BuildingBodyArtEntryMode.newInspection,
        schedule: s,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBbaBackground,
      body: ListenableBuilder(
        listenable: _vm,
        builder: (context, _) {
          final list = _vm.schedules;
          return Column(
            children: [
              BbaListHeader(
                title: 'Body Art Building Schedules',
                subtitle: 'Tap a schedule to start the inspection',
                total: _vm.totalCount,
                shown: list.length,
                controller: _searchCtrl,
                hint: 'Search job code, facility, permit, address…',
                onChanged: _vm.setQuery,
                onClear: () {
                  _searchCtrl.clear();
                  _vm.setQuery('');
                  FocusScope.of(context).unfocus();
                },
              ),
              _buildRangeChips(),
              if (_vm.isLoading && _vm.hasData)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: LinearProgressIndicator(minHeight: 2, color: kBbaPrimary),
                ),
              if (_vm.isOffline && _vm.hasData)
                const BbaOfflineBanner(text: 'Offline – showing saved schedules'),
              Expanded(child: _buildBody(list)),
            ],
          );
        },
      ),
    );
  }

  /// [✓ Upcoming] [Today] [Past] [All]
  Widget _buildRangeChips() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        children: [
          for (final r in BuildingBodyArtScheduleRange.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _rangeChip(r),
            ),
        ],
      ),
    );
  }

  Widget _rangeChip(BuildingBodyArtScheduleRange r) {
    final selected = _vm.range == r;
    return FilterChip(
      label: Text(r.label),
      selected: selected,
      showCheckmark: true,
      onSelected: (_) => _vm.setRange(r),
      tooltip: '${r.label} (${_vm.countFor(r)})',
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      backgroundColor: Colors.white,
      selectedColor: kBbaStepInactive,
      checkmarkColor: kBbaPrimary,
      side: BorderSide(
          color: selected ? kBbaPrimaryLight.withOpacity(0.45) : kBbaBorder),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        color: selected ? kBbaPrimary : kBbaTextDark,
      ),
    );
  }

  Widget _buildBody(List<BuildingBodyArtScheduleModel> list) {
    if (!_vm.initialised || (_vm.isLoading && !_vm.hasData)) {
      return const Center(child: CircularProgressIndicator(color: kBbaPrimary));
    }
    if (!_vm.hasData) {
      return BbaEmptyState(
        icon: Icons.event_busy_outlined,
        title: 'No schedules',
        message: _vm.error ?? 'Pull down to download inspection schedules.',
        onRefresh: _vm.refresh,
      );
    }
    if (list.isEmpty) {
      final none = switch (_vm.range) {
        BuildingBodyArtScheduleRange.upcoming => 'No upcoming schedules',
        BuildingBodyArtScheduleRange.today => 'No schedules for today',
        BuildingBodyArtScheduleRange.past => 'No past schedules',
        BuildingBodyArtScheduleRange.all => 'No schedules',
      };
      return BbaEmptyState(
        icon: _query.isEmpty ? Icons.event_available_outlined : Icons.search_off,
        title: _query.isEmpty ? none : 'No matching schedules',
        message: _query.isEmpty
            ? 'Try another filter: Upcoming, Today, Past or All.'
            : 'Nothing matches "$_query" in ${_vm.range.label}. '
                'Try another search or filter.',
        onRefresh: _vm.refresh,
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
          final s = list[i];
          final when = [bbaFormatDate(s.scheduleDate), bbaFormatTime(s.scheduleTime)]
              .where((e) => e.isNotEmpty)
              .join(' • ');
          return BbaListCard(
            stripe: const Color(0xFF7E57C2),
            onTap: () => _confirmStart(s),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BbaCardTitle(
                  icon: Icons.event_note_outlined,
                  iconColor: const Color(0xFF5E35B1),
                  iconBackground: const Color(0xFFEDE7F6),
                  title: s.facilityName ?? 'Unnamed facility',
                  chipText: s.permitNumber ?? 'No permit #',
                ),
                const SizedBox(height: 12),
                const Divider(height: 1, color: Color(0xFFEEF2F7)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: BbaInfoItem(
                        icon: Icons.schedule_outlined,
                        label: 'Scheduled',
                        value: when,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: BbaInfoItem(
                        icon: Icons.fact_check_outlined,
                        label: 'Purpose',
                        value: s.inspectionPurpose ?? '',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: BbaInfoItem(
                        icon: Icons.person_outline,
                        label: 'Inspector',
                        value: s.inspectorName ?? '',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: BbaInfoItem(
                        icon: Icons.location_on_outlined,
                        label: 'Address',
                        value: s.facilityAddress ?? '',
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

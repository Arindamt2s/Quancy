import 'package:flutter/material.dart';

import 'package:quincy/Inspections/BodyArtBuilding/View/BuildingBodyArtUi.dart';
import 'package:quincy/Inspections/Hotel/Model/HotelModels.dart';
import 'package:quincy/Inspections/Hotel/View/HotelDetailsScreen.dart';
import 'package:quincy/Inspections/Hotel/ViewModel/HotelScheduleViewModel.dart';

/// Scheduled Hotel inspections. Tap one → start the inspection pre-filled
/// from the schedule (permit, date) and sent with its schedule_id.
class HotelScheduleListScreen extends StatefulWidget {
  const HotelScheduleListScreen({super.key, this.viewModel, this.initialQuery});

  /// Pass the Dashboard's ViewModel to reuse already-synced schedules.
  final HotelScheduleViewModel? viewModel;
  final String? initialQuery;

  @override
  State<HotelScheduleListScreen> createState() => _HotelScheduleListScreenState();
}

class _HotelScheduleListScreenState extends State<HotelScheduleListScreen> {
  late final HotelScheduleViewModel _vm;
  late final bool _ownsVm;
  final TextEditingController _searchCtrl = TextEditingController();

  String get _query => _searchCtrl.text.trim();

  @override
  void initState() {
    super.initState();
    _ownsVm = widget.viewModel == null;
    _vm = widget.viewModel ?? HotelScheduleViewModel();
    final q = widget.initialQuery ?? '';
    _searchCtrl.text = q;
    _vm.setQuery(q);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (_ownsVm) {
        await _vm.init();
      } else if (!_vm.initialised) {
        await _vm.loadFromDb();
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    if (_ownsVm) _vm.dispose();
    super.dispose();
  }

  Future<void> _confirmStart(HotelScheduleModel s) async {
    final start = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Start inspection?'),
        content: Text(
          '${s.establishmentName ?? 'This establishment'}'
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
      builder: (_) => HotelDetailsScreen(
        mode: HotelEntryMode.newInspection,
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
                title: 'Hotel Schedules',
                subtitle: 'Tap a schedule to start the inspection',
                total: _vm.totalCount,
                shown: list.length,
                controller: _searchCtrl,
                hint: 'Search job code, hotel, permit, address…',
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
          for (final r in HotelScheduleRange.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                label: Text(r.label),
                selected: _vm.range == r,
                showCheckmark: true,
                onSelected: (_) => _vm.setRange(r),
                tooltip: '${r.label} (${_vm.countFor(r)})',
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                backgroundColor: Colors.white,
                selectedColor: kBbaStepInactive,
                checkmarkColor: kBbaPrimary,
                side: BorderSide(
                    color: _vm.range == r
                        ? kBbaPrimaryLight.withOpacity(0.45)
                        : kBbaBorder),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                labelStyle: TextStyle(
                  fontSize: 13,
                  fontWeight: _vm.range == r ? FontWeight.w600 : FontWeight.w500,
                  color: _vm.range == r ? kBbaPrimary : kBbaTextDark,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBody(List<HotelScheduleModel> list) {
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
        HotelScheduleRange.upcoming => 'No upcoming schedules',
        HotelScheduleRange.today => 'No schedules for today',
        HotelScheduleRange.past => 'No past schedules',
        HotelScheduleRange.all => 'No schedules',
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
                  title: s.establishmentName ?? 'Unnamed establishment',
                  chipText: s.permitNumber ?? 'No permit #',
                ),
                const SizedBox(height: 12),
                const Divider(height: 1, color: Color(0xFFEEF2F7)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: BbaInfoItem(
                          icon: Icons.schedule_outlined, label: 'Scheduled', value: when),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: BbaInfoItem(
                          icon: Icons.tag, label: 'Job Code', value: s.jobCode ?? ''),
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
                          value: s.inspectorName ?? ''),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: BbaInfoItem(
                          icon: Icons.location_on_outlined,
                          label: 'Address',
                          value: s.address ?? ''),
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

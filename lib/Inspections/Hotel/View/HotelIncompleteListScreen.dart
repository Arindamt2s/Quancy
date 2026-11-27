import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/BodyArtBuilding/View/BuildingBodyArtUi.dart';
import 'package:quincy/Inspections/Hotel/Model/HotelModels.dart';
import 'package:quincy/Inspections/Hotel/View/HotelDetailsScreen.dart';
import 'package:quincy/Inspections/Hotel/ViewModel/HotelIncompleteViewModel.dart';
import 'package:quincy/Login/ViewModel/LoginViewModel.dart';

const _kSteps = ['Establishment', 'Inspection Items', 'Final Submit', 'Email'];

/// Saved (not submitted) Hotel inspections of the logged-in user.
class HotelIncompleteListScreen extends StatefulWidget {
  const HotelIncompleteListScreen({super.key, this.initialQuery});

  final String? initialQuery;

  @override
  State<HotelIncompleteListScreen> createState() =>
      _HotelIncompleteListScreenState();
}

class _HotelIncompleteListScreenState extends State<HotelIncompleteListScreen> {
  final HotelIncompleteViewModel _vm = HotelIncompleteViewModel();
  final TextEditingController _searchCtrl = TextEditingController();

  int? _userId;
  bool _initialised = false;

  String get _query => _searchCtrl.text.trim();

  @override
  void initState() {
    super.initState();
    final q = widget.initialQuery ?? '';
    _searchCtrl.text = q;
    _vm.setQuery(q);
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _vm.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    LoginViewModel? loginVM;
    try {
      loginVM = Provider.of<LoginViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      loginVM = null;
    }
    _userId = loginVM?.user?.id ?? (await DBManager.instance.getLoggedInUser())?.id;
    await _reload();
    if (mounted) setState(() => _initialised = true);
  }

  Future<void> _reload() async {
    final id = _userId;
    if (id != null) await _vm.load(id);
  }

  Future<void> _open(HotelInspectionModel i) async {
    FocusScope.of(context).unfocus();
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => HotelDetailsScreen(
          mode: HotelEntryMode.incomplete,
          inspectionId: i.inspectionId,
        ),
      ),
    );
    if (mounted) await _reload();
  }

  Future<void> _confirmDelete(HotelInspectionModel i) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete inspection?'),
        content: Text(
          'The saved inspection for '
          '${i.establishmentName.isEmpty ? 'this establishment' : i.establishmentName}'
          ' – rooms, answers, photos and signatures – will be removed from this '
          'device. This cannot be undone.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: kBbaError),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await _vm.delete(i.inspectionId);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: const Text('Inspection deleted.'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: kBbaPrimary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ));
    } catch (e) {
      debugPrint('❌ Delete Hotel inspection error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBbaBackground,
      body: ListenableBuilder(
        listenable: _vm,
        builder: (context, _) {
          final list = _vm.incomplete;
          return Column(
            children: [
              BbaListHeader(
                title: 'Incomplete Hotel Inspections',
                subtitle: 'Tap an inspection to continue',
                total: _vm.totalCount,
                shown: list.length,
                controller: _searchCtrl,
                hint: 'Search establishment, permit #, address, inspector',
                onChanged: (v) {
                  _vm.setQuery(v);
                  setState(() {});
                },
                onClear: () {
                  _searchCtrl.clear();
                  _vm.setQuery('');
                  setState(() {});
                  FocusScope.of(context).unfocus();
                },
              ),
              if (_vm.isLoading && _vm.hasData)
                const LinearProgressIndicator(minHeight: 2, color: kBbaPrimary),
              Expanded(child: _buildBody(list)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBody(List<HotelInspectionModel> list) {
    if (!_initialised || (_vm.isLoading && !_vm.hasData)) {
      return const Center(child: CircularProgressIndicator(color: kBbaPrimary));
    }
    if (_userId == null) {
      return const BbaEmptyState(
        icon: Icons.person_off_outlined,
        title: 'Not logged in',
        message: 'Please log in again to see your inspections.',
      );
    }
    if (!_vm.hasData) {
      return BbaEmptyState(
        icon: Icons.task_alt,
        title: 'No incomplete inspections',
        message: 'Hotel inspections you start are saved here until they are submitted.',
        onRefresh: _reload,
      );
    }
    if (list.isEmpty) {
      return BbaEmptyState(
        icon: Icons.search_off,
        title: 'No matching inspections',
        message: 'Nothing matches "$_query". Try another search.',
      );
    }
    return RefreshIndicator(
      color: kBbaPrimary,
      onRefresh: _reload,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        itemCount: list.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          final insp = list[i];
          return Dismissible(
            key: ValueKey(insp.inspectionId),
            direction: DismissDirection.endToStart,
            confirmDismiss: (_) async {
              await _confirmDelete(insp);
              return false;
            },
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 24),
              decoration: BoxDecoration(
                color: kBbaError.withOpacity(0.12),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(Icons.delete_outline, color: kBbaError),
            ),
            child: _card(insp),
          );
        },
      ),
    );
  }

  Widget _card(HotelInspectionModel i) {
    final step = i.currentStep.clamp(0, _kSteps.length - 1);
    final answered = _vm.answeredCount(i.inspectionId);
    final total = _vm.totalItems(i.inspectionId);
    final rooms = _vm.roomCount(i.inspectionId);
    final progress = total == 0 ? 0.0 : (answered / total).clamp(0.0, 1.0);

    return BbaListCard(
      stripe: const Color(0xFFFFA000),
      onTap: () => _open(i),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BbaCardTitle(
            icon: Icons.pending_actions,
            iconColor: Colors.amber.shade800,
            iconBackground: Colors.amber.shade50,
            title: i.establishmentName.isEmpty ? 'Unnamed establishment' : i.establishmentName,
            chipText: i.permitNumber.isEmpty ? 'No permit #' : i.permitNumber,
            trailing: IconButton(
              tooltip: 'Delete',
              onPressed: () => _confirmDelete(i),
              icon: const Icon(Icons.delete_outline, color: kBbaError),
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
                  value: bbaFormatDate(i.inspectionDate),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: BbaInfoItem(
                  icon: Icons.meeting_room_outlined,
                  label: 'Rooms',
                  value: '$rooms',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor: const Color(0xFFE8F1FC),
                    color: total > 0 && answered >= total ? kBbaSuccess : kBbaPrimaryLight,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(total == 0 ? '$answered answered' : '$answered / $total',
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600, color: kBbaPrimary)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Flexible(
                flex: 3,
                child: BbaChip(
                    icon: Icons.flag_outlined, text: 'Step ${step + 1}: ${_kSteps[step]}'),
              ),
              if (i.scheduleId != null) ...[
                const SizedBox(width: 6),
                const BbaChip(icon: Icons.event_note_outlined, text: 'Scheduled'),
              ],
              const Spacer(),
              Text(bbaUpdatedAgo(i.updatedAt),
                  style: const TextStyle(fontSize: 11, color: kBbaTextMuted)),
              const SizedBox(width: 8),
            ],
          ),
        ],
      ),
    );
  }
}

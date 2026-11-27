import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:quincy/Inspections/Rodent/Model/RodentModels.dart';
import 'package:quincy/Inspections/Rodent/View/RodentDetailsScreen.dart';
import 'package:quincy/Inspections/Rodent/ViewModel/RodentInspectionFormViewModel.dart';
import 'package:quincy/Inspections/Rodent/ViewModel/RodentScheduleViewModel.dart';
import 'package:quincy/Login/ViewModel/LoginViewModel.dart';

const _kPrimary = Color(0xFF1565C0);
const _kPrimaryLight = Color(0xFF1E88E5);
const _kBackground = Color(0xFFF5F7FA);
const _kTextDark = Color(0xFF1A2B3C);
const _kTextMuted = Color(0xFF6B7A90);
const _kError = Color(0xFFD32F2F);
const _kSuccess = Color(0xFF2E7D32);
const _kWarning = Color(0xFFEF6C00);

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "2026-10-27" → "Oct 27, 2026"
String _formatDate(String? raw) {
  final d = DateTime.tryParse(raw ?? '');
  if (d == null) return raw ?? '';
  return '${_months[d.month - 1]} ${d.day.toString().padLeft(2, '0')}, ${d.year}';
}

/// Rodent → Schedule. Lists the downloaded schedules with their complaint
/// details; tap one → RodentDetailsScreen with the Establishment tab
/// filled from that complaint and schedule_id = the complaint's id.
class RodentInspectionScheduleScreen extends StatefulWidget {
  const RodentInspectionScheduleScreen({super.key, this.onScheduleTap});

  /// Optional override of the tap (default: open RodentDetailsScreen).
  final void Function(RodentScheduleModel schedule)? onScheduleTap;

  @override
  State<RodentInspectionScheduleScreen> createState() =>
      _RodentInspectionScheduleScreenState();
}

class _RodentInspectionScheduleScreenState
    extends State<RodentInspectionScheduleScreen> {
  final RodentScheduleViewModel _vm = RodentScheduleViewModel();
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _vm.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    int? userId;
    try {
      userId = Provider.of<LoginViewModel>(context, listen: false).user?.id;
    } on ProviderNotFoundException {
      userId = null;
    }
    await _vm.load(userId: userId);
  }

  Future<void> _refresh() async {
    final ok = await _vm.sync();
    if (!mounted) return;
    if (!ok) _showSnack(_vm.error ?? 'Download failed.', isError: true);
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError ? _kError : _kPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ));
  }

  Future<void> _open(RodentScheduleEntry e) async {
    FocusScope.of(context).unfocus();
    final custom = widget.onScheduleTap;
    if (custom != null) {
      custom(e.schedule);
      return;
    }

    if (e.schedule.isInspected && e.draft == null) {
      final go = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Already inspected'),
          content: Text('${e.complaintNumber} is already inspected. '
              'Start another inspection for it?'),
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
      if (go != true || !mounted) return;
    }

    final draft = e.draft;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => draft != null
            // Saved draft of this schedule → continue where it stopped.
            ? RodentDetailsScreen(
                mode: RodentEntryMode.incomplete,
                inspectionId: draft.inspectionId,
                initialStep: draft.currentStep,
                schedule: e.schedule,
              )
            : RodentDetailsScreen(schedule: e.schedule),
      ),
    );
    if (mounted) await _vm.refreshLocal();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBackground,
      appBar: AppBar(
        foregroundColor: Colors.white,
        backgroundColor: _kPrimary,
        title: const Text('Rodent Schedule'),
        actions: [
          ListenableBuilder(
            listenable: _vm,
            builder: (_, __) => IconButton(
              tooltip: 'Download',
              onPressed: _vm.isSyncing ? null : _refresh,
              icon: _vm.isSyncing
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.sync),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(64),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) {
                _vm.setQuery(v);
                setState(() {});
              },
              decoration: InputDecoration(
                hintText: 'Search complaint #, address, complainant',
                prefixIcon: const Icon(Icons.search, color: _kPrimary),
                suffixIcon: _searchCtrl.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _searchCtrl.clear();
                          _vm.setQuery('');
                          setState(() {});
                        },
                      ),
                filled: true,
                fillColor: Colors.white,
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
        ),
      ),
      body: ListenableBuilder(
        listenable: _vm,
        builder: (context, _) => Column(
          children: [
            _filters(),
            Expanded(child: _body(_vm.schedules)),
          ],
        ),
      ),
    );
  }

  Widget _filters() {
    Widget chip(RodentScheduleFilter f, String label) {
      final selected = _vm.filter == f;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text('$label (${_vm.countFor(f)})'),
          selected: selected,
          onSelected: (_) => _vm.setFilter(f),
          selectedColor: _kPrimary,
          labelStyle: TextStyle(
            color: selected ? Colors.white : _kTextDark,
            fontWeight: FontWeight.w600,
            fontSize: 12.5,
          ),
          backgroundColor: Colors.white,
          showCheckmark: false,
          side: const BorderSide(color: Color(0xFFDCE4EE)),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(children: [
        chip(RodentScheduleFilter.all, 'All'),
        chip(RodentScheduleFilter.pending, 'Pending'),
        chip(RodentScheduleFilter.inspected, 'Inspected'),
      ]),
    );
  }

  Widget _body(List<RodentScheduleEntry> list) {
    if (_vm.isLoading && _vm.totalCount == 0) {
      return const Center(child: CircularProgressIndicator(color: _kPrimary));
    }
    if (_vm.totalCount == 0) {
      return RefreshIndicator(
        color: _kPrimary,
        onRefresh: _refresh,
        child: _empty(
          Icons.event_busy_outlined,
          'No schedules',
          _vm.error ??
              'No rodent schedules downloaded yet. Pull down or tap ⟳ to '
                  'download.',
        ),
      );
    }
    if (list.isEmpty) {
      return _empty(Icons.search_off, 'No matching schedules',
          'Nothing matches this search / filter.');
    }
    return RefreshIndicator(
      color: _kPrimary,
      onRefresh: _refresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        itemCount: list.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, i) => _card(list[i]),
      ),
    );
  }

  Widget _card(RodentScheduleEntry e) {
    final s = e.schedule;
    final String badgeText;
    final Color badgeColor;
    if (e.draft != null) {
      badgeText = 'In progress';
      badgeColor = _kWarning;
    } else if (s.isInspected) {
      badgeText = 'Inspected';
      badgeColor = _kSuccess;
    } else {
      badgeText = 'Pending';
      badgeColor = _kPrimaryLight;
    }

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _open(e),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE3EAF3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(Icons.pest_control_rodent_outlined,
                    color: Colors.amber.shade800),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.complaintNumber,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: _kTextDark)),
                      if ((s.jobCode ?? '').isNotEmpty &&
                          s.jobCode != e.complaintNumber)
                        Text('Job ${s.jobCode}',
                            style: const TextStyle(
                                fontSize: 12, color: _kTextMuted)),
                    ],
                  ),
                ),
                _badge(badgeText, badgeColor),
              ]),
              const SizedBox(height: 10),
              const Divider(height: 1, color: Color(0xFFEEF2F7)),
              const SizedBox(height: 10),
              _info(Icons.event_outlined, 'Scheduled',
                  s.scheduleDate == null ? '—' : _formatDate(s.scheduleDate)),
              if (e.address.isNotEmpty)
                _info(Icons.location_on_outlined, 'Address', e.address),
              if (e.complainant.isNotEmpty)
                _info(Icons.person_outline, 'Complainant', e.complainant),
              if ((e.complaint?.complainantTel ?? '').isNotEmpty)
                _info(Icons.phone_outlined, 'Phone',
                    e.complaint!.complainantTel!),
              if (e.nature.isNotEmpty)
                _info(Icons.report_outlined, 'Nature', e.nature),
              if ((e.complaint?.dateReceived ?? '').isNotEmpty)
                _info(Icons.inbox_outlined, 'Received',
                    _formatDate(e.complaint!.dateReceived)),
              if (e.inspectorName.isNotEmpty)
                _info(Icons.badge_outlined, 'Inspector', e.inspectorName),
              if (e.complaint == null)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(
                    'Complaint details not downloaded – tap ⟳ to refresh.',
                    style: TextStyle(fontSize: 12, color: _kWarning),
                  ),
                ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  e.draft != null ? 'Continue inspection ›' : 'Start inspection ›',
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _kPrimary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _info(IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: _kTextMuted),
            const SizedBox(width: 8),
            SizedBox(
              width: 88,
              child: Text(label,
                  style: const TextStyle(fontSize: 12.5, color: _kTextMuted)),
            ),
            Expanded(
              child: Text(value,
                  style: const TextStyle(
                      fontSize: 13.5,
                      color: _kTextDark,
                      fontWeight: FontWeight.w500)),
            ),
          ],
        ),
      );

  Widget _badge(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(text,
            style: TextStyle(
                fontSize: 11.5, fontWeight: FontWeight.w700, color: color)),
      );

  Widget _empty(IconData icon, String title, String message) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 80),
          Icon(icon, size: 56, color: _kPrimary),
          const SizedBox(height: 16),
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 17, fontWeight: FontWeight.w600, color: _kTextDark)),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: _kTextMuted, fontSize: 14)),
          ),
        ],
      );
}

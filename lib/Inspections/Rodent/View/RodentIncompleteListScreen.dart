import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:quincy/Inspections/Rodent/Model/RodentModels.dart';
import 'package:quincy/Inspections/Rodent/View/RodentDetailsScreen.dart';
import 'package:quincy/Inspections/Rodent/ViewModel/RodentInspectionFormViewModel.dart';
import 'package:quincy/Inspections/Rodent/ViewModel/RodentInspectionViewModel.dart';
import 'package:quincy/Login/ViewModel/LoginViewModel.dart';

const _kPrimary = Color(0xFF1565C0);
const _kPrimaryLight = Color(0xFF1E88E5);
const _kBackground = Color(0xFFF5F7FA);
const _kTextDark = Color(0xFF1A2B3C);
const _kTextMuted = Color(0xFF6B7A90);
const _kError = Color(0xFFD32F2F);
const _kSuccess = Color(0xFF2E7D32);

const _kSteps = ['Establishment', 'Inspection Form', 'Final Submit', 'Email'];
const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "2026-10-27" → "Oct 27, 2026"
String _formatDate(String raw) {
  final d = DateTime.tryParse(raw);
  if (d == null) return raw;
  return '${_months[d.month - 1]} ${d.day.toString().padLeft(2, '0')}, ${d.year}';
}

/// Saved (not submitted) Rodent inspections of the logged-in user.
/// Tap → continue in RodentDetailsScreen. Delete → removes the local data.
class RodentIncompleteListScreen extends StatefulWidget {
  const RodentIncompleteListScreen({super.key, this.initialQuery});

  final String? initialQuery;

  @override
  State<RodentIncompleteListScreen> createState() =>
      _RodentIncompleteListScreenState();
}

class _RodentIncompleteListScreenState
    extends State<RodentIncompleteListScreen> {
  final RodentInspectionViewModel _vm = RodentInspectionViewModel();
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
    _userId = loginVM?.user?.id ?? await _vm.getLoggedInUserId();
    await _reload();
    if (mounted) setState(() => _initialised = true);
  }

  Future<void> _reload() async {
    final id = _userId;
    if (id != null) await _vm.loadIncomplete(id);
  }

  Future<void> _open(RodentInspectionModel i) async {
    FocusScope.of(context).unfocus();
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RodentDetailsScreen(
          mode: RodentEntryMode.incomplete,
          inspectionId: i.inspectionId,
        ),
      ),
    );
    if (mounted) await _reload();
  }

  Future<void> _confirmDelete(RodentInspectionModel i) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete inspection?'),
        content: Text('The saved inspection for ${i.title} – answers, photos '
            'and signature – will be removed from this device. '
            'This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: _kError),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await _vm.delete(i.inspectionId);
    } catch (e) {
      debugPrint('❌ Delete rodent inspection error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBackground,
      appBar: AppBar(
        foregroundColor: Colors.white,
        backgroundColor: _kPrimary,
        title: const Text('Incomplete Rodent Inspections'),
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
                suffixIcon: _query.isEmpty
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
        builder: (context, _) => _body(_vm.incomplete),
      ),
    );
  }

  Widget _body(List<RodentInspectionModel> list) {
    if (!_initialised || (_vm.isLoading && !_vm.hasData)) {
      return const Center(child: CircularProgressIndicator(color: _kPrimary));
    }
    if (_userId == null) {
      return _empty(Icons.person_off_outlined, 'Not logged in',
          'Please log in again to see your inspections.');
    }
    if (!_vm.hasData) {
      return _empty(Icons.task_alt, 'No incomplete inspections',
          'Inspections you start from Rodent → New are saved here until '
              'they are submitted.');
    }
    if (list.isEmpty) {
      return _empty(Icons.search_off, 'No matching inspections',
          'Nothing matches "$_query".');
    }
    return RefreshIndicator(
      color: _kPrimary,
      onRefresh: _reload,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        itemCount: list.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, i) => _card(list[i]),
      ),
    );
  }

  Widget _card(RodentInspectionModel i) {
    final step = i.currentStep.clamp(0, _kSteps.length - 1);
    final answered = _vm.answeredCount(i.inspectionId);
    final total = _vm.totalItems;
    final progress = total == 0 ? 0.0 : (answered / total).clamp(0.0, 1.0);
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _open(i),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 4, 14),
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
                      Text(i.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: _kTextDark)),
                      const SizedBox(height: 2),
                      Text(
                        [
                          i.complaintNumber.isEmpty
                              ? 'Without complaint'
                              : i.complaintNumber,
                          if (i.establishmentType.isNotEmpty)
                            i.establishmentType,
                          if (i.dateOfInspection.isNotEmpty)
                            _formatDate(i.dateOfInspection),
                        ].join(' · '),
                        style:
                            const TextStyle(fontSize: 12, color: _kTextMuted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Delete',
                  onPressed: () => _confirmDelete(i),
                  icon: const Icon(Icons.delete_outline, color: _kError),
                ),
              ]),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Row(children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 6,
                        backgroundColor: const Color(0xFFE8F1FC),
                        color: progress >= 1 ? _kSuccess : _kPrimaryLight,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(total == 0 ? '$answered answered' : '$answered / $total',
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _kPrimary)),
                ]),
              ),
              const SizedBox(height: 6),
              Text('Step ${step + 1}: ${_kSteps[step]}',
                  style: const TextStyle(fontSize: 12, color: _kTextMuted)),
            ],
          ),
        ),
      ),
    );
  }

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

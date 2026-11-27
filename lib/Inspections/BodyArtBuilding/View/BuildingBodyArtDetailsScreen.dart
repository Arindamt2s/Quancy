import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtPermitModel.dart';
import 'package:quincy/Inspections/BodyArtBuilding/Model/BuildingBodyArtModels.dart';
import 'package:quincy/Inspections/BodyArtBuilding/View/BuildingBodyArtUi.dart';
import 'package:quincy/Inspections/BodyArtBuilding/ViewModel/BuildingBodyArtInspectionViewModel.dart';
import 'package:quincy/Inspector/Model/InspectorModel.dart';
import 'package:quincy/Inspector/ViewModel/InspectorViewModel.dart';
import 'package:quincy/Login/ViewModel/LoginViewModel.dart';
import 'package:quincy/PDF/BodyArtReportPdf.dart';
import 'package:quincy/Utilities/signPad.dart';

/// Photo slots per item → API fields image, image1, image2, image3.
const _kPhotoSlots = 4;

/// Item card body (grey, like the web form).
const _kItemBodyBg = Color(0xFFEDEDED);

/// Final Submit → Browse document: allowed types and max size.
const _kDocExtensions = ['pdf', 'doc', 'docx', 'xls', 'xlsx', 'jpg', 'jpeg', 'png'];
const _kMaxDocBytes = 10 * 1024 * 1024; // 10 MB

/// Where the inspection was started from.
enum BuildingBodyArtEntryMode { newInspection, incomplete }

/// Body Art Building inspection:
/// Establishment → Inspection Items (grouped by section) → Final Submit → Email.
class BuildingBodyArtDetailsScreen extends StatefulWidget {
  final BuildingBodyArtEntryMode mode;

  /// New inspection from a permit: pass [permit] or [permitId].
  final BodyArtPermitModel? permit;
  final int? permitId;

  /// New inspection from a schedule.
  final BuildingBodyArtScheduleModel? schedule;

  /// Saved inspection to resume (incomplete).
  final String? inspectionId;

  /// Tab to open after loading (0 = Establishment … 3 = Email).
  final int initialStep;

  const BuildingBodyArtDetailsScreen({
    super.key,
    required this.mode,
    this.permit,
    this.permitId,
    this.schedule,
    this.inspectionId,
    this.initialStep = 0,
  });

  @override
  State<BuildingBodyArtDetailsScreen> createState() =>
      _BuildingBodyArtDetailsScreenState();
}

class _BuildingBodyArtDetailsScreenState
    extends State<BuildingBodyArtDetailsScreen> {
  static const _steps = [
    'Establishment',
    'Inspection Items',
    'Final Submit',
    'Email',
  ];

  final BuildingBodyArtInspectionViewModel _vm = BuildingBodyArtInspectionViewModel();
  final ScrollController _stepScrollCtrl = ScrollController();
  final ImagePicker _picker = ImagePicker();
  final Map<int, TextEditingController> _commentCtrls = {};

  /// Collapsed section ids on the Inspection Items tab (-1 = "Other items").
  final Set<int> _collapsed = {};

  int _currentStep = 0;
  bool _docBusy = false; // copying the browsed document
  bool _showErrors = false;
  bool _finalShowErrors = false;

  Future<Uint8List>? _reportFuture;

  bool get _isNew => widget.mode == BuildingBodyArtEntryMode.newInspection;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    for (final c in _commentCtrls.values) {
      c.dispose();
    }
    _stepScrollCtrl.dispose();
    _vm.dispose(); // flushes pending saves
    super.dispose();
  }

  // ---------------- Load ----------------

  Future<void> _load() async {
    LoginViewModel? loginVM;
    try {
      loginVM = Provider.of<LoginViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      loginVM = null;
    }
    final user = loginVM?.user ?? await DBManager.instance.getLoggedInUser();
    if (!mounted) return;

    final inspectors = await _loadInspectors(
      userId: user?.id,
      firstName: user?.firstName ?? '',
      lastName: user?.lastName ?? '',
    );
    if (!mounted) return;

    await _vm.load(
      userId: user?.id,
      inspectors: inspectors,
      permit: _isNew ? widget.permit : null,
      permitId: _isNew ? widget.permitId : null,
      schedule: _isNew ? widget.schedule : null,
      inspectionId: _isNew ? null : widget.inspectionId,
    );
    if (!mounted) return;

    if (widget.initialStep > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _goToStep(widget.initialStep.clamp(0, _steps.length - 1));
      });
    }
  }

  Future<List<InspectorModel>> _loadInspectors({
    required int? userId,
    required String firstName,
    required String lastName,
  }) async {
    var list = <InspectorModel>[];
    try {
      InspectorViewModel? vm;
      try {
        vm = Provider.of<InspectorViewModel>(context, listen: false);
      } on ProviderNotFoundException {
        vm = null;
      }
      if (vm != null) {
        if (!vm.hasData) await vm.loadFromDb();
        list = vm.inspectors.toList();
      }
      if (list.isEmpty) list = await DBManager.instance.getInspectors();
    } catch (e) {
      debugPrint('❌ Load inspectors error: $e');
    }
    if (list.isEmpty && userId != null) {
      final name = '$firstName $lastName'.trim();
      if (name.isNotEmpty) {
        list = [InspectorModel(id: userId, firstName: firstName, lastName: lastName)];
      }
    }
    return list;
  }

  // ---------------- Step navigation ----------------

  bool _validateStep(int step) {
    switch (step) {
      case 0:
        final missing = _vm.missingEstablishment();
        if (missing.isNotEmpty) {
          setState(() => _showErrors = true);
          _showSnack('Please fill: ${missing.join(', ')}.', isError: true);
          return false;
        }
        return true;
      case 2:
        final missing = _vm.missingFinal();
        if (missing.isNotEmpty) {
          setState(() => _finalShowErrors = true);
          _showSnack('Please fill: ${missing.join(', ')}.', isError: true);
          return false;
        }
        return true;
      default:
        return true;
    }
  }

  Future<void> _goToStep(int target) async {
    if (target == _currentStep || _vm.isSaving || _vm.isSubmitting) return;

    if (target > _currentStep) {
      for (var s = _currentStep; s < target; s++) {
        if (!_validateStep(s)) {
          if (s != _currentStep) await _goToStep(s);
          return;
        }
      }
    }
    FocusScope.of(context).unfocus();

    if (_currentStep == 1) await _vm.saveAllAnswers();

    if (_currentStep == 0 || _vm.inspectionId == null) {
      final ok = await _vm.saveInspection(step: target);
      if (!mounted) return;
      if (!ok) {
        _showSnack('Could not save the inspection. Please log in again.',
            isError: true);
        return;
      }
    } else {
      await _vm.saveInspection();
      await _vm.markStep(target);
    }
    if (!mounted) return;

    if (target == 3) _reportFuture = _generateReport();

    setState(() => _currentStep = target);
    _scrollStepIntoView(target);
  }

  void _scrollStepIntoView(int step) {
    if (!_stepScrollCtrl.hasClients) return;
    final max = _stepScrollCtrl.position.maxScrollExtent;
    _stepScrollCtrl.animateTo(
      ((max / (_steps.length - 1)) * step).clamp(0, max),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError ? kBbaError : kBbaPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ));
  }

  Future<bool> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Leave inspection?'),
        content: Text(
          _vm.inspectionId != null
              ? 'Your answers are saved in Incomplete inspections. '
                  'You can continue later.'
              : 'Any information you entered will be lost.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Stay')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: kBbaError),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    return leave == true;
  }

  // ---------------- Pickers ----------------

  String _fmt(DateTime? d) =>
      d == null ? '' : BuildingBodyArtInspectionViewModel.apiDate(d);

  Future<DateTime?> _pickDate(DateTime? current) async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final first = DateTime(now.year - 2);
    final last = DateTime(now.year + 2);
    var initial = current ?? now;
    if (initial.isBefore(first) || initial.isAfter(last)) initial = now;
    return showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: Theme.of(ctx)
              .colorScheme
              .copyWith(primary: kBbaPrimary, onPrimary: Colors.white),
        ),
        child: child!,
      ),
    );
  }

  // ---------------- UI ----------------

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (!await _confirmLeave() || !mounted) return;
        await _vm.flush();
        if (mounted) Navigator.pop(context);
      },
      child: ListenableBuilder(
        listenable: _vm,
        builder: (context, _) => Scaffold(
          backgroundColor: kBbaBackground,
          appBar: _buildAppBar(),
          body: _vm.isLoading
              ? const Center(child: CircularProgressIndicator(color: kBbaPrimary))
              : Column(
                  children: [
                    _buildStepper(),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        child: KeyedSubtree(
                          key: ValueKey(_currentStep),
                          child: _buildStepContent(),
                        ),
                      ),
                    ),
                  ],
                ),
          bottomNavigationBar: _vm.isLoading ? null : _buildBottomBar(),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    final id = _vm.inspectionId;
    final parts = <String>[
      if (id != null) '${_isNew ? 'New' : 'Incomplete'} • $id'
      else if (_vm.permitNumber.isNotEmpty) 'New inspection • ${_vm.permitNumber}'
      else 'New inspection',
      if (_vm.fromSchedule) 'Schedule #${_vm.scheduleId}',
    ];
    return AppBar(
      elevation: 0,
      foregroundColor: Colors.white,
      flexibleSpace: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [kBbaPrimaryLight, kBbaPrimary],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
      ),
      titleSpacing: 0,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Body Art Building Inspection',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 2),
          Text(parts.join('  •  '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: Colors.white70)),
        ],
      ),
    );
  }

  Widget _buildStepper() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: SingleChildScrollView(
        controller: _stepScrollCtrl,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: List.generate(_steps.length, (i) {
            final isActive = i == _currentStep;
            final isDone = !isActive && i < _vm.maxReachedStep;
            return Padding(
              padding: EdgeInsets.only(right: i == _steps.length - 1 ? 0 : 8),
              child: Material(
                color: isActive ? kBbaPrimary : kBbaStepInactive,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _goToStep(i),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    constraints: const BoxConstraints(minWidth: 150),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isDone ? kBbaPrimaryLight : Colors.white,
                          ),
                          child: isDone
                              ? const Icon(Icons.check, size: 16, color: Colors.white)
                              : Text(
                                  '${i + 1}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: isActive ? kBbaPrimary : kBbaPrimaryLight,
                                  ),
                                ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          _steps[i],
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                            color: isActive ? Colors.white : kBbaPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildStepContent() {
    switch (_currentStep) {
      case 0:
        return _buildEstablishmentStep();
      case 1:
        return _buildItemsStep();
      case 2:
        return _buildFinalSubmitStep();
      default:
        return _buildEmailStep();
    }
  }

  // ---------- Step 1: Establishment ----------

  Widget _buildEstablishmentStep() {
    final missing = _showErrors ? _vm.missingEstablishment() : const <String>[];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        BbaSectionCard(
          title: 'Facility Details',
          icon: Icons.domain_outlined,
          subtitle: _vm.fromSchedule
              ? 'Pre-filled from the inspection schedule'
              : (_vm.lockPermitFields
                  ? 'Pre-filled from the permit record'
                  : 'Facility details from the saved inspection'),
          children: [
            BbaResponsiveRow(flex: const [3, 2], children: [
              _readOnlyField('Facility Name', _vm.facilityName, required: true),
              _readOnlyField('Permit Number', _vm.permitNumber, required: true),
            ]),
            BbaResponsiveRow(flex: const [1], children: [
              _readOnlyField('Address', _vm.address),
            ]),
            BbaResponsiveRow(flex: const [1], children: [
              _readOnlyField('Person in Charge', _vm.personInCharge),
            ]),
            BbaResponsiveRow(flex: const [1], children: [_bodyArtTypes()]),
          ],
        ),
        const SizedBox(height: 16),
        BbaSectionCard(
          title: 'Inspection Visit',
          icon: Icons.event_available_outlined,
          subtitle: 'Required before you can continue',
          children: [
            BbaResponsiveRow(flex: const [1, 1, 2], children: [
              _labeled(
                'Inspection Type',
                required: true,
                child: DropdownButtonFormField<String>(
                  value: _vm.inspectionType,
                  isExpanded: true,
                  icon: const Icon(Icons.keyboard_arrow_down, color: kBbaPrimary),
                  decoration: _inputDecoration(hint: 'Select type').copyWith(
                    errorText: missing.contains('Inspection Type')
                        ? 'Inspection Type is required'
                        : null,
                  ),
                  items: BuildingBodyArtInspectionViewModel.inspectionTypes
                      .map((t) => DropdownMenuItem(
                            value: t,
                            child: Text(t, style: const TextStyle(fontSize: 14)),
                          ))
                      .toList(),
                  onChanged: _vm.setInspectionType,
                ),
              ),
              _labeled(
                'Inspection Date',
                required: true,
                child: _dateField(
                  value: _vm.inspectionDate,
                  error: missing.contains('Inspection Date')
                      ? 'Inspection Date is required'
                      : null,
                  onPicked: _vm.setInspectionDate,
                ),
              ),
              _labeled(
                'Inspector',
                required: true,
                child: _inspectorSelect(
                  error: missing.contains('Inspector') ? 'Inspector is required' : null,
                ),
              ),
            ]),
          ],
        ),
      ],
    );
  }

  Widget _bodyArtTypes() {
    const types = [
      BuildingBodyArtInspectionViewModel.typeBodyPiercing,
      BuildingBodyArtInspectionViewModel.typeScarification,
      BuildingBodyArtInspectionViewModel.typeTattooing,
      BuildingBodyArtInspectionViewModel.typeBranding,
    ];
    return _labeled(
      'Type of Body Art Performed',
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: types.map((type) {
          final on = _vm.isBodyArtTypeSelected(type);
          return Material(
            color: on ? const Color(0xFFE8F1FC) : Colors.white,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _vm.setBodyArtType(type, !on),
              child: Container(
                padding: const EdgeInsets.fromLTRB(4, 2, 12, 2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: on ? kBbaPrimaryLight : kBbaBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Checkbox(
                      value: on,
                      activeColor: kBbaPrimary,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      onChanged: (v) => _vm.setBodyArtType(type, v ?? false),
                    ),
                    Text(
                      type,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: on ? kBbaTextDark : kBbaTextMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _labeled(String label, {required Widget child, bool required = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BbaFieldLabel(label: label, required: required),
        const SizedBox(height: 6),
        child,
      ],
    );
  }

  Widget _readOnlyField(String label, String value, {bool required = false}) {
    return _labeled(
      label,
      required: required,
      child: TextFormField(
        key: ValueKey('ro_${label}_$value'),
        initialValue: value,
        readOnly: true,
        style: const TextStyle(
            fontSize: 14, color: kBbaTextMuted, fontWeight: FontWeight.w500),
        decoration: _inputDecoration(locked: true),
      ),
    );
  }

  Widget _dateField({
    required DateTime? value,
    required ValueChanged<DateTime> onPicked,
    String? error,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () async {
        final d = await _pickDate(value);
        if (d != null && mounted) onPicked(d);
      },
      child: InputDecorator(
        decoration: _inputDecoration(
          hint: 'MM-DD-YYYY',
          prefixIcon: Icons.calendar_month_outlined,
          suffixIcon: Icons.arrow_drop_down,
        ).copyWith(errorText: error),
        isEmpty: value == null,
        child: Text(
          _fmt(value),
          style: const TextStyle(
              fontSize: 14, color: kBbaTextDark, fontWeight: FontWeight.w500),
        ),
      ),
    );
  }

  Widget _inspectorSelect({String? error}) {
    final value = _vm.inspectors.any((i) => i.id == _vm.selectedInspectorId)
        ? _vm.selectedInspectorId
        : null;
    return DropdownButtonFormField<int>(
      key: ValueKey('inspector_${value ?? 'none'}'),
      value: value,
      isExpanded: true,
      icon: const Icon(Icons.keyboard_arrow_down, color: kBbaPrimary),
      decoration: _inputDecoration(
        hint: _vm.inspectors.isEmpty
            ? 'No inspectors – sync on the Dashboard'
            : 'Select inspector',
        prefixIcon: Icons.badge_outlined,
      ).copyWith(errorText: error),
      items: _vm.inspectors
          .map((i) => DropdownMenuItem<int>(
                value: i.id,
                child: Text(i.fullName,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14)),
              ))
          .toList(),
      onChanged: _vm.selectInspector,
    );
  }

  InputDecoration _inputDecoration({
    String? hint,
    bool locked = false,
    IconData? prefixIcon,
    IconData? suffixIcon,
  }) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: c, width: w),
        );
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFFA0AABB), fontSize: 14),
      isDense: true,
      filled: true,
      fillColor: locked ? kBbaReadOnlyFill : Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      prefixIcon:
          prefixIcon == null ? null : Icon(prefixIcon, size: 20, color: kBbaPrimaryLight),
      suffixIcon: locked
          ? const Icon(Icons.lock_outline, size: 16, color: Color(0xFFA0AABB))
          : (suffixIcon == null ? null : Icon(suffixIcon, color: kBbaTextMuted)),
      border: border(kBbaBorder),
      enabledBorder: border(kBbaBorder),
      focusedBorder: border(locked ? kBbaBorder : kBbaPrimary, locked ? 1 : 1.6),
      errorBorder: border(kBbaError),
      focusedErrorBorder: border(kBbaError, 1.6),
      errorStyle: const TextStyle(fontSize: 12),
    );
  }

  // ---------- Step 2: Inspection Items (grouped by section) ----------

  TextEditingController _commentFor(int itemId) =>
      _commentCtrls.putIfAbsent(itemId, () {
        final c = TextEditingController(text: _vm.answers[itemId]?.comment ?? '');
        c.addListener(() => _vm.setComment(itemId, c.text));
        return c;
      });

  Widget _buildItemsStep() {
    final items = _vm.items;
    if (items.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          BbaSectionCard(
            title: 'Inspection items not available',
            icon: Icons.cloud_download_outlined,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    'Inspection items have not been downloaded yet.\n'
                    'Open Body Art Building permits with internet to sync them.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: kBbaTextMuted, fontSize: 14),
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    }

    // Flatten: section header, then its item cards (numbered across sections).
    final groups = _vm.groupedItems;
    final showHeaders = groups.length > 1 || groups.first.section != null;
    final entries = <Object>[];
    var number = 0;
    for (final g in groups) {
      final key = g.section?.id ?? -1;
      if (showHeaders) entries.add(g);
      for (final item in g.items) {
        number++;
        if (!_collapsed.contains(key) || !showHeaders) entries.add((number, item));
      }
    }

    final done = _vm.answeredCount;
    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: done / items.length,
                    minHeight: 6,
                    backgroundColor: const Color(0xFFE8F1FC),
                    color: done == items.length ? kBbaSuccess : kBbaPrimaryLight,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '$done / ${items.length} answered',
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w600, color: kBbaPrimary),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
            itemCount: entries.length,
            itemBuilder: (context, i) {
              final e = entries[i];
              if (e is BuildingBodyArtItemGroup) return _buildSectionHeader(e);
              final (n, item) = e as (int, BuildingBodyArtItemModel);
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _buildItemCard(n, item),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(BuildingBodyArtItemGroup g) {
    final key = g.section?.id ?? -1;
    final collapsed = _collapsed.contains(key);
    final done = g.items.where(_vm.isAnswered).length;
    final all = done == g.items.length;
    final title = g.section?.name.isNotEmpty == true ? g.section!.name : 'Other items';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12, top: 4),
      child: Material(
        color: kBbaPrimary,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() {
            collapsed ? _collapsed.remove(key) : _collapsed.add(key);
          }),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            child: Row(
              children: [
                const Icon(Icons.folder_open_outlined, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: all ? kBbaSuccess : Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '$done / ${g.items.length}',
                    style: const TextStyle(
                        color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(collapsed ? Icons.expand_more : Icons.expand_less,
                    color: Colors.white),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Item marking shown in the header: the item code from the API
  /// ("60.1", "70.02"), or the running number when there is no code.
  String _itemMark(int number, BuildingBodyArtItemModel item) {
    final code = item.code?.trim() ?? '';
    return code.isEmpty ? '$number' : code;
  }

  /// Item name without a leading code the API may already include
  /// ("60.1 Body Art…" → "Body Art…").
  String _itemTitle(String mark, String name) {
    final n = name.trim();
    if (!n.startsWith(mark)) return n;
    return n.substring(mark.length).replaceFirst(RegExp(r'^\s*[>.:\-)]?\s*'), '');
  }

  /// Web-form style item card:
  ///   "60.1 > Item name"                       (teal header)
  ///   [✓][✗]                        [ Comments..            ]
  ///   [📷][🖼]  [📷][🖼]  [📷][🖼]  [📷][🖼]
  /// On phones the comment box moves under the YES / NO buttons.
  Widget _buildItemCard(int number, BuildingBodyArtItemModel item) {
    final a = _vm.answers[item.id];
    final isNo = item.hasYesNo && a?.status == 'N';
    final mark = _itemMark(number, item);
    final photoCount = (a?.photos ?? const <String?>[])
        .where((p) => p != null && p.isNotEmpty)
        .length;

    final comment = item.hasText
        ? TextField(
            controller: _commentFor(item.id),
            minLines: 2,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(fontSize: 14, color: kBbaTextDark),
            decoration: _inputDecoration(
              hint: item.answerType == 'text'
                  ? 'Enter names / details'
                  : 'Comments..',
            ),
          )
        : null;

    return Container(
      decoration: BoxDecoration(
        color: _kItemBodyBg,
        border: Border.all(color: isNo ? kBbaError : kBbaTeal),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ---- Header: "60.1 > Item name" ----
          Container(
            color: kBbaTeal,
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(
                        text: '$mark > ',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      TextSpan(text: _itemTitle(mark, item.name)),
                    ]),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14.5,
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (photoCount > 0) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.22),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.photo_outlined, size: 13, color: Colors.white),
                        const SizedBox(width: 3),
                        Text('$photoCount/$_kPhotoSlots',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          // ---- Body: YES / NO, comment, 4 photo slots ----
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
            child: LayoutBuilder(builder: (context, c) {
              final wide = c.maxWidth >= 640;
              final left = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (item.hasYesNo) ...[
                    _yesNoButtons(item.id, a?.status),
                    const SizedBox(height: 12),
                  ],
                  if (!wide && comment != null) ...[
                    comment,
                    const SizedBox(height: 12),
                  ],
                  _buildPhotoSlots(item.id),
                ],
              );
              if (!wide || comment == null) return left;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: left),
                  const SizedBox(width: 16),
                  Expanded(flex: 6, child: comment),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  /// ✓ / ✗ buttons (web form). Tap the selected one again to clear it.
  Widget _yesNoButtons(int itemId, String? status) {
    Widget btn(IconData icon, String tooltip, String code, Color color) {
      final selected = status == code;
      return Tooltip(
        message: tooltip,
        child: Material(
          color: selected ? color : Colors.white,
          borderRadius: BorderRadius.circular(4),
          elevation: selected ? 0 : 1,
          child: InkWell(
            borderRadius: BorderRadius.circular(4),
            onTap: () => _vm.toggleStatus(itemId, code),
            child: Container(
              width: 46,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: selected ? color : const Color(0xFFCCCCCC)),
              ),
              child: Icon(icon,
                  size: 20, color: selected ? Colors.white : kBbaTextDark),
            ),
          ),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        btn(Icons.check, 'Yes', 'Y', kBbaSuccess),
        const SizedBox(width: 6),
        btn(Icons.close, 'No', 'N', kBbaError),
      ],
    );
  }

  Future<void> _pickPhoto(int itemId, int slot, ImageSource source) async {
    if (_vm.inspectionId == null) {
      _showSnack('Save the Establishment tab first.', isError: true);
      return;
    }
    try {
      final file = await _picker.pickImage(
        source: source,
        imageQuality: 60,
        maxWidth: 1280,
        maxHeight: 1280,
      );
      if (file == null) return;
      await _vm.setPhoto(itemId, slot, file.path);
    } catch (e) {
      debugPrint('❌ Pick photo error: $e');
      if (mounted) {
        _showSnack(
          'Could not add the photo from the '
          '${source == ImageSource.camera ? 'camera' : 'gallery'}.',
          isError: true,
        );
      }
    }
  }

  void _viewPhoto(String path) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Stack(
          children: [
            InteractiveViewer(child: Image.file(File(path))),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: Colors.black54),
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 4 photo slots (image, image1, image2, image3), side by side like the
  /// web form. Empty slot = [📷][🖼] buttons; filled slot = thumbnail + ✕.
  Widget _buildPhotoSlots(int itemId) {
    final photos = _vm.answers[itemId]?.photos;
    return Wrap(
      spacing: 18,
      runSpacing: 12,
      children: List.generate(
        _kPhotoSlots,
        (slot) => _photoSlot(itemId, slot, photos?[slot]),
      ),
    );
  }

  static const double _kSlotWidth = 80;

  Widget _photoSlot(int itemId, int slot, String? path) {
    if (path != null) {
      return SizedBox(
        width: _kSlotWidth,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            GestureDetector(
              onTap: () => _viewPhoto(path),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Image.file(
                  File(path),
                  width: _kSlotWidth,
                  height: 64,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    width: _kSlotWidth,
                    height: 64,
                    color: Colors.white,
                    child: const Icon(Icons.broken_image_outlined,
                        color: kBbaTextMuted),
                  ),
                ),
              ),
            ),
            // Slot number (1–4)
            Positioned(
              left: 3,
              bottom: 3,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text('${slot + 1}',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700)),
              ),
            ),
            Positioned(
              top: -8,
              right: -8,
              child: InkWell(
                onTap: () => _vm.removePhoto(itemId, slot),
                child: const CircleAvatar(
                  radius: 11,
                  backgroundColor: kBbaError,
                  child: Icon(Icons.close, size: 13, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return SizedBox(
      width: _kSlotWidth,
      child: Row(
        children: [
          _photoButton(Icons.photo_camera, 'Camera (photo ${slot + 1})',
              () => _pickPhoto(itemId, slot, ImageSource.camera)),
          const SizedBox(width: 8),
          _photoButton(Icons.image_outlined, 'Gallery (photo ${slot + 1})',
              () => _pickPhoto(itemId, slot, ImageSource.gallery)),
        ],
      ),
    );
  }

  Widget _photoButton(IconData icon, String tooltip, VoidCallback onTap) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(3),
        child: InkWell(
          borderRadius: BorderRadius.circular(3),
          onTap: onTap,
          child: Container(
            width: 34,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(3),
              border: Border.all(color: const Color(0xFFBBBBBB)),
            ),
            child: Icon(icon, size: 18, color: kBbaTextDark),
          ),
        ),
      ),
    );
  }

  // ---------- Step 3: Final Submit ----------

  Widget _buildSignatureCard({required String title, required bool operator}) {
    final path = operator ? _vm.operatorSignPath : _vm.healthSignPath;
    final date = operator ? _vm.operatorSignDate : _vm.healthSignDate;
    final signMissing = _finalShowErrors && path == null;
    final dateMissing = _finalShowErrors && date == null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: signMissing ? kBbaError : kBbaCardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BbaFieldLabel(label: title, required: true),
          const SizedBox(height: 10),
          SignaturePad(
            key: ValueKey(operator ? 'bba_sig_operator' : 'bba_sig_health'),
            imagePath: path,
            onSigned: (png) async {
              try {
                await _vm.setSignature(operator: operator, png: png);
              } catch (e) {
                debugPrint('❌ Save signature error: $e');
                if (mounted) _showSnack('Could not save the signature.', isError: true);
              }
            },
            onCleared: () => _vm.clearSignature(operator: operator),
          ),
          if (signMissing)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('Signature is required',
                  style: TextStyle(color: kBbaError, fontSize: 12)),
            ),
          const SizedBox(height: 14),
          const BbaFieldLabel(label: 'Date', required: true),
          const SizedBox(height: 6),
          _dateField(
            value: date,
            error: dateMissing ? 'Date is required' : null,
            onPicked: (d) => _vm.setSignDate(operator: operator, date: d),
          ),
        ],
      ),
    );
  }

  Widget _buildFinalSubmitStep() {
    return LayoutBuilder(builder: (context, c) {
      final operatorCard =
          _buildSignatureCard(title: 'Signature of Operator:', operator: true);
      final healthCard =
          _buildSignatureCard(title: 'QUINCY HEALTH DEPARTMENT:', operator: false);
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          if (c.maxWidth >= 640)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: operatorCard),
                const SizedBox(width: 16),
                Expanded(child: healthCard),
              ],
            )
          else ...[
            operatorCard,
            const SizedBox(height: 16),
            healthCard,
          ],
          const SizedBox(height: 16),
          _buildDocumentCard(),
        ],
      );
    });
  }

  // ---------- Final Submit: Browse document ("document" in the API) ----------

  Future<void> _browseDocument() async {
    if (_docBusy) return;
    if (_vm.inspectionId == null) {
      _showSnack('Save the Establishment tab first.', isError: true);
      return;
    }
    FocusScope.of(context).unfocus();
    try {
      // file_picker 12+: static API, pickFile() = one file (null = cancelled).
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: _kDocExtensions,
      );
      if (file == null) return; // cancelled
      final path = file.path;
      if (path == null || path.isEmpty) return;
      // Size from the file itself (PlatformFile.size was removed in v13).
      if (await File(path).length() > _kMaxDocBytes) {
        _showSnack('The document is larger than 10 MB. Please pick a smaller file.',
            isError: true);
        return;
      }
      setState(() => _docBusy = true);
      await _vm.setDocument(sourcePath: path, name: file.name);
    } catch (e) {
      debugPrint('❌ Browse document error: $e');
      if (mounted) _showSnack('Could not add the document.', isError: true);
    } finally {
      if (mounted) setState(() => _docBusy = false);
    }
  }

  IconData _docIcon(String? name) {
    final ext = (name ?? '').split('.').last.toLowerCase();
    if (ext == 'pdf') return Icons.picture_as_pdf_outlined;
    if (ext == 'doc' || ext == 'docx') return Icons.description_outlined;
    if (ext == 'xls' || ext == 'xlsx') return Icons.table_chart_outlined;
    if (ext == 'jpg' || ext == 'jpeg' || ext == 'png') return Icons.image_outlined;
    return Icons.insert_drive_file_outlined;
  }

  /// [ Select Document                    | Browse ]  (web form style)
  Widget _buildDocumentCard() {
    final has = _vm.hasDocument;
    final name = _vm.documentName ?? 'Document';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kBbaCardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const BbaFieldLabel(label: 'Document'),
          const SizedBox(height: 10),
          Container(
            height: 46,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: kBbaPrimaryLight.withOpacity(0.55)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: InkWell(
                    onTap: _browseDocument,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: [
                          if (has) ...[
                            Icon(_docIcon(name), size: 20, color: kBbaPrimary),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: Text(
                              has ? name : 'Select Document',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                color: kBbaTextDark,
                                fontWeight: has ? FontWeight.w600 : FontWeight.w400,
                              ),
                            ),
                          ),
                          if (_docBusy)
                            const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: kBbaPrimary),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (has && !_docBusy)
                  IconButton(
                    tooltip: 'Remove document',
                    icon: const Icon(Icons.close, size: 18, color: kBbaError),
                    onPressed: _vm.clearDocument,
                  ),
                Material(
                  color: const Color(0xFFE9ECEF),
                  child: InkWell(
                    onTap: _docBusy ? null : _browseDocument,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        border: Border(left: BorderSide(color: Color(0xFFCED4DA))),
                      ),
                      child: const Text('Browse',
                          style: TextStyle(fontSize: 14, color: kBbaTextDark)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'PDF, Word, Excel or image, up to 10 MB. Sent with the inspection.',
            style: TextStyle(fontSize: 12, color: kBbaTextMuted),
          ),
        ],
      ),
    );
  }

  Future<void> _onSubmit() async {
    FocusScope.of(context).unfocus();
    if (!_validateStep(0) || !_validateStep(2)) return;

    final outcome = await _vm.submit();
    if (!mounted) return;
    if (!outcome.success) {
      _showSnack(outcome.message, isError: true);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(outcome.message),
      behavior: SnackBarBehavior.floating,
      backgroundColor: kBbaSuccess,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ));
    Navigator.of(context).popUntil((route) => route.isFirst); // Dashboard
  }

  // ---------- Step 4: Email (PDF) ----------

  Future<Uint8List> _generateReport() async =>
      BodyArtReportPdf.build(await _vm.buildReportData());

  Future<void> _emailReport() async {
    try {
      final bytes = await (_reportFuture ??= _generateReport());
      await Printing.sharePdf(
        bytes: bytes,
        filename: _vm.reportFileName(),
        subject: 'Body Art Building Inspection Report - ${_vm.facilityName}',
      );
    } catch (e) {
      debugPrint('❌ Share report error: $e');
      if (mounted) _showSnack('Could not open the PDF.', isError: true);
    }
  }

  Widget _buildEmailStep() {
    final future = _reportFuture ??= _generateReport();
    return Container(
      color: const Color(0xFFE9ECF1),
      child: PdfPreview(
        build: (_) => future,
        pdfFileName: _vm.reportFileName(),
        allowPrinting: true,
        allowSharing: true,
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
        loadingWidget: const CircularProgressIndicator(color: kBbaPrimary),
        onError: (context, error) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Could not create the PDF.\n$error',
                textAlign: TextAlign.center,
                style: const TextStyle(color: kBbaError)),
          ),
        ),
      ),
    );
  }

  // ---------- Bottom bar ----------

  Widget _buildBottomBar() {
    final isFirst = _currentStep == 0;
    final isLast = _currentStep == _steps.length - 1;
    final isSubmitStep = _currentStep == 2;
    final busy = _vm.isSubmitting;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              if (!isFirst) ...[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: busy ? null : () => _goToStep(_currentStep - 1),
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Back'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: kBbaPrimary,
                      side: const BorderSide(color: kBbaPrimary),
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: busy
                      ? null
                      : (isLast
                          ? _emailReport
                          : (isSubmitStep
                              ? _onSubmit
                              : () => _goToStep(_currentStep + 1))),
                  icon: busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : Icon(isLast
                          ? Icons.email_outlined
                          : (isSubmitStep
                              ? Icons.check_circle_outline
                              : Icons.arrow_forward)),
                  label: Text(busy
                      ? 'Submitting...'
                      : (isLast
                          ? 'Email PDF'
                          : (isSubmitStep
                              ? 'Submit'
                              : 'Next: ${_steps[_currentStep + 1]}'))),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kBbaPrimary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(50),
                    textStyle:
                        const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

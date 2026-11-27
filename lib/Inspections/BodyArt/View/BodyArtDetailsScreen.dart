import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtAnswerModel.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtItemModel.dart';
import 'package:quincy/Inspections/BodyArt/Model/BodyArtPermitModel.dart';
import 'package:quincy/Inspections/BodyArt/ViewModel/BodyArtInspectionViewModel.dart';
import 'package:quincy/Inspector/Model/InspectorModel.dart';
import 'package:quincy/Inspector/ViewModel/InspectorViewModel.dart';
import 'package:quincy/Login/ViewModel/LoginViewModel.dart';
import 'package:quincy/PDF/BodyArtReportPdf.dart';
import 'package:quincy/Utilities/signPad.dart';

// ---------------- Theme (same as Food) ----------------
const _kPrimary = Color(0xFF1565C0);
const _kPrimaryLight = Color(0xFF1E88E5);
const _kStepInactive = Color(0xFFDCEAFB);
const _kBackground = Color(0xFFF5F7FA);
const _kTextDark = Color(0xFF1A2B3C);
const _kTextMuted = Color(0xFF6B7A90);
const _kBorder = Color(0xFFDCE3EC);
const _kReadOnlyFill = Color(0xFFEFF2F6);
const _kError = Color(0xFFD32F2F);
const _kSuccess = Color(0xFF2E7D32);

/// Photo upload slots shown per item (the API's "image" field).
/// The model keeps 4 slots (image, image1–3) so saved rows and the
/// submit request stay unchanged; only the first is used on screen.
const _kPhotoSlots = 1;

/// Where the inspection was started from.
enum BodyArtInspectionEntryMode { newInspection, incomplete }

/// Body Art inspection: Establishment → Inspection Items → Final Submit → Email.
/// All state and saving lives in [BodyArtInspectionViewModel];
/// this screen only shows it and forwards user input.
class BodyArtDetailsScreen extends StatefulWidget {
  final BodyArtInspectionEntryMode mode;

  /// Permit to pre-fill from (new inspection). Pass [permit] or [permitId].
  final BodyArtPermitModel? permit;
  final int? permitId;

  /// Saved inspection to resume (incomplete).
  final String? inspectionId;

  /// Tab to open after loading (0 = Establishment … 3 = Email).
  final int initialStep;

  const BodyArtDetailsScreen({
    super.key,
    required this.mode,
    this.permit,
    this.permitId,
    this.inspectionId,
    this.initialStep = 0,
  });

  @override
  State<BodyArtDetailsScreen> createState() => _BodyArtDetailsScreenState();
}

class _BodyArtDetailsScreenState extends State<BodyArtDetailsScreen> {
  static const _steps = [
    'Establishment',
    'Inspection Items',
    'Final Submit',
    'Email',
  ];

  final BodyArtInspectionViewModel _vm = BodyArtInspectionViewModel();
  final ScrollController _stepScrollCtrl = ScrollController();
  final ImagePicker _picker = ImagePicker();

  /// itemId → comment / text box controller
  final Map<int, TextEditingController> _commentCtrls = {};

  int _currentStep = 0;
  bool _showErrors = false; // Establishment
  bool _finalShowErrors = false; // Final Submit

  Future<Uint8List>? _reportFuture;

  bool get _isNew => widget.mode == BodyArtInspectionEntryMode.newInspection;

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
      inspectionId: _isNew ? null : widget.inspectionId,
    );
    if (!mounted) return;

    if (widget.initialStep > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _goToStep(widget.initialStep.clamp(0, _steps.length - 1));
      });
    }
  }

  /// Synced inspectors; the logged-in user as an offline fallback.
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

    // Moving forward: every step before the target must be valid.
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

    // Leaving the Establishment tab creates / updates the inspection row.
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
        backgroundColor: isError ? _kError : _kPrimary,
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
            style: TextButton.styleFrom(foregroundColor: _kError),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    return leave == true;
  }

  // ---------------- Pickers ----------------

  String _fmt(DateTime? d) =>
      d == null ? '' : BodyArtInspectionViewModel.apiDate(d);

  ThemeData _pickerTheme(BuildContext ctx) => Theme.of(ctx).copyWith(
        colorScheme: Theme.of(ctx).colorScheme.copyWith(
              primary: _kPrimary,
              onPrimary: Colors.white,
            ),
      );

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
      builder: (ctx, child) => Theme(data: _pickerTheme(ctx), child: child!),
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
          backgroundColor: _kBackground,
          appBar: _buildAppBar(),
          body: _vm.isLoading
              ? const Center(child: CircularProgressIndicator(color: _kPrimary))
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
    return AppBar(
      elevation: 0,
      foregroundColor: Colors.white,
      flexibleSpace: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [_kPrimaryLight, _kPrimary],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
      ),
      titleSpacing: 0,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Body Art Inspection',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 2),
          Text(
            id != null
                ? '${_isNew ? 'New' : 'Incomplete'} • $id'
                : (_vm.permitNumber.isNotEmpty
                    ? 'New inspection • ${_vm.permitNumber}'
                    : 'New inspection'),
            style: const TextStyle(fontSize: 12, color: Colors.white70),
          ),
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
                color: isActive ? _kPrimary : _kStepInactive,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _goToStep(i),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                            color: isDone ? _kPrimaryLight : Colors.white,
                          ),
                          child: isDone
                              ? const Icon(Icons.check,
                                  size: 16, color: Colors.white)
                              : Text(
                                  '${i + 1}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: isActive ? _kPrimary : _kPrimaryLight,
                                  ),
                                ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          _steps[i],
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight:
                                isActive ? FontWeight.w700 : FontWeight.w600,
                            color: isActive ? Colors.white : _kPrimary,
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
    final locked = _vm.lockPermitFields;
    final missing = _showErrors ? _vm.missingEstablishment() : const <String>[];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        _SectionCard(
          title: 'Facility Details',
          icon: Icons.storefront_outlined,
          subtitle: locked
              ? 'Pre-filled from the permit record'
              : 'Facility details from the saved inspection',
          children: [
            _ResponsiveRow(flex: const [3, 2], children: [
              _readOnlyField('Facility Name', _vm.facilityName, required: true),
              _readOnlyField('Permit Number', _vm.permitNumber, required: true),
            ]),
            _ResponsiveRow(flex: const [1], children: [
              _readOnlyField('Address', _vm.address),
            ]),
            _ResponsiveRow(flex: const [1], children: [
              _readOnlyField('Person in Charge', _vm.personInCharge),
            ]),
            _ResponsiveRow(flex: const [1], children: [_bodyArtTypes()]),
          ],
        ),
        const SizedBox(height: 16),
        _SectionCard(
          title: 'Inspection Visit',
          icon: Icons.event_available_outlined,
          subtitle: 'Required before you can continue',
          children: [
            _ResponsiveRow(flex: const [1, 1, 2], children: [
              _labeled(
                'Inspection Type',
                required: true,
                child: DropdownButtonFormField<String>(
                  value: _vm.inspectionType,
                  isExpanded: true,
                  icon: const Icon(Icons.keyboard_arrow_down, color: _kPrimary),
                  decoration: _inputDecoration(hint: 'Select type').copyWith(
                    errorText: missing.contains('Inspection Type')
                        ? 'Inspection Type is required'
                        : null,
                  ),
                  items: BodyArtInspectionViewModel.inspectionTypes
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
                  error: missing.contains('Inspector')
                      ? 'Inspector is required'
                      : null,
                ),
              ),
            ]),
          ],
        ),
      ],
    );
  }

  /// Type of Body Art Performed: checked from the permit response
  /// (license_type_body_piercing / _scarification / _tattooing / _branding),
  /// tap to select or deselect.
  Widget _bodyArtTypes() {
    const types = [
      BodyArtInspectionViewModel.typeBodyPiercing,
      BodyArtInspectionViewModel.typeScarification,
      BodyArtInspectionViewModel.typeTattooing,
      BodyArtInspectionViewModel.typeBranding,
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
                  border: Border.all(color: on ? _kPrimaryLight : _kBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Checkbox(
                      value: on,
                      activeColor: _kPrimary,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      onChanged: (v) => _vm.setBodyArtType(type, v ?? false),
                    ),
                    Text(
                      type,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: on ? _kTextDark : _kTextMuted,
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

  Widget _labeled(String label,
      {required Widget child, bool required = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FieldLabel(label: label, required: required),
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
            fontSize: 14, color: _kTextMuted, fontWeight: FontWeight.w500),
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
              fontSize: 14, color: _kTextDark, fontWeight: FontWeight.w500),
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
      icon: const Icon(Icons.keyboard_arrow_down, color: _kPrimary),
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
      fillColor: locked ? _kReadOnlyFill : Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      prefixIcon: prefixIcon == null
          ? null
          : Icon(prefixIcon, size: 20, color: _kPrimaryLight),
      suffixIcon: locked
          ? const Icon(Icons.lock_outline, size: 16, color: Color(0xFFA0AABB))
          : (suffixIcon == null ? null : Icon(suffixIcon, color: _kTextMuted)),
      border: border(_kBorder),
      enabledBorder: border(_kBorder),
      focusedBorder: border(locked ? _kBorder : _kPrimary, locked ? 1 : 1.6),
      errorBorder: border(_kError),
      focusedErrorBorder: border(_kError, 1.6),
      errorStyle: const TextStyle(fontSize: 12),
    );
  }

  // ---------- Step 2: Inspection Items ----------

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
          _SectionCard(
            title: 'Inspection items not available',
            icon: Icons.cloud_download_outlined,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    'Inspection items have not been downloaded yet.\n'
                    'Open Body Art permits with internet to sync them.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _kTextMuted, fontSize: 14),
                  ),
                ),
              ),
            ],
          ),
        ],
      );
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
                    color: done == items.length ? _kSuccess : _kPrimaryLight,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '$done / ${items.length} answered',
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w600, color: _kPrimary),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, i) => _buildItemCard(i + 1, items[i]),
          ),
        ),
      ],
    );
  }

  Widget _buildItemCard(int number, BodyArtItemModel item) {
    final a = _vm.answers[item.id];
    final isNo = item.hasYesNo && a?.status == 'N';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isNo ? _kError.withOpacity(0.5) : const Color(0xFFE3EAF3),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: const Color(0xFF0097B2), // web form teal header
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Text.rich(
              TextSpan(children: [
                TextSpan(
                    text: '$number. ',
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                TextSpan(text: item.name),
              ]),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14.5,
                height: 1.3,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (item.hasYesNo) ...[
                  _yesNoButtons(item.id, a?.status),
                  const SizedBox(height: 12),
                ],
                if (item.hasText) ...[
                  TextField(
                    controller: _commentFor(item.id),
                    minLines: 2,
                    maxLines: 5,
                    textCapitalization: TextCapitalization.sentences,
                    style: const TextStyle(fontSize: 14, color: _kTextDark),
                    decoration: _inputDecoration(
                      hint: item.answerType == BodyArtItemModel.typeText
                          ? 'Enter names / details'
                          : 'Comments..',
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                _buildPhotoSlots(item.id),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _yesNoButtons(int itemId, String? status) {
    Widget btn(String label, String code, Color color) {
      final selected = status == code;
      return SizedBox(
        height: 40,
        child: Material(
          color: selected ? color : Colors.white,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => _vm.toggleStatus(itemId, code),
            child: Container(
              constraints: const BoxConstraints(minWidth: 64),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border:
                    Border.all(color: selected ? color : const Color(0xFFD5DCE5)),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : _kTextDark,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        btn('YES', 'Y', _kSuccess),
        const SizedBox(width: 8),
        btn('NO', 'N', _kError),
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

  Widget _buildPhotoSlots(int itemId) {
    final photos = _vm.answers[itemId]?.photos;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: List.generate(_kPhotoSlots, (slot) {
        final path = photos?[slot];
        if (path != null) {
          return Stack(
            clipBehavior: Clip.none,
            children: [
              GestureDetector(
                onTap: () => _viewPhoto(path),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.file(
                    File(path),
                    width: 76,
                    height: 76,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      width: 76,
                      height: 76,
                      color: const Color(0xFFF6F9FD),
                      child: const Icon(Icons.broken_image_outlined,
                          color: _kTextMuted),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: -8,
                right: -8,
                child: InkWell(
                  onTap: () => _vm.removePhoto(itemId, slot),
                  child: const CircleAvatar(
                    radius: 11,
                    backgroundColor: _kError,
                    child: Icon(Icons.close, size: 13, color: Colors.white),
                  ),
                ),
              ),
            ],
          );
        }
        return Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            color: const Color(0xFFF6F9FD),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFD5E2F2)),
          ),
          child: Column(
            children: [
              _photoButton(Icons.photo_camera_outlined, 'Camera',
                  () => _pickPhoto(itemId, slot, ImageSource.camera)),
              const Divider(height: 1, color: Color(0xFFE1E9F3)),
              _photoButton(Icons.photo_library_outlined, 'Gallery',
                  () => _pickPhoto(itemId, slot, ImageSource.gallery)),
            ],
          ),
        );
      }),
    );
  }

  Widget _photoButton(IconData icon, String tooltip, VoidCallback onTap) {
    return Expanded(
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          child: Center(child: Icon(icon, size: 20, color: _kPrimary)),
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
        border: Border.all(
            color: signMissing ? _kError : const Color(0xFFE3EAF3)),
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
          _FieldLabel(label: title, required: true),
          const SizedBox(height: 10),
          SignaturePad(
            key: ValueKey(operator ? 'sig_operator' : 'sig_health'),
            imagePath: path,
            onSigned: (png) async {
              try {
                await _vm.setSignature(operator: operator, png: png);
              } catch (e) {
                debugPrint('❌ Save signature error: $e');
                if (mounted) {
                  _showSnack('Could not save the signature.', isError: true);
                }
              }
            },
            onCleared: () => _vm.clearSignature(operator: operator),
          ),
          if (signMissing)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('Signature is required',
                  style: TextStyle(color: _kError, fontSize: 12)),
            ),
          const SizedBox(height: 14),
          const _FieldLabel(label: 'Date', required: true),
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
      final healthCard = _buildSignatureCard(
          title: 'QUINCY HEALTH DEPARTMENT:', operator: false);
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
        ],
      );
    });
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
      backgroundColor: _kSuccess,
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
        subject: 'Body Art Inspection Report - ${_vm.facilityName}',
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
        loadingWidget: const CircularProgressIndicator(color: _kPrimary),
        onError: (context, error) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Could not create the PDF.\n$error',
                textAlign: TextAlign.center,
                style: const TextStyle(color: _kError)),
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
                      foregroundColor: _kPrimary,
                      side: const BorderSide(color: _kPrimary),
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
                    backgroundColor: _kPrimary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(50),
                    textStyle: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w600),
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

// ---------------- Reusable widgets ----------------

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final String? subtitle;
  final List<Widget> children;

  const _SectionCard({
    required this.title,
    required this.icon,
    required this.children,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE3EAF3)),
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
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Color(0xFFEEF2F7))),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 20, color: _kPrimary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: _kTextDark,
                          )),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(subtitle!,
                            style: const TextStyle(
                                fontSize: 12, color: _kTextMuted)),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Column(children: children),
          ),
        ],
      ),
    );
  }
}

/// Fields side-by-side on tablets, stacked on phones.
class _ResponsiveRow extends StatelessWidget {
  final List<Widget> children;
  final List<int> flex;

  const _ResponsiveRow({required this.children, required this.flex});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth < 640) {
        return Column(
          children: children
              .map((c) => Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: c,
                  ))
              .toList(),
        );
      }
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(width: 14),
              Expanded(
                flex: i < flex.length ? flex[i] : 1,
                child: children[i],
              ),
            ],
          ],
        ),
      );
    });
  }
}

class _FieldLabel extends StatelessWidget {
  final String label;
  final bool required;

  const _FieldLabel({required this.label, this.required = false});

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        text: label,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: _kTextDark,
        ),
        children: [
          if (required)
            const TextSpan(
              text: ' *',
              style: TextStyle(color: _kError, fontWeight: FontWeight.w700),
            ),
        ],
      ),
    );
  }
}
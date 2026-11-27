import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import 'package:quincy/Inspections/Tanning/Model/TanningAnswerModel.dart';
import 'package:quincy/Inspections/Tanning/Model/TanningChecklistModels.dart';
import 'package:quincy/Inspections/Tanning/Model/TanningInspectionModel.dart';
import 'package:quincy/Inspections/Tanning/Model/TanningPermitModel.dart';
import 'package:quincy/Inspections/Tanning/ViewModel/TanningInspectionFormViewModel.dart';
import 'package:quincy/Inspector/ViewModel/InspectorViewModel.dart';
import 'package:quincy/Login/ViewModel/LoginViewModel.dart';
import 'package:quincy/Utilities/signPad.dart';

// ---------------- Theme ----------------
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

/// Item header colour (teal, like the web form).
const _kItemHeader = Color(0xFF0097B2);

const _kPhotoSlots = TanningAnswerModel.photoSlots;

/// Tanning Facility / Device inspection (105 CMR 123.000) – 4 tabs:
/// Establishment → Inspection Form → Final Submit → Email (PDF).
///
/// All data and logic live in [TanningInspectionFormViewModel]; this widget
/// draws it and owns the text controllers.
class TanningDetailsScreen extends StatefulWidget {
  final TanningEntryMode mode;

  /// Permit to pre-fill from (new inspection).
  final TanningPermitModel? permit;
  final int? permitId;

  /// Schedule the inspection was opened from (sent as schedule_id).
  final int? scheduleId;

  /// Saved inspection to resume (incomplete inspection).
  final String? inspectionId;

  /// Tab to open after loading (0 = Establishment … 3 = Email / PDF).
  final int initialStep;

  const TanningDetailsScreen({
    super.key,
    required this.mode,
    this.permit,
    this.permitId,
    this.scheduleId,
    this.inspectionId,
    this.initialStep = 0,
  });

  @override
  State<TanningDetailsScreen> createState() => _TanningDetailsScreenState();
}

class _TanningDetailsScreenState extends State<TanningDetailsScreen> {
  static const _steps = [
    'Establishment',
    'Inspection Form',
    'Final Submit',
    'Email',
  ];

  late final TanningInspectionFormViewModel _vm;

  final _formKey = GlobalKey<FormState>();
  final ScrollController _stepScrollCtrl = ScrollController();
  final ImagePicker _picker = ImagePicker();

  int _currentStep = 0;
  bool _showErrors = false;
  bool _finalShowErrors = false;

  // ---- Establishment ----
  final _nameCtrl = TextEditingController();
  final _permitNumberCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _personInChargeCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _inspectionDateCtrl = TextEditingController();
  final _devicesCtrl = TextEditingController();

  /// Fields filled from the permit stay read-only.
  final Set<TextEditingController> _lockedCtrls = {};

  DateTime? _inspectionDate;
  int? _purposeId;

  // ---- Inspection Form ----
  final Map<int, TextEditingController> _commentCtrls = {};

  // ---- Email ----
  Future<Uint8List>? _reportFuture;

  List<TextEditingController> get _allCtrls => [
        _nameCtrl, _permitNumberCtrl, _addressCtrl, _personInChargeCtrl,
        _phoneCtrl, _inspectionDateCtrl, _devicesCtrl,
      ];

  @override
  void initState() {
    super.initState();
    _vm = TanningInspectionFormViewModel(
      mode: widget.mode,
      permit: widget.permit,
      permitId: widget.permitId,
      scheduleId: widget.scheduleId,
      inspectionId: widget.inspectionId,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _vm.dispose(); // writes pending answers / final data
    for (final c in [..._allCtrls, ..._commentCtrls.values]) {
      c.dispose();
    }
    _stepScrollCtrl.dispose();
    super.dispose();
  }

  T? _maybeProvider<T>() {
    try {
      return Provider.of<T>(context, listen: false);
    } on ProviderNotFoundException {
      return null;
    }
  }

  Future<void> _load() async {
    await _vm.load(
      login: _maybeProvider<LoginViewModel>(),
      inspectorVM: _maybeProvider<InspectorViewModel>(),
    );
    if (!mounted) return;

    final saved = _vm.saved;
    if (saved != null) {
      _applySaved(saved);
    } else if (_vm.permit != null) {
      _applyPermit(_vm.permit!);
    }
    if (_inspectionDate == null && _vm.isNew) {
      _inspectionDate = DateTime.now();
      _inspectionDateCtrl.text = _fmt(_inspectionDate!);
    }
    setState(() {});

    if (widget.initialStep > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _goToStep(widget.initialStep.clamp(0, _steps.length - 1));
      });
    }
  }

  void _setLocked(TextEditingController c, String? value) {
    final text = value?.trim() ?? '';
    c.text = text;
    if (text.isEmpty) {
      _lockedCtrls.remove(c);
    } else {
      _lockedCtrls.add(c);
    }
  }

  /// Permit Number, Address, Person in Charge and Phone are locked (grey on
  /// the web form). Name of Establishment and # Tanning Devices stay
  /// editable.
  void _applyPermit(TanningPermitModel p) {
    _nameCtrl.text = p.establishmentName ?? '';
    _setLocked(_permitNumberCtrl, p.permitNumber);
    _setLocked(_addressCtrl, p.fullAddress);
    _setLocked(_personInChargeCtrl, p.personInCharge);
    _setLocked(_phoneCtrl, p.personInChargePhone);
    final n = p.totalTanningDevices;
    _devicesCtrl.text = (n == null || n <= 0) ? '' : '$n';
  }

  void _applySaved(TanningInspectionModel s) {
    void permitField(TextEditingController c, String v) {
      if (s.permitId != null) {
        _setLocked(c, v);
      } else {
        c.text = v;
      }
    }

    _nameCtrl.text = s.establishmentName;
    permitField(_permitNumberCtrl, s.permitNumber);
    permitField(_addressCtrl, s.address);
    permitField(_personInChargeCtrl, s.personInCharge);
    permitField(_phoneCtrl, s.phone);
    _devicesCtrl.text = s.tanningDevices;
    _purposeId = s.purposeId;
    _inspectionDate = DateTime.tryParse(s.inspectionDate);
    if (_inspectionDate != null) _inspectionDateCtrl.text = _fmt(_inspectionDate!);
  }

  TanningEstablishmentFields _fields() => TanningEstablishmentFields(
        permitNumber: _permitNumberCtrl.text,
        establishmentName: _nameCtrl.text,
        address: _addressCtrl.text,
        personInCharge: _personInChargeCtrl.text,
        phone: _phoneCtrl.text,
        inspectionDate: _inspectionDate,
        tanningDevices: _devicesCtrl.text,
        purposeId: _purposeId,
      );

  // ---------------- Helpers ----------------

  String _fmt(DateTime d) => '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}-${d.year}';

  void _showSnack(String msg, {bool isError = false, bool success = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError ? _kError : (success ? _kSuccess : _kPrimary),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ));
  }

  ThemeData _pickerTheme(BuildContext ctx) => Theme.of(ctx).copyWith(
        colorScheme: Theme.of(ctx)
            .colorScheme
            .copyWith(primary: _kPrimary, onPrimary: Colors.white),
      );

  Future<DateTime?> _pickDate(DateTime? initial) async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    return showDatePicker(
      context: context,
      initialDate: initial ?? now,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 3),
      builder: (ctx, child) => Theme(data: _pickerTheme(ctx), child: child!),
    );
  }

  String? _required(String? v, String label) =>
      (v == null || v.trim().isEmpty) ? '$label is required' : null;

  String? _wholeNumber(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty || int.tryParse(t) != null) return null;
    return 'Enter a whole number';
  }

  // ---------------- Step navigation ----------------

  bool _validateEstablishment() {
    setState(() => _showErrors = true);
    final formOk = _formKey.currentState?.validate() ?? false;
    final ok = formOk &&
        _inspectionDate != null &&
        _vm.realInspectorId != null &&
        _purposeId != null;
    if (!ok) {
      _showSnack('Please fill the required fields to continue.', isError: true);
    }
    return ok;
  }

  Future<void> _goToStep(int target) async {
    if (target == _currentStep || _vm.isSaving || _vm.isSubmitting) return;

    if (target > _currentStep && _currentStep == 0 && !_validateEstablishment()) {
      return;
    }
    FocusScope.of(context).unfocus();

    if (_currentStep == 0) {
      final ok = await _vm.saveEstablishment(_fields(), nextStep: target);
      if (!mounted) return;
      if (!ok) {
        _showSnack('Could not save the establishment details.', isError: true);
        return;
      }
    } else {
      await _vm.flushAnswers();
      await _vm.reachStep(target);
      if (!mounted) return;
    }

    if (target == 3) _reportFuture = _vm.buildReport(_fields());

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

  Future<bool> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Leave inspection?'),
        content: Text(
          _vm.inspectionId != null
              ? 'Saved details and checklist answers stay in Incomplete '
                  'inspections. Unsaved changes on the Establishment tab '
                  'will be lost.'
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

  // ---------------- Build ----------------

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop || _vm.isSubmitting) return;
          if (!await _confirmLeave() || !mounted) return;
          await _vm.flushAnswers();
          if (mounted) Navigator.pop(context);
        },
        child: Scaffold(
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
    final number = _permitNumberCtrl.text.trim();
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
          const Text('Tanning Inspection',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 2),
          Text(
            id != null
                ? '${_vm.isNew ? 'New' : 'Incomplete'} • $id'
                : (number.isNotEmpty
                    ? 'New inspection • $number'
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
                            color: isActive
                                ? Colors.white
                                : (isDone ? _kPrimaryLight : Colors.white),
                          ),
                          child: isDone
                              ? const Icon(Icons.check,
                                  size: 16, color: Colors.white)
                              : Text(
                                  '${i + 1}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color:
                                        isActive ? _kPrimary : _kPrimaryLight,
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
        return _buildInspectionFormStep();
      case 2:
        return _buildFinalSubmitStep();
      default:
        return _buildEmailStep();
    }
  }

  // =====================================================================
  // Step 1: Establishment
  // =====================================================================

  Widget _text(
    String label,
    TextEditingController c, {
    bool required = false,
    bool number = false,
    String? hint,
  }) =>
      _field(
        label: label,
        controller: c,
        required: required,
        readOnly: _lockedCtrls.contains(c),
        hint: hint,
        keyboardType: number ? TextInputType.number : null,
        validator: (v) {
          if (required) {
            final r = _required(v, label);
            if (r != null) return r;
          }
          return number ? _wholeNumber(v) : null;
        },
      );

  Widget _buildEstablishmentStep() {
    return Form(
      key: _formKey,
      autovalidateMode: _showErrors
          ? AutovalidateMode.onUserInteraction
          : AutovalidateMode.disabled,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          _SectionCard(
            title: 'Establishment',
            icon: Icons.storefront_outlined,
            subtitle: _lockedCtrls.isNotEmpty
                ? 'Pre-filled from the permit record'
                : 'Enter the establishment details',
            children: [
              _ResponsiveRow(flex: const [2, 1], children: [
                _text('Name of Establishment', _nameCtrl, required: true),
                _text('Permit Number', _permitNumberCtrl, required: true),
              ]),
              _ResponsiveRow(flex: const [1], children: [
                _text('Address', _addressCtrl),
              ]),
              _ResponsiveRow(flex: const [1, 1], children: [
                _text('Person in Charge', _personInChargeCtrl),
                _text('Phone', _phoneCtrl),
              ]),
            ],
          ),
          const SizedBox(height: 16),
          _SectionCard(
            title: 'Inspection',
            icon: Icons.event_note_outlined,
            children: [
              _ResponsiveRow(flex: const [1, 1], children: [
                _field(
                  label: 'Date of Inspection',
                  controller: _inspectionDateCtrl,
                  required: true,
                  hint: 'MM-DD-YYYY',
                  prefixIcon: Icons.calendar_month_outlined,
                  onTap: () async {
                    final d = await _pickDate(_inspectionDate);
                    if (d == null) return;
                    setState(() {
                      _inspectionDate = d;
                      _inspectionDateCtrl.text = _fmt(d);
                    });
                  },
                  validator: (v) => _required(v, 'Date of Inspection'),
                ),
                _text('# Tanning Devices', _devicesCtrl, number: true),
              ]),
              _ResponsiveRow(flex: const [1, 1], children: [
                _inspectorField(),
                _purposeField(),
              ]),
            ],
          ),
        ],
      ),
    );
  }

  /// "Inspection Type" → inspection_purpose_id.
  Widget _purposeField() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _FieldLabel(label: 'Inspection Type', required: true),
          const SizedBox(height: 6),
          DropdownButtonFormField<int>(
            key: ValueKey('purpose_${_purposeId ?? 'none'}'),
            value: _purposeId,
            isExpanded: true,
            onTap: () => FocusScope.of(context).unfocus(),
            icon: const Icon(Icons.keyboard_arrow_down, color: _kPrimary),
            validator: (v) => v == null ? 'Inspection Type is required' : null,
            autovalidateMode: _showErrors
                ? AutovalidateMode.always
                : AutovalidateMode.disabled,
            decoration: _inputDecoration(
              hint: 'Select inspection type',
              prefixIcon: Icons.fact_check_outlined,
            ),
            items: TanningPurpose.all
                .map((p) => DropdownMenuItem<int>(
                      value: p.id,
                      child: Text(p.label, style: const TextStyle(fontSize: 14)),
                    ))
                .toList(),
            onChanged: (v) {
              FocusScope.of(context).unfocus();
              setState(() => _purposeId = v);
            },
          ),
        ],
      );

  Widget _inspectorField() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _FieldLabel(label: 'Inspector', required: true),
          const SizedBox(height: 6),
          _inspectorSelect(),
        ],
      );

  Widget _inspectorSelect() {
    final list = _vm.inspectors;
    final value = list.any((i) => i.id == _vm.selectedInspectorId)
        ? _vm.selectedInspectorId
        : null;
    return DropdownButtonFormField<int>(
      key: ValueKey('inspector_${value ?? 'none'}'),
      value: value,
      isExpanded: true,
      onTap: () => FocusScope.of(context).unfocus(),
      icon: const Icon(Icons.keyboard_arrow_down, color: _kPrimary),
      validator: (v) {
        if (v == null) return 'Inspector is required';
        if (v <= 0) return 'Please select the inspector again';
        return null;
      },
      autovalidateMode: (_showErrors || _finalShowErrors)
          ? AutovalidateMode.always
          : AutovalidateMode.disabled,
      decoration: _inputDecoration(
        hint: list.isEmpty
            ? 'No inspectors – sync on the Dashboard'
            : 'Select inspector',
        prefixIcon: Icons.badge_outlined,
      ),
      items: list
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

  Widget _field({
    required String label,
    required TextEditingController controller,
    bool required = false,
    bool readOnly = false,
    String? hint,
    IconData? prefixIcon,
    VoidCallback? onTap,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    final isPicker = onTap != null;
    final locked = readOnly && !isPicker;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FieldLabel(label: label, required: required),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          readOnly: readOnly || isPicker,
          onTap: onTap,
          keyboardType: keyboardType,
          validator: validator,
          style: TextStyle(
            fontSize: 14,
            color: locked ? _kTextMuted : _kTextDark,
            fontWeight: FontWeight.w500,
          ),
          decoration: _inputDecoration(
            hint: hint,
            locked: locked,
            prefixIcon: prefixIcon,
            suffixIcon: isPicker ? Icons.arrow_drop_down : null,
          ),
        ),
      ],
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

  // =====================================================================
  // Step 2: Inspection Form (one flat list of items)
  // =====================================================================

  TextEditingController _commentFor(TanningItemModel item) {
    return _commentCtrls.putIfAbsent(item.id, () {
      final c = TextEditingController(text: _vm.answer(item.id)?.comment ?? '');
      c.addListener(() => _vm.setComment(item.id, c.text));
      return c;
    });
  }

  Widget _buildInspectionFormStep() {
    final items = _vm.items;
    if (items.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _SectionCard(
            title: 'Inspection items not available',
            icon: Icons.cloud_download_outlined,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'Questions have not been downloaded yet.\n'
                  'Connect to the internet and tap Download.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _kTextMuted, fontSize: 14),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final ok = await _vm.downloadChecklist();
                    if (!ok && mounted) {
                      _showSnack('Could not download the questions.',
                          isError: true);
                    }
                  },
                  icon: const Icon(Icons.download),
                  label: const Text('Download'),
                ),
              ),
            ],
          ),
        ],
      );
    }

    final total = _vm.totalQuestions;
    final done = _vm.answeredQuestions;

    return Column(
      children: [
        // ---- Progress + "Rest ✓" ----
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: total == 0 ? 0 : done / total,
                    minHeight: 6,
                    backgroundColor: const Color(0xFFE8F1FC),
                    color: done == total ? _kSuccess : _kPrimaryLight,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text('$done / $total answered',
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _kPrimary)),
              const SizedBox(width: 4),
              TextButton.icon(
                onPressed: done == total
                    ? null
                    : () {
                        final n = _vm.markRemainingYes();
                        if (n > 0) _showSnack('$n item(s) marked ✓');
                      },
                icon: const Icon(Icons.done_all, size: 18),
                label: const Text('Rest ✓'),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: Color(0xFFE3EAF3)),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) => _buildItemCard(items[i]),
          ),
        ),
      ],
    );
  }

  /// Teal header with the item text, then ✓ / ✗, comments and 4 photos
  /// (like the web form).
  Widget _buildItemCard(TanningItemModel item) {
    final a = _vm.answer(item.id);
    final isCross = a?.status == TanningAnswerModel.no;

    return Container(
      key: ValueKey('tan_item_${item.id}'),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: isCross ? _kError.withOpacity(0.5) : const Color(0xFFE3EAF3)),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 6,
              offset: const Offset(0, 2)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: _kItemHeader,
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Text(
              item.displayName,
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
            child: LayoutBuilder(builder: (context, c) {
              final wide = c.maxWidth >= 620;
              final buttons = _buildResultButtons(item, a);
              final comment = TextField(
                key: ValueKey('tan_comment_${item.id}'),
                controller: _commentFor(item),
                minLines: 2,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                style: const TextStyle(fontSize: 14, color: _kTextDark),
                decoration: _inputDecoration(
                    hint: isCross ? 'Describe the violation…' : 'Comments..'),
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        buttons,
                        const SizedBox(width: 16),
                        Expanded(child: comment),
                      ],
                    )
                  else ...[
                    buttons,
                    const SizedBox(height: 12),
                    comment,
                  ],
                  const SizedBox(height: 12),
                  _buildPhotoSlots(item),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildResultButtons(TanningItemModel item, TanningAnswerDraft? a) {
    Widget button(String code, IconData icon, Color color, String tooltip) {
      final selected = a?.status == code;
      return Tooltip(
        message: tooltip,
        child: SizedBox(
          width: 52,
          height: 40,
          child: Material(
            color: selected ? color : Colors.white,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _vm.toggleStatus(item.id, code),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: selected ? color : const Color(0xFFD5DCE5)),
                ),
                child: Icon(icon,
                    size: 22, color: selected ? Colors.white : _kTextDark),
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        button(TanningAnswerModel.yes, Icons.check, _kSuccess, 'Yes'),
        const SizedBox(width: 8),
        button(TanningAnswerModel.no, Icons.close, _kError, 'No'),
      ],
    );
  }

  // ---------------- Photos ----------------

  Future<void> _pickPhoto(
      TanningItemModel item, int slot, ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        imageQuality: 60,
        maxWidth: 1280,
        maxHeight: 1280,
      );
      if (file == null) return;
      final error = await _vm.addPhoto(
        itemId: item.id,
        slot: slot,
        sourcePath: file.path,
      );
      if (error != null && mounted) _showSnack(error, isError: true);
    } catch (e) {
      debugPrint('❌ Pick tanning photo error: $e');
      if (mounted) _showSnack('Could not add the photo.', isError: true);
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

  Widget _buildPhotoSlots(TanningItemModel item) {
    final photos = _vm.answer(item.id)?.photos;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: List.generate(_kPhotoSlots, (slot) {
        final path = _vm.fileOf(photos?[slot]);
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
                    cacheWidth: 228,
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
                  onTap: () => _vm.removePhoto(item.id, slot),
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
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _photoButton(Icons.photo_camera_outlined, 'Camera',
                  () => _pickPhoto(item, slot, ImageSource.camera)),
              const Divider(height: 1, color: Color(0xFFE1E9F3)),
              _photoButton(Icons.photo_library_outlined, 'Gallery',
                  () => _pickPhoto(item, slot, ImageSource.gallery)),
            ],
          ),
        );
      }),
    );
  }

  Widget _photoButton(IconData icon, String tooltip, VoidCallback onTap) =>
      Expanded(
        child: Tooltip(
          message: tooltip,
          child: InkWell(
            onTap: onTap,
            child: Center(child: Icon(icon, size: 20, color: _kPrimary)),
          ),
        ),
      );

  // =====================================================================
  // Step 3: Final Submit
  // =====================================================================

  Future<void> _onSubmit() async {
    FocusScope.of(context).unfocus();
    final missing = _vm.missingFinalFields();
    if (missing.isNotEmpty) {
      setState(() => _finalShowErrors = true);
      _showSnack('Please fill: ${missing.join(', ')}.', isError: true);
      return;
    }
    final result = await _vm.submit();
    if (!mounted) return;
    if (!result.success) {
      _showSnack(result.message, isError: true);
      return;
    }
    _showSnack(result.message, success: true);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Widget _card({required List<Widget> children}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE3EAF3)),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 8,
                offset: const Offset(0, 2)),
          ],
        ),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: children),
      );

  /// Grey date box like the web form; [onClear] shows a clear button.
  Widget _dateBox({
    required DateTime? value,
    required ValueChanged<DateTime> onPicked,
    VoidCallback? onClear,
    DateTime? initial,
    bool hasError = false,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () async {
          final d = await _pickDate(value ?? initial);
          if (d != null) onPicked(d);
        },
        child: Container(
          height: 40,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: hasError ? _kError : _kBorder),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.06),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: double.infinity,
                decoration: const BoxDecoration(
                  color: Color(0xFFE9ECEF),
                  borderRadius:
                      BorderRadius.horizontal(left: Radius.circular(6)),
                  border: Border(right: BorderSide(color: _kBorder)),
                ),
                child: const Icon(Icons.calendar_month,
                    size: 18, color: _kTextMuted),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  value == null ? 'Select Date' : _fmt(value),
                  style: TextStyle(
                    fontSize: 14,
                    color:
                        value == null ? const Color(0xFFA0AABB) : _kTextDark,
                  ),
                ),
              ),
              if (value != null && onClear != null)
                IconButton(
                  tooltip: 'Clear',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close, size: 18, color: _kTextMuted),
                  onPressed: onClear,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _signatureCard({
    required String title,
    required String key,
    required String? file,
    required bool personInCharge,
    bool missing = false,
    bool optional = false,
  }) =>
      _card(children: [
        Text.rich(TextSpan(
          text: title,
          style: const TextStyle(
              fontSize: 15, fontWeight: FontWeight.w700, color: _kTextDark),
          children: [
            if (!optional)
              const TextSpan(
                  text: ' *',
                  style: TextStyle(color: _kError, fontWeight: FontWeight.w700)),
          ],
        )),
        const SizedBox(height: 14),
        _DashedBorder(
          color: missing ? _kError : _kTextDark,
          child: SignaturePad(
            key: ValueKey(key),
            imagePath: file,
            onSigned: (png) async {
              final err =
                  await _vm.setSignature(png, personInCharge: personInCharge);
              if (err != null && mounted) _showSnack(err, isError: true);
            },
            onCleared: () => _vm.clearSignature(personInCharge: personInCharge),
          ),
        ),
        if (missing)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('Signature is required',
                style: TextStyle(color: _kError, fontSize: 12)),
          ),
      ]);

  Widget _buildFinalSubmitStep() {
    final dateMissing = _finalShowErrors && _vm.signDate == null;
    final inspectorMissing =
        _finalShowErrors && _vm.inspectorSignatureFile == null;

    final reinspection = _card(children: [
      const Text('Reinspection date (if required):',
          style: TextStyle(
              fontSize: 15, fontWeight: FontWeight.w700, color: _kTextDark)),
      const SizedBox(height: 14),
      _dateBox(
        value: _vm.reinspectionDate,
        initial: _inspectionDate,
        onPicked: _vm.setReinspectionDate,
        onClear: () => _vm.setReinspectionDate(null),
      ),
    ]);

    final date = _card(children: [
      const Text.rich(TextSpan(
        text: 'Date',
        style: TextStyle(
            fontSize: 15, fontWeight: FontWeight.w700, color: _kTextDark),
        children: [
          TextSpan(
              text: ' *',
              style: TextStyle(color: _kError, fontWeight: FontWeight.w700)),
        ],
      )),
      const SizedBox(height: 14),
      _dateBox(
        value: _vm.signDate,
        initial: _inspectionDate,
        onPicked: _vm.setSignDate,
        hasError: dateMissing,
      ),
      if (dateMissing)
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text('Date is required',
              style: TextStyle(color: _kError, fontSize: 12)),
        ),
    ]);

    final inspectorSign = _signatureCard(
      title: 'Inspector',
      key: 'tanning_sig_inspector',
      file: _vm.inspectorSignatureFile,
      personInCharge: false,
      missing: inspectorMissing,
    );
    final picSign = _signatureCard(
      title: 'Person in charge',
      key: 'tanning_sig_pic',
      file: _vm.personInChargeSignatureFile,
      personInCharge: true,
      optional: true,
    );

    return LayoutBuilder(builder: (context, c) {
      // Tablet: like the web form (dates left, two signature pads right).
      if (c.maxWidth >= 900) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: reinspection),
                const SizedBox(width: 16),
                const Expanded(flex: 2, child: SizedBox.shrink()),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: date),
                const SizedBox(width: 16),
                Expanded(child: inspectorSign),
                const SizedBox(width: 16),
                Expanded(child: picSign),
              ],
            ),
          ],
        );
      }
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          reinspection,
          const SizedBox(height: 16),
          date,
          const SizedBox(height: 16),
          inspectorSign,
          const SizedBox(height: 16),
          picSign,
        ],
      );
    });
  }

  // =====================================================================
  // Step 4: Email (report PDF)
  // =====================================================================

  String _reportFileName() {
    final name = (_nameCtrl.text.trim().isNotEmpty
            ? _nameCtrl.text
            : _addressCtrl.text)
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return '${name.isEmpty ? 'Tanning_Inspection' : name}.pdf';
  }

  Future<void> _emailReport() async {
    try {
      final bytes = await (_reportFuture ??= _vm.buildReport(_fields()));
      await Printing.sharePdf(
        bytes: bytes,
        filename: _reportFileName(),
        subject: 'Tanning Facility/Device Inspection Report - '
            '${_nameCtrl.text.trim()}',
      );
    } catch (e) {
      debugPrint('❌ Share tanning report error: $e');
      if (mounted) _showSnack('Could not open the PDF.', isError: true);
    }
  }

  Widget _buildEmailStep() {
    final future = _reportFuture ??= _vm.buildReport(_fields());
    return Container(
      color: const Color(0xFFE9ECF1),
      child: PdfPreview(
        build: (_) => future,
        pdfFileName: _reportFileName(),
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

  // =====================================================================
  // Bottom bar
  // =====================================================================

  Widget _buildBottomBar() {
    final isFirst = _currentStep == 0;
    final isLast = _currentStep == _steps.length - 1;
    final busy = _vm.isSubmitting || _vm.isSaving;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 10,
              offset: const Offset(0, -2)),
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
                          : (_currentStep == 2
                              ? _onSubmit
                              : () => _goToStep(_currentStep + 1))),
                  icon: _vm.isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : Icon(isLast
                          ? Icons.email_outlined
                          : (_currentStep == 2
                              ? Icons.check_circle_outline
                              : Icons.arrow_forward)),
                  label: Text(_vm.isSubmitting
                      ? 'Submitting...'
                      : (isLast
                          ? 'Email PDF'
                          : (_currentStep == 2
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

// =====================================================================
// Reusable widgets
// =====================================================================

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
              offset: const Offset(0, 2)),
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
                              color: _kTextDark)),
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

/// Places fields side-by-side on tablets, stacked on phones.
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
                  padding: const EdgeInsets.only(bottom: 14), child: c))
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
                  flex: i < flex.length ? flex[i] : 1, child: children[i]),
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
            fontSize: 13, fontWeight: FontWeight.w600, color: _kTextDark),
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

/// Dashed rectangle around [child] (the signature box).
class _DashedBorder extends StatelessWidget {
  final Widget child;
  final Color color;

  const _DashedBorder({required this.child, this.color = _kTextDark});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: _DashedRectPainter(color),
      child: Padding(padding: const EdgeInsets.all(1.5), child: child),
    );
  }
}

class _DashedRectPainter extends CustomPainter {
  final Color color;
  _DashedRectPainter(this.color);

  static const double _dash = 3;
  static const double _gap = 2.5;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    void line(Offset a, Offset b) {
      final length = (b - a).distance;
      final dir = (b - a) / length;
      for (double d = 0; d < length; d += _dash + _gap) {
        final end = (d + _dash).clamp(0.0, length);
        canvas.drawLine(a + dir * d, a + dir * end, paint);
      }
    }

    final w = size.width - 0.5, h = size.height - 0.5;
    line(const Offset(0.5, 0.5), Offset(w, 0.5));
    line(Offset(w, 0.5), Offset(w, h));
    line(Offset(w, h), Offset(0.5, h));
    line(Offset(0.5, h), const Offset(0.5, 0.5));
  }

  @override
  bool shouldRepaint(_DashedRectPainter old) => old.color != color;
}
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import 'package:quincy/Inspections/IceRink/Model/IceRinkAnswerModel.dart';
import 'package:quincy/Inspections/IceRink/Model/IceRinkChecklistModels.dart';
import 'package:quincy/Inspections/IceRink/Model/IceRinkInspectionModel.dart';
import 'package:quincy/Inspections/IceRink/Model/IceRinkPermitModel.dart';
import 'package:quincy/Inspections/IceRink/ViewModel/IceRinkInspectionFormViewModel.dart';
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

const _kPhotoSlots = IceRinkAnswerModel.photoSlots;

const _kStepEstablishment = IceRinkInspectionFormViewModel.stepEstablishment;
const _kStepAirTest = IceRinkInspectionFormViewModel.stepAirTest;
const _kStepInspection = IceRinkInspectionFormViewModel.stepInspection;
const _kStepFinal = IceRinkInspectionFormViewModel.stepFinal;
const _kStepEmail = IceRinkInspectionFormViewModel.stepEmail;

/// Ice Rink air quality inspection (105 CMR 675.000) – 5 tabs:
/// Establishment → Air Test → Inspection → Final Submit → Email (PDF).
///
/// All data and logic live in [IceRinkInspectionFormViewModel]; this widget
/// draws it and owns the text controllers.
class IceRinkDetailsScreen extends StatefulWidget {
  final IceRinkEntryMode mode;

  /// Permit to pre-fill from (new inspection).
  final IceRinkPermitModel? permit;
  final int? permitId;

  /// Saved inspection to resume (incomplete inspection).
  final String? inspectionId;

  /// Tab to open after loading (0 = Establishment … 4 = Email / PDF).
  final int initialStep;

  const IceRinkDetailsScreen({
    super.key,
    required this.mode,
    this.permit,
    this.permitId,
    this.inspectionId,
    this.initialStep = 0,
  });

  @override
  State<IceRinkDetailsScreen> createState() => _IceRinkDetailsScreenState();
}

class _IceRinkDetailsScreenState extends State<IceRinkDetailsScreen> {
  static const _steps = [
    'Establishment',
    'Air Test',
    'Inspection',
    'Final Submit',
    'Email',
  ];

  late final IceRinkInspectionFormViewModel _vm;

  final _formKey = GlobalKey<FormState>();
  final ScrollController _stepScrollCtrl = ScrollController();
  final ImagePicker _picker = ImagePicker();

  int _currentStep = _kStepEstablishment;
  bool _showErrors = false;
  bool _finalShowErrors = false;

  // ---- Establishment ----
  final _inspectionDateCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _streetCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _stateCtrl = TextEditingController();
  final _permitNumberCtrl = TextEditingController();
  final _zipCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _faxCtrl = TextEditingController();
  final _priorCtrl = TextEditingController();
  final _perDayCtrl = TextEditingController();
  final _supplyCapacityCtrl = TextEditingController();
  final _exhaustCapacityCtrl = TextEditingController();
  final _squareFeetCtrl = TextEditingController();
  final _ceilingCtrl = TextEditingController();

  /// Mon … Sun: checkbox + number.
  final Map<String, bool> _dayChecked = {
    for (final d in IceRinkWeekday.all) d.key: false,
  };
  final Map<String, TextEditingController> _dayCtrls = {
    for (final d in IceRinkWeekday.all) d.key: TextEditingController(),
  };
  String? _supply;
  String? _exhaust;

  /// Fields filled from the permit stay read-only (only Permit Number).
  final Set<TextEditingController> _lockedCtrls = {};

  DateTime? _inspectionDate;

  // ---- Air Test (key "outSide20min.carbonMonoxide" …) ----
  final Map<String, TextEditingController> _airCtrls = {};

  // ---- Inspection ----
  final Map<int, TextEditingController> _commentCtrls = {};
  final Map<int, TextEditingController> _answerCtrls = {};

  // ---- Final Submit ----
  final _finalCommentCtrl = TextEditingController();
  final _picNameCtrl = TextEditingController();

  // ---- Email ----
  Future<Uint8List>? _reportFuture;

  List<TextEditingController> get _allCtrls => [
        _inspectionDateCtrl, _nameCtrl, _streetCtrl, _cityCtrl, _stateCtrl,
        _permitNumberCtrl, _zipCtrl, _contactCtrl, _phoneCtrl, _faxCtrl,
        _priorCtrl, _perDayCtrl, _supplyCapacityCtrl, _exhaustCapacityCtrl,
        _squareFeetCtrl, _ceilingCtrl, _finalCommentCtrl, _picNameCtrl,
        ..._dayCtrls.values,
      ];

  @override
  void initState() {
    super.initState();
    _vm = IceRinkInspectionFormViewModel(
      mode: widget.mode,
      permit: widget.permit,
      permitId: widget.permitId,
      inspectionId: widget.inspectionId,
    );
    _finalCommentCtrl.addListener(
        () => _vm.setFinalComment(_finalCommentCtrl.text));
    _picNameCtrl.addListener(
        () => _vm.setPersonInChargeName(_picNameCtrl.text));
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _vm.dispose(); // writes pending answers / air test / final data
    for (final c in [
      ..._allCtrls,
      ..._airCtrls.values,
      ..._commentCtrls.values,
      ..._answerCtrls.values,
    ]) {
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
    _finalCommentCtrl.text = _vm.finalComment;
    _picNameCtrl.text = _vm.personInChargeName;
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

  /// Pre-fill from the permit. Only Permit Number is locked (grey on the
  /// web form); the other fields stay editable.
  void _applyPermit(IceRinkPermitModel p) {
    _setLocked(_permitNumberCtrl, p.permitNumber);
    _nameCtrl.text = p.nameOfRink ?? '';
    _streetCtrl.text = p.street ?? '';
    _cityCtrl.text = p.city ?? '';
    _stateCtrl.text = p.state ?? '';
    _zipCtrl.text = p.zip ?? '';
    _contactCtrl.text = p.contact ?? '';
    _phoneCtrl.text = p.phone ?? '';
  }

  void _applySaved(IceRinkInspectionModel s) {
    if (s.permitId != null) {
      _setLocked(_permitNumberCtrl, s.permitNumber);
    } else {
      _permitNumberCtrl.text = s.permitNumber;
    }
    _nameCtrl.text = s.nameOfRink;
    _streetCtrl.text = s.street;
    _cityCtrl.text = s.city;
    _stateCtrl.text = s.state;
    _zipCtrl.text = s.zip;
    _contactCtrl.text = s.contact;
    _phoneCtrl.text = s.telephoneNumber;
    _faxCtrl.text = s.faxNumber;
    _priorCtrl.text = s.resurfacingPrior;
    _perDayCtrl.text = s.resurfacingPerDay;
    for (final d in IceRinkWeekday.all) {
      _dayChecked[d.key] = s.weekdays.containsKey(d.key);
      _dayCtrls[d.key]!.text = s.weekdays[d.key] ?? '';
    }
    _supply = IceRinkVentilation.options.contains(s.supply) ? s.supply : null;
    _exhaust =
        IceRinkVentilation.options.contains(s.exhaust) ? s.exhaust : null;
    _supplyCapacityCtrl.text = s.supplyCapacity;
    _exhaustCapacityCtrl.text = s.exhaustCapacity;
    _squareFeetCtrl.text = s.squareFeet;
    _ceilingCtrl.text = s.ceilingHeight;
    _inspectionDate = DateTime.tryParse(s.inspectionDate);
    if (_inspectionDate != null) {
      _inspectionDateCtrl.text = _fmt(_inspectionDate!);
    }
  }

  IceRinkEstablishmentFields _fields() => IceRinkEstablishmentFields(
        inspectionDate: _inspectionDate,
        permitNumber: _permitNumberCtrl.text,
        nameOfRink: _nameCtrl.text,
        street: _streetCtrl.text,
        city: _cityCtrl.text,
        state: _stateCtrl.text,
        zip: _zipCtrl.text,
        contact: _contactCtrl.text,
        telephoneNumber: _phoneCtrl.text,
        faxNumber: _faxCtrl.text,
        resurfacingPrior: _priorCtrl.text,
        resurfacingPerDay: _perDayCtrl.text,
        weekdays: {
          for (final d in IceRinkWeekday.all)
            if (_dayChecked[d.key] == true) d.key: _dayCtrls[d.key]!.text,
        },
        supply: _supply ?? '',
        supplyCapacity: _supplyCapacityCtrl.text,
        exhaust: _exhaust ?? '',
        exhaustCapacity: _exhaustCapacityCtrl.text,
        squareFeet: _squareFeetCtrl.text,
        ceilingHeight: _ceilingCtrl.text,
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

  /// "12:57 PM" for an HH:mm value.
  String _fmtTime(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length < 2) return hhmm;
    final t = TimeOfDay(
        hour: int.tryParse(parts[0]) ?? 0, minute: int.tryParse(parts[1]) ?? 0);
    return MaterialLocalizations.of(context).formatTimeOfDay(t);
  }

  Future<TimeOfDay?> _pickTime(String current) async {
    FocusScope.of(context).unfocus();
    final parts = current.split(':');
    final initial = parts.length >= 2
        ? TimeOfDay(
            hour: int.tryParse(parts[0]) ?? 0,
            minute: int.tryParse(parts[1]) ?? 0)
        : TimeOfDay.now();
    return showTimePicker(
      context: context,
      initialTime: initial,
      builder: (ctx, child) => Theme(data: _pickerTheme(ctx), child: child!),
    );
  }

  String? _required(String? v, String label) =>
      (v == null || v.trim().isEmpty) ? '$label is required' : null;

  // ---------------- Step navigation ----------------

  bool _validateEstablishment() {
    setState(() => _showErrors = true);
    final formOk = _formKey.currentState?.validate() ?? false;
    final ok =
        formOk && _inspectionDate != null && _vm.realInspectorId != null;
    if (!ok) {
      _showSnack('Please fill the required fields to continue.', isError: true);
    }
    return ok;
  }

  Future<void> _goToStep(int target) async {
    if (target == _currentStep || _vm.isSaving || _vm.isSubmitting) return;

    if (target > _currentStep &&
        _currentStep == _kStepEstablishment &&
        !_validateEstablishment()) {
      return;
    }
    // Other tabs need the inspection saved first.
    if (_currentStep != _kStepEstablishment && _vm.inspectionId == null) {
      return;
    }
    FocusScope.of(context).unfocus();

    if (_currentStep == _kStepEstablishment) {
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

    if (target == _kStepEmail) _reportFuture = _vm.buildReport(_fields());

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
          const Text('Ice Rink Inspection',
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
      case _kStepEstablishment:
        return _buildEstablishmentStep();
      case _kStepAirTest:
        return _buildAirTestStep();
      case _kStepInspection:
        return _buildInspectionFormStep();
      case _kStepFinal:
        return _buildFinalSubmitStep();
      default:
        return _buildEmailStep();
    }
  }

  // =====================================================================
  // Step 1: Establishment
  // =====================================================================

  /// Numbers only: digits with at most one decimal point ("12", "12.5").
  /// Letters, spaces, "-" and a second "." are blocked while typing.
  static final _numberFormatter =
      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'));

  Widget _text(
    String label,
    TextEditingController c, {
    bool required = false,
    bool number = false,
    bool phone = false,
    bool numbersOnly = false,
    String? hint,
  }) =>
      _field(
        label: label,
        controller: c,
        required: required,
        readOnly: _lockedCtrls.contains(c),
        hint: hint ?? label,
        keyboardType: (number || numbersOnly)
            ? const TextInputType.numberWithOptions(decimal: true)
            : (phone ? TextInputType.phone : null),
        inputFormatters: numbersOnly ? [_numberFormatter] : null,
        validator: required ? (v) => _required(v, label) : null,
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
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _FieldLabel(
                        label: 'Inspection Conducted By', required: true),
                    const SizedBox(height: 6),
                    _inspectorSelect(),
                  ],
                ),
              ]),
            ],
          ),
          const SizedBox(height: 16),
          _SectionCard(
            title: 'Rink',
            icon: Icons.ice_skating_outlined,
            subtitle: _lockedCtrls.isNotEmpty
                ? 'Pre-filled from the permit record'
                : 'Enter the rink details',
            children: [
              _ResponsiveRow(flex: const [2, 2, 2, 1, 2], children: [
                _text('Name Of Rink', _nameCtrl, required: true),
                _text('Street', _streetCtrl),
                _text('City', _cityCtrl),
                _text('State', _stateCtrl),
                _text('Permit Number', _permitNumberCtrl),
              ]),
              _ResponsiveRow(flex: const [1, 1, 1, 1], children: [
                _text('Zip', _zipCtrl, number: true),
                _text('Contact', _contactCtrl),
                _text('Telephone Number', _phoneCtrl, phone: true),
                _text('Fax Number', _faxCtrl, phone: true),
              ]),
            ],
          ),
          const SizedBox(height: 16),
          _SectionCard(
            title: 'Resurfacer Schedule',
            icon: Icons.schedule_outlined,
            children: [
              _ResponsiveRow(flex: const [1, 1], children: [
                _text('Number of resurfacing prior to inspection, that day?',
                    _priorCtrl,
                    number: true, hint: '0'),
                _text('Number of resurfacing per day:', _perDayCtrl,
                    number: true, hint: '0'),
              ]),
              _weekdays(),
              const SizedBox(height: 14),
            ],
          ),
          const SizedBox(height: 16),
          _SectionCard(
            title: 'Type of Ventilation',
            icon: Icons.air_outlined,
            children: [
              _ResponsiveRow(flex: const [1, 1], children: [
                _ventilation('Supply', _supply,
                    (v) => setState(() => _supply = v), _supplyCapacityCtrl),
                _ventilation('Exhaust', _exhaust,
                    (v) => setState(() => _exhaust = v), _exhaustCapacityCtrl),
              ]),
            ],
          ),
          const SizedBox(height: 16),
          _SectionCard(
            title: 'Size Of Rink',
            icon: Icons.square_foot_outlined,
            children: [
              _ResponsiveRow(flex: const [1, 1], children: [
                _text('Square feet', _squareFeetCtrl, number: true),
                _text('Ceiling height', _ceilingCtrl, numbersOnly: true),
              ]),
            ],
          ),
        ],
      ),
    );
  }

  /// Mon … Sun: tick the day, then type the number of resurfacings.
  Widget _weekdays() {
    Widget day(IceRinkWeekday d) {
      final checked = _dayChecked[d.key] == true;
      return SizedBox(
        width: 260,
        child: Row(
          children: [
            Checkbox(
              value: checked,
              activeColor: _kPrimary,
              visualDensity: VisualDensity.compact,
              onChanged: (v) => setState(() {
                _dayChecked[d.key] = v == true;
                if (v != true) _dayCtrls[d.key]!.clear();
              }),
            ),
            Expanded(
              child: TextField(
                controller: _dayCtrls[d.key],
                enabled: checked,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: const TextStyle(fontSize: 14, color: _kTextDark),
                decoration: _inputDecoration(hint: d.label, locked: !checked)
                    .copyWith(suffixIcon: const SizedBox.shrink()),
              ),
            ),
          ],
        ),
      );
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        children: [for (final d in IceRinkWeekday.all) day(d)],
      ),
    );
  }

  /// Supply / Exhaust dropdown + Capacity (CFM).
  Widget _ventilation(String label, String? value,
      ValueChanged<String?> onChanged, TextEditingController capacity) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FieldLabel(label: label),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          key: ValueKey('vent_${label}_${value ?? 'none'}'),
          value: value,
          isExpanded: true,
          onTap: () => FocusScope.of(context).unfocus(),
          icon: const Icon(Icons.keyboard_arrow_down, color: _kPrimary),
          decoration: _inputDecoration(hint: '---Select---'),
          items: [
            const DropdownMenuItem<String>(
              value: null,
              child: Text('---Select---',
                  style: TextStyle(fontSize: 14, color: _kTextMuted)),
            ),
            for (final o in IceRinkVentilation.options)
              DropdownMenuItem<String>(
                value: o,
                child: Text(o, style: const TextStyle(fontSize: 14)),
              ),
          ],
          onChanged: (v) {
            FocusScope.of(context).unfocus();
            onChanged(v);
          },
        ),
        const SizedBox(height: 10),
        TextField(
          controller: capacity,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [_numberFormatter],
          style: const TextStyle(fontSize: 14, color: _kTextDark),
          decoration: _inputDecoration(hint: 'Capacity (CFM)'),
        ),
      ],
    );
  }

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
        if (v == null) return 'Inspection Conducted By is required';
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
    List<TextInputFormatter>? inputFormatters,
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
          inputFormatters: inputFormatters,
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
  // Step 2: Air Test
  // =====================================================================

  TextEditingController _airCtrl(String key, String field, String initial,
      IceRinkAirSample Function(IceRinkAirSample s, String v) apply) {
    return _airCtrls.putIfAbsent('$key.$field', () {
      final c = TextEditingController(text: initial);
      c.addListener(() {
        final current = _vm.airSample(key);
        final next = apply(current, c.text);
        if (next.toJson().toString() != current.toJson().toString()) {
          _vm.setAirSample(key, next, rebuild: false);
        }
      });
      return c;
    });
  }

  Widget _buildAirTestStep() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        for (final g in IceRinkAirTest.groupKeys) ...[
          _SectionCard(
            title: IceRinkAirTest.groupLabelOf(g),
            icon: g == 'outSide' ? Icons.park_outlined : Icons.ice_skating,
            children: [
              for (final t in IceRinkAirTest.ofGroup(g)) _airSampleCard(t),
            ],
          ),
          const SizedBox(height: 16),
        ],
        const Text('* ppm = parts per million of air',
            style: TextStyle(fontSize: 12, color: _kTextMuted)),
      ],
    );
  }

  Widget _airSampleCard(IceRinkAirTest t) {
    final s = _vm.airSample(t.key);

    Widget picker({
      required String label,
      required String text,
      required String hint,
      required IconData icon,
      required VoidCallback onTap,
      VoidCallback? onClear,
    }) =>
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _FieldLabel(label: label),
            const SizedBox(height: 6),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: onTap,
              child: InputDecorator(
                decoration: _inputDecoration(prefixIcon: icon).copyWith(
                  suffixIcon: text.isEmpty || onClear == null
                      ? null
                      : IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.close,
                              size: 18, color: _kTextMuted),
                          onPressed: onClear,
                        ),
                ),
                child: Text(
                  text.isEmpty ? hint : text,
                  style: TextStyle(
                    fontSize: 14,
                    color: text.isEmpty
                        ? const Color(0xFFA0AABB)
                        : _kTextDark,
                  ),
                ),
              ),
            ),
          ],
        );

    Widget input(String label, String field, String value,
            IceRinkAirSample Function(IceRinkAirSample s, String v) apply,
            {bool number = false}) =>
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _FieldLabel(label: label),
            const SizedBox(height: 6),
            TextField(
              controller: _airCtrl(t.key, field, value, apply),
              keyboardType: number
                  ? const TextInputType.numberWithOptions(decimal: true)
                  : null,
              inputFormatters: number ? [_numberFormatter] : null,
              style: const TextStyle(fontSize: 14, color: _kTextDark),
              decoration: _inputDecoration(hint: label),
            ),
          ],
        );

    final date = DateTime.tryParse(s.date);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FBFD),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE3EAF3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.label,
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF14365F))),
          const SizedBox(height: 10),
          _ResponsiveRow(flex: const [1, 1, 1], children: [
            picker(
              label: 'Date',
              text: date == null ? '' : _fmt(date),
              hint: 'Date',
              icon: Icons.calendar_month_outlined,
              onTap: () async {
                final d = await _pickDate(date ?? _inspectionDate);
                if (d != null) {
                  _vm.setAirSample(t.key,
                      _vm.airSample(t.key).copyWith(date: IceRinkInspectionFormViewModel.dbDate(d)));
                }
              },
              onClear: () => _vm.setAirSample(
                  t.key, _vm.airSample(t.key).copyWith(date: '')),
            ),
            picker(
              label: 'Time',
              text: s.time.isEmpty ? '' : _fmtTime(s.time),
              hint: '--:-- --',
              icon: Icons.access_time,
              onTap: () async {
                final tm = await _pickTime(s.time);
                if (tm != null) {
                  _vm.setAirSample(
                      t.key,
                      _vm.airSample(t.key).copyWith(
                          time: '${tm.hour.toString().padLeft(2, '0')}:'
                              '${tm.minute.toString().padLeft(2, '0')}'));
                }
              },
              onClear: () => _vm.setAirSample(
                  t.key, _vm.airSample(t.key).copyWith(time: '')),
            ),
            input('Air Sample Device', 'device', s.airSampleDevice,
                (x, v) => x.copyWith(airSampleDevice: v)),
          ]),
          _ResponsiveRow(flex: const [1, 1, 1], children: [
            input('Carbon Monoxide *ppm', 'co', s.carbonMonoxide,
                (x, v) => x.copyWith(carbonMonoxide: v),
                number: true),
            input('Nitrogen Dioxide *ppm', 'no2', s.nitrogenDioxide,
                (x, v) => x.copyWith(nitrogenDioxide: v),
                number: true),
            input('Remarks', 'remarks', s.remarks,
                (x, v) => x.copyWith(remarks: v)),
          ]),
        ],
      ),
    );
  }

  // =====================================================================
  // Step 3: Inspection (sections → items)
  // =====================================================================

  TextEditingController _commentFor(IceRinkItemModel item) {
    return _commentCtrls.putIfAbsent(item.id, () {
      final c = TextEditingController(text: _vm.answer(item.id)?.comment ?? '');
      c.addListener(() => _vm.setComment(item.id, c.text));
      return c;
    });
  }

  /// Text answer of a non y_n item (sent as "status").
  TextEditingController _answerFor(IceRinkItemModel item) {
    return _answerCtrls.putIfAbsent(item.id, () {
      final c = TextEditingController(text: _vm.answer(item.id)?.status ?? '');
      c.addListener(() => _vm.setTextAnswer(item.id, c.text));
      return c;
    });
  }

  Widget _buildInspectionFormStep() {
    final sections = _vm.sections;
    if (sections.isEmpty) {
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

    // Section headers + item cards in one lazy list.
    final rows = <Widget Function()>[];
    var number = 0;
    for (final s in sections) {
      rows.add(() => _sectionHeader(s));
      for (final item in s.items) {
        final n = ++number;
        rows.add(() => _buildItemCard(item, n));
      }
    }

    return Column(
      children: [
        // ---- Progress + "Rest Yes" ----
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
                        if (n > 0) _showSnack('$n item(s) marked Yes');
                      },
                icon: const Icon(Icons.done_all, size: 18),
                label: const Text('Rest Yes'),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: Color(0xFFE3EAF3)),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
            itemCount: rows.length,
            itemBuilder: (context, i) => rows[i](),
          ),
        ),
      ],
    );
  }

  Widget _sectionHeader(IceRinkSectionModel s) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                s.displayName,
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF14365F)),
              ),
            ),
            Text('${_vm.answeredIn(s)} / ${s.items.length}',
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _kTextMuted)),
          ],
        ),
      );

  /// Teal header with the item text, then Yes / No (or a text box for
  /// typed items), comments and 4 photos.
  Widget _buildItemCard(IceRinkItemModel item, int number) {
    final a = _vm.answer(item.id);
    final isNo = a?.status == IceRinkAnswerModel.no;

    return Container(
      key: ValueKey('ir_item_${item.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: isNo ? _kError.withOpacity(0.5) : const Color(0xFFE3EAF3)),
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
              '$number. ${item.displayName}',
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
              final answer = item.isYesNo
                  ? _buildResultButtons(item, a)
                  : SizedBox(
                      width: wide ? 260 : double.infinity,
                      child: TextField(
                        key: ValueKey('ir_answer_${item.id}'),
                        controller: _answerFor(item),
                        textCapitalization: TextCapitalization.sentences,
                        style:
                            const TextStyle(fontSize: 14, color: _kTextDark),
                        decoration: _inputDecoration(hint: 'Answer'),
                      ),
                    );
              final comment = TextField(
                key: ValueKey('ir_comment_${item.id}'),
                controller: _commentFor(item),
                minLines: 2,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                style: const TextStyle(fontSize: 14, color: _kTextDark),
                decoration: _inputDecoration(hint: 'Comments..'),
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        answer,
                        const SizedBox(width: 16),
                        Expanded(child: comment),
                      ],
                    )
                  else ...[
                    answer,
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

  Widget _buildResultButtons(IceRinkItemModel item, IceRinkAnswerDraft? a) {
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
        button(IceRinkAnswerModel.yes, Icons.check, _kSuccess, 'Yes'),
        const SizedBox(width: 8),
        button(IceRinkAnswerModel.no, Icons.close, _kError, 'No'),
      ],
    );
  }

  // ---------------- Photos ----------------

  Future<void> _pickPhoto(
      IceRinkItemModel item, int slot, ImageSource source) async {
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
      debugPrint('❌ Pick ice rink photo error: $e');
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

  Widget _buildPhotoSlots(IceRinkItemModel item) {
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
  // Step 4: Final Submit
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
    final inspectorDateMissing =
        _finalShowErrors && _vm.inspectorSignDate == null;
    final inspectorMissing =
        _finalShowErrors && _vm.inspectorSignatureFile == null;

    Widget title(String t) => Text(t,
        style: const TextStyle(
            fontSize: 15, fontWeight: FontWeight.w700, color: _kTextDark));

    final other = _card(children: [
      title('Other Information:'),
      const SizedBox(height: 12),
      TextField(
        controller: _finalCommentCtrl,
        minLines: 3,
        maxLines: 6,
        textCapitalization: TextCapitalization.sentences,
        style: const TextStyle(fontSize: 14, color: _kTextDark),
        decoration: _inputDecoration(hint: 'Other information'),
      ),
    ]);

    final reinspection = _card(children: [
      title('Reinspection date (if required):'),
      const SizedBox(height: 12),
      _dateBox(
        value: _vm.reinspectionDate,
        initial: _inspectionDate,
        onPicked: _vm.setReinspectionDate,
        onClear: () => _vm.setReinspectionDate(null),
      ),
    ]);

    final inspector = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _signatureCard(
          title: 'Inspector Signature:',
          key: 'ir_sig_inspector',
          file: _vm.inspectorSignatureFile,
          personInCharge: false,
          missing: inspectorMissing,
        ),
        const SizedBox(height: 10),
        _dateBox(
          value: _vm.inspectorSignDate,
          initial: _inspectionDate,
          onPicked: _vm.setInspectorSignDate,
          hasError: inspectorDateMissing,
        ),
        if (inspectorDateMissing)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('Date is required',
                style: TextStyle(color: _kError, fontSize: 12)),
          ),
      ],
    );

    final pic = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _signatureCard(
          title: 'Person In Charge Signature:',
          key: 'ir_sig_pic',
          file: _vm.personInChargeSignatureFile,
          personInCharge: true,
          optional: true,
        ),
        const SizedBox(height: 10),
        _dateBox(
          value: _vm.personInChargeSignDate,
          initial: _inspectionDate,
          onPicked: _vm.setPersonInChargeSignDate,
          onClear: () => _vm.setPersonInChargeSignDate(null),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _picNameCtrl,
          textCapitalization: TextCapitalization.words,
          style: const TextStyle(fontSize: 14, color: _kTextDark),
          decoration: _inputDecoration(hint: 'Person in charge name'),
        ),
      ],
    );

    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 900;
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          other,
          const SizedBox(height: 16),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: reinspection),
                const SizedBox(width: 16),
                const Expanded(child: SizedBox.shrink()),
              ],
            )
          else
            reinspection,
          const SizedBox(height: 16),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: inspector),
                const SizedBox(width: 16),
                Expanded(child: pic),
              ],
            )
          else ...[
            inspector,
            const SizedBox(height: 16),
            pic,
          ],
        ],
      );
    });
  }

  // =====================================================================
  // Step 5: Email (report PDF)
  // =====================================================================

  String _reportFileName() {
    final name = (_nameCtrl.text.trim().isNotEmpty
            ? _nameCtrl.text
            : _streetCtrl.text)
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return '${name.isEmpty ? 'Ice_Rink_Inspection' : name}.pdf';
  }

  Future<void> _emailReport() async {
    try {
      final bytes = await (_reportFuture ??= _vm.buildReport(_fields()));
      await Printing.sharePdf(
        bytes: bytes,
        filename: _reportFileName(),
        subject: 'Ice Rink Air Quality Inspection Report - '
            '${_nameCtrl.text.trim()}',
      );
    } catch (e) {
      debugPrint('❌ Share ice rink report error: $e');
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
                          : (_currentStep == _kStepFinal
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
                          : (_currentStep == _kStepFinal
                              ? Icons.check_circle_outline
                              : Icons.arrow_forward)),
                  label: Text(_vm.isSubmitting
                      ? 'Submitting...'
                      : (isLast
                          ? 'Email PDF'
                          : (_currentStep == _kStepFinal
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
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import 'package:quincy/Inspections/Housing/Model/HousingAnswerModel.dart';
import 'package:quincy/Inspections/Housing/Model/HousingChecklistModels.dart';
import 'package:quincy/Inspections/Housing/Model/HousingInspectionModel.dart';
import 'package:quincy/Inspections/Housing/Model/HousingPermitModel.dart';
import 'package:quincy/Inspections/Housing/ViewModel/HousingInspectionFormViewModel.dart';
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

const _kPhotoSlots = HousingAnswerModel.photoSlots;

/// Housing inspection (SSC 105 CMR 410.000) – 4 tabs:
/// Establishment → Inspection Form → Final Submit → Email (PDF).
///
/// All data and logic live in [HousingInspectionFormViewModel]; this widget
/// draws it and owns the text controllers.
class HousingDetailsScreen extends StatefulWidget {
  final HousingEntryMode mode;

  /// Permit to pre-fill from (new inspection).
  final HousingPermitModel? permit;
  final int? permitId;

  /// Schedule the inspection was opened from (sent as schedule_id).
  final int? scheduleId;

  /// Saved inspection to resume (incomplete inspection).
  final String? inspectionId;

  /// Tab to open after loading (0 = Establishment … 3 = Email / PDF).
  final int initialStep;

  const HousingDetailsScreen({
    super.key,
    required this.mode,
    this.permit,
    this.permitId,
    this.scheduleId,
    this.inspectionId,
    this.initialStep = 0,
  });

  @override
  State<HousingDetailsScreen> createState() => _HousingDetailsScreenState();
}

class _HousingDetailsScreenState extends State<HousingDetailsScreen> {
  static const _steps = [
    'Establishment',
    'Inspection Form',
    'Final Submit',
    'Email',
  ];

  late final HousingInspectionFormViewModel _vm;

  final _formKey = GlobalKey<FormState>();
  final ScrollController _stepScrollCtrl = ScrollController();
  final ImagePicker _picker = ImagePicker();

  int _currentStep = 0;
  bool _showErrors = false;
  bool _finalShowErrors = false;

  // ---- Establishment ----
  final _permitNumberCtrl = TextEditingController();
  final _complainantCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _floorsCtrl = TextEditingController();
  final _apartmentCtrl = TextEditingController();
  final _occupantsCtrl = TextEditingController();
  final _inspectionDateCtrl = TextEditingController();
  final _toBePerformedCtrl = TextEditingController();
  final _ownerCtrl = TextEditingController();
  final _ownerPhoneCtrl = TextEditingController();
  final _ownerAddressCtrl = TextEditingController();
  final _habitableCtrl = TextEditingController();
  final _sleepingCtrl = TextEditingController();
  final _storiesCtrl = TextEditingController();
  final _dwellingCtrl = TextEditingController();
  final _roomingCtrl = TextEditingController();
  final _buildingCtrl = TextEditingController();
  final _plumbingCtrl = TextEditingController();
  final _wireCtrl = TextEditingController();
  final _fireCtrl = TextEditingController();
  final _housingCtrl = TextEditingController();
  final _leadPaintCtrl = TextEditingController();
  final _other1Ctrl = TextEditingController();
  final _other2Ctrl = TextEditingController();

  /// Fields filled from the permit stay read-only.
  final Set<TextEditingController> _lockedCtrls = {};

  // ---- Inspection Referrals (checkbox + text, like the web form) ----
  /// Ticked referrals. Only ticked ones are saved / sent / printed.
  final Set<TextEditingController> _referralChecked = {};

  /// Text of a referral that was un-ticked, restored if ticked again.
  final Map<TextEditingController, String> _referralStash = {};

  final Map<TextEditingController, FocusNode> _referralFocus = {};

  /// Label (shown as the placeholder) → controller, in form order.
  List<(String, TextEditingController)> get _referrals => [
        ('BUILDING DEPARTMENT', _buildingCtrl),
        ('PLUMBING DEPARTMENT', _plumbingCtrl),
        ('WIRE INSPECTOR', _wireCtrl),
        ('FIRE DEPARTMENT', _fireCtrl),
        ('HOUSING REHABILITATION', _housingCtrl),
        ('LEAD PAINT INSPECTOR', _leadPaintCtrl),
        ('OTHER', _other1Ctrl),
        ('OTHER', _other2Ctrl),
      ];

  DateTime? _inspectionDate;
  DateTime? _toBePerformedDate;
  String _childrenUnderSix = '';
  bool _leadPerformed = false;

  // ---- Inspection Form ----
  int _sectionIndex = 0;
  int _loop = 1;
  final Map<String, TextEditingController> _commentCtrls = {};

  // ---- Final Submit ----
  final _picNameCtrl = TextEditingController();

  /// Bumped by Clear so the signature pad starts empty again.
  int _inspectorSigVersion = 0;
  int _picSigVersion = 0;

  // ---- Email ----
  Future<Uint8List>? _reportFuture;

  List<TextEditingController> get _allCtrls => [
        _permitNumberCtrl, _complainantCtrl, _addressCtrl, _phoneCtrl,
        _floorsCtrl, _apartmentCtrl, _occupantsCtrl, _inspectionDateCtrl,
        _toBePerformedCtrl, _ownerCtrl, _ownerPhoneCtrl, _ownerAddressCtrl,
        _habitableCtrl, _sleepingCtrl, _storiesCtrl, _dwellingCtrl,
        _roomingCtrl, _buildingCtrl, _plumbingCtrl, _wireCtrl, _fireCtrl,
        _housingCtrl, _leadPaintCtrl, _other1Ctrl, _other2Ctrl,
      ];

  @override
  void initState() {
    super.initState();
    _vm = HousingInspectionFormViewModel(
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
    _picNameCtrl.dispose();
    for (final c in [..._allCtrls, ..._commentCtrls.values]) {
      c.dispose();
    }
    for (final f in _referralFocus.values) {
      f.dispose();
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
    _picNameCtrl.text = _vm.personInchargeName;
    _picNameCtrl.addListener(
        () => _vm.setPersonInchargeName(_picNameCtrl.text));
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

  /// Fills the Establishment tab from the complaint. Address / Phone are
  /// the complainant's (sent as complainant_address / tenant_tel); when
  /// the complaint has no complainant address, its location is used.
  void _applyPermit(HousingPermitModel p) {
    _setLocked(_permitNumberCtrl, p.complaintNumber ?? p.jobCode);
    _setLocked(_complainantCtrl, p.complainant);
    _setLocked(_addressCtrl, p.complainantAddress ?? p.location);
    _setLocked(_phoneCtrl, p.complainantTel ?? p.tenantTel);
    _setLocked(_ownerCtrl, p.ownerName);
    _setLocked(_ownerPhoneCtrl, p.ownerPhone);
    _setLocked(_ownerAddressCtrl, p.ownerAddress);
  }

  void _applySaved(HousingInspectionModel s) {
    void permitField(TextEditingController c, String v) {
      if (s.permitId != null) {
        _setLocked(c, v);
      } else {
        c.text = v;
      }
    }

    permitField(_permitNumberCtrl, s.permitNumber);
    permitField(_complainantCtrl, s.complainant);
    permitField(_addressCtrl, s.address);
    permitField(_phoneCtrl, s.phone);
    permitField(_ownerCtrl, s.propertyOwner);
    permitField(_ownerPhoneCtrl, s.ownerPhone);
    permitField(_ownerAddressCtrl, s.ownerAddress);

    _floorsCtrl.text = s.floors;
    _apartmentCtrl.text = s.apartmentNumber;
    _occupantsCtrl.text = s.occupants;
    _habitableCtrl.text = s.habitableRooms;
    _sleepingCtrl.text = s.sleepingRooms;
    _storiesCtrl.text = s.stories;
    _dwellingCtrl.text = s.dwellingUnits;
    _roomingCtrl.text = s.roomingUnits;
    _buildingCtrl.text = s.buildingDepartment;
    _plumbingCtrl.text = s.plumbingDepartment;
    _wireCtrl.text = s.wireInspector;
    _fireCtrl.text = s.fireDepartment;
    _housingCtrl.text = s.housingRehabilitation;
    _leadPaintCtrl.text = s.leadPaintInspector;
    _other1Ctrl.text = s.other1;
    _other2Ctrl.text = s.other2;

    // A referral with saved text was ticked.
    _referralChecked
      ..clear()
      ..addAll(_referrals
          .map((r) => r.$2)
          .where((c) => c.text.trim().isNotEmpty));

    _childrenUnderSix = s.childrenUnderSix;
    _leadPerformed = s.leadDeterminationPerformed;
    _inspectionDate = DateTime.tryParse(s.inspectionDate);
    if (_inspectionDate != null) _inspectionDateCtrl.text = _fmt(_inspectionDate!);
    _toBePerformedDate = DateTime.tryParse(s.toBePerformedDate);
    if (_toBePerformedDate != null) {
      _toBePerformedCtrl.text = _fmt(_toBePerformedDate!);
    }
  }

  HousingEstablishmentFields _fields() => HousingEstablishmentFields(
        permitNumber: _permitNumberCtrl.text,
        complainant: _complainantCtrl.text,
        address: _addressCtrl.text,
        phone: _phoneCtrl.text,
        floors: _floorsCtrl.text,
        apartmentNumber: _apartmentCtrl.text,
        occupants: _occupantsCtrl.text,
        childrenUnderSix: _childrenUnderSix,
        leadPerformed: _leadPerformed,
        toBePerformedDate:
            _childrenUnderSix == HousingInspectionModel.yes ? _toBePerformedDate : null,
        inspectionDate: _inspectionDate,
        propertyOwner: _ownerCtrl.text,
        ownerPhone: _ownerPhoneCtrl.text,
        ownerAddress: _ownerAddressCtrl.text,
        habitableRooms: _habitableCtrl.text,
        sleepingRooms: _sleepingCtrl.text,
        stories: _storiesCtrl.text,
        dwellingUnits: _dwellingCtrl.text,
        roomingUnits: _roomingCtrl.text,
        buildingDepartment: _referralText(_buildingCtrl),
        plumbingDepartment: _referralText(_plumbingCtrl),
        wireInspector: _referralText(_wireCtrl),
        fireDepartment: _referralText(_fireCtrl),
        housingRehabilitation: _referralText(_housingCtrl),
        leadPaintInspector: _referralText(_leadPaintCtrl),
        other1: _referralText(_other1Ctrl),
        other2: _referralText(_other2Ctrl),
      );

  /// Text of a referral, '' when it is not ticked.
  String _referralText(TextEditingController c) =>
      _referralChecked.contains(c) ? c.text : '';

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
        _childrenUnderSix.isNotEmpty;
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
          const Text('Housing Inspection',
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
    final showLead = _childrenUnderSix == HousingInspectionModel.yes;
    return Form(
      key: _formKey,
      autovalidateMode: _showErrors
          ? AutovalidateMode.onUserInteraction
          : AutovalidateMode.disabled,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          _SectionCard(
            title: 'Property',
            icon: Icons.home_work_outlined,
            subtitle: _lockedCtrls.isNotEmpty
                ? 'Pre-filled from the complaint'
                : 'Enter the property details',
            children: [
              _ResponsiveRow(flex: const [1, 2], children: [
                _text('Permit Number', _permitNumberCtrl),
                _text('Complainant', _complainantCtrl),
              ]),
              _ResponsiveRow(flex: const [2, 1], children: [
                _text('Address', _addressCtrl),
                _text('Phone Number', _phoneCtrl),
              ]),
              _ResponsiveRow(flex: const [1, 1, 1], children: [
                _text('Floors', _floorsCtrl, number: true),
                _text('Apartment Number', _apartmentCtrl),
                _text('Number of Occupant(s)', _occupantsCtrl, number: true),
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
                  label: 'Inspection Date',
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
                  validator: (v) => _required(v, 'Inspection Date'),
                ),
                _inspectorField(),
              ]),
              _ResponsiveRow(flex: const [1, 1], children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _FieldLabel(
                        label: 'Children Under Age Six', required: true),
                    const SizedBox(height: 6),
                    _YesNo(
                      value: _childrenUnderSix,
                      onChanged: (v) => setState(() => _childrenUnderSix = v),
                      errorText: _showErrors && _childrenUnderSix.isEmpty
                          ? 'Please choose Yes or No'
                          : null,
                    ),
                  ],
                ),
                if (showLead)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _FieldLabel(label: 'If Yes, Lead Determination'),
                      const SizedBox(height: 2),
                      CheckboxListTile(
                        value: _leadPerformed,
                        onChanged: (v) =>
                            setState(() => _leadPerformed = v ?? false),
                        title: const Text('Performed',
                            style: TextStyle(fontSize: 14)),
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        activeColor: _kPrimary,
                      ),
                      _field(
                        label: 'To Be Performed Date',
                        controller: _toBePerformedCtrl,
                        hint: 'MM-DD-YYYY',
                        prefixIcon: Icons.event_outlined,
                        onTap: () async {
                          final d = await _pickDate(_toBePerformedDate);
                          if (d == null) return;
                          setState(() {
                            _toBePerformedDate = d;
                            _toBePerformedCtrl.text = _fmt(d);
                          });
                        },
                      ),
                    ],
                  )
                else
                  const SizedBox.shrink(),
              ]),
            ],
          ),
          const SizedBox(height: 16),
          _SectionCard(
            title: 'Property Owner',
            icon: Icons.person_outline,
            children: [
              _ResponsiveRow(flex: const [2, 1], children: [
                _text('Property Owner', _ownerCtrl),
                _text('Phone #', _ownerPhoneCtrl),
              ]),
              _ResponsiveRow(flex: const [1], children: [
                _text('Owner Address', _ownerAddressCtrl),
              ]),
            ],
          ),
          const SizedBox(height: 16),
          _SectionCard(
            title: 'Dwelling',
            icon: Icons.meeting_room_outlined,
            children: [
              _ResponsiveRow(flex: const [1, 1], children: [
                _text('Number of Habitable Rooms', _habitableCtrl, number: true),
                _text('Number of Sleeping Rooms', _sleepingCtrl, number: true),
              ]),
              _ResponsiveRow(flex: const [1, 1], children: [
                _text('Number of Stories', _storiesCtrl, number: true),
                _text('Number of Dwelling Units', _dwellingCtrl, number: true),
              ]),
              _ResponsiveRow(flex: const [1, 1], children: [
                _text('If a Rooming House, Number of Rooming Units',
                    _roomingCtrl,
                    number: true),
                const SizedBox.shrink(),
              ]),
            ],
          ),
          const SizedBox(height: 16),
          _SectionCard(
            title: 'Inspection Referrals',
            subtitle: 'Check those which apply, if any',
            icon: Icons.forward_to_inbox_outlined,
            children: [
              for (final r in _referrals) _referralRow(r.$1, r.$2),
            ],
          ),
        ],
      ),
    );
  }

  void _toggleReferral(TextEditingController c, bool checked) {
    setState(() {
      if (checked) {
        _referralChecked.add(c);
        final old = _referralStash.remove(c);
        if (c.text.isEmpty && old != null) c.text = old;
      } else {
        _referralChecked.remove(c);
        if (c.text.isNotEmpty) _referralStash[c] = c.text;
        c.clear();
      }
    });
    final focus = _referralFocus[c];
    if (checked) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) focus?.requestFocus();
      });
    } else {
      focus?.unfocus();
    }
  }

  /// [✓] [ text field ] – the field is greyed out and shows [label]
  /// until the box is ticked.
  Widget _referralRow(String label, TextEditingController c) {
    final checked = _referralChecked.contains(c);
    final focus = _referralFocus.putIfAbsent(c, () => FocusNode());
    const radius = Radius.circular(6);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        height: 46,
        decoration: BoxDecoration(
          color: checked ? Colors.white : const Color(0xFFE9ECEF),
          borderRadius: const BorderRadius.all(radius),
          border: Border.all(
              color: checked ? _kBorder : const Color(0xFFD9DEE4)),
          boxShadow: checked
              ? [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            // ---- Checkbox box ----
            InkWell(
              onTap: () => _toggleReferral(c, !checked),
              borderRadius:
                  const BorderRadius.horizontal(left: radius),
              child: Container(
                width: 40,
                height: double.infinity,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: Color(0xFFE9ECEF),
                  borderRadius: BorderRadius.horizontal(left: radius),
                  border: Border(right: BorderSide(color: Color(0xFFD9DEE4))),
                ),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: Checkbox(
                    value: checked,
                    onChanged: (v) => _toggleReferral(c, v ?? false),
                    activeColor: _kPrimaryLight,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    side: const BorderSide(color: Color(0xFF8A94A3), width: 1.4),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(3)),
                  ),
                ),
              ),
            ),
            // ---- Text ----
            Expanded(
              child: TextField(
                controller: c,
                focusNode: focus,
                enabled: checked,
                textCapitalization: TextCapitalization.sentences,
                style: const TextStyle(fontSize: 14, color: _kTextDark),
                decoration: InputDecoration(
                  hintText: label,
                  hintStyle: TextStyle(
                    fontSize: 13.5,
                    letterSpacing: 0.3,
                    color: checked
                        ? const Color(0xFFA0AABB)
                        : const Color(0xFF8A94A3),
                  ),
                  isDense: true,
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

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
  // Step 2: Inspection Form
  // =====================================================================

  TextEditingController _commentFor(
      HousingSectionModel s, int loop, HousingItemModel item) {
    final key = HousingAnswerModel.keyOf(item.id, loop);
    return _commentCtrls.putIfAbsent(key, () {
      final c =
          TextEditingController(text: _vm.answer(item.id, loop)?.comment ?? '');
      c.addListener(() => _vm.setComment(s.id, loop, item.id, c.text));
      return c;
    });
  }

  /// Shows copy [l] of the current section (Bathroom #l).
  void _selectLoop(int l) {
    FocusScope.of(context).unfocus(); // finish typing in the old copy
    setState(() => _loop = l);
  }

  Future<void> _addLoop(HousingSectionModel s) async {
    final n = await _vm.addLoop(s);
    if (mounted) setState(() => _loop = n);
  }

  Future<void> _removeLoop(HousingSectionModel s) async {
    final n = _vm.loopsOf(s);
    if (n <= 1) return;
    final hasData = s.items.any((i) {
      final a = _vm.answer(i.id, n);
      return a != null &&
          (a.status != null ||
              a.comment.trim().isNotEmpty ||
              a.photos.any((p) => p != null));
    });
    if (hasData) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Remove ${s.labelFor(n)}?'),
          content: const Text(
              'Its answers, comments and photos will be deleted.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: TextButton.styleFrom(foregroundColor: _kError),
              child: const Text('Remove'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    for (final i in s.items) {
      _commentCtrls.remove(HousingAnswerModel.keyOf(i.id, n))?.dispose();
    }
    await _vm.removeLastLoop(s);
    if (mounted) setState(() => _loop = _loop.clamp(1, n - 1));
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

    _sectionIndex = _sectionIndex.clamp(0, sections.length - 1);
    final section = sections[_sectionIndex];
    _loop = _loop.clamp(1, _vm.loopsOf(section));
    final loop = _loop; // fixed for this build (used by every item below)

    final total = _vm.totalQuestions;
    final done = _vm.answeredQuestions;

    return Column(
      children: [
        // ---- Overall progress ----
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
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
            ],
          ),
        ),
        // ---- Sections ----
        Container(
          color: Colors.white,
          height: 52,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
            itemCount: sections.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final s = sections[i];
              final loops = _vm.loopsOf(s);
              var answered = 0;
              for (var l = 1; l <= loops; l++) {
                answered += _vm.answeredIn(s, l);
              }
              final all = s.items.length * loops;
              final selected = i == _sectionIndex;
              return ChoiceChip(
                selected: selected,
                showCheckmark: false,
                selectedColor: _kPrimary,
                backgroundColor: _kStepInactive,
                side: BorderSide.none,
                label: Text(
                  '${s.name}${s.repeatable ? ' ($loops)' : ''} · $answered/$all',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : _kPrimary,
                  ),
                ),
                avatar: answered == all && all > 0
                    ? Icon(Icons.check_circle,
                        size: 16, color: selected ? Colors.white : _kSuccess)
                    : null,
                onSelected: (_) => setState(() {
                  _sectionIndex = i;
                  _loop = 1;
                }),
              );
            },
          ),
        ),
        const Divider(height: 1, color: Color(0xFFE3EAF3)),
        _buildLoopBar(section),
        Expanded(
          child: ListView.separated(
            // A new list for every copy, so nothing is reused between
            // Bathroom #1, #2, #3 …
            key: ValueKey('vac_list_${section.id}_$loop'),
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
            itemCount: section.items.length + 1,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) => i < section.items.length
                ? _buildItemCard(section, loop, section.items[i])
                : _buildSectionNotes(section),
          ),
        ),
      ],
    );
  }

  /// "BATHROOM #1 #2 [+ Add]" and "Mark remaining ✓".
  Widget _buildLoopBar(HousingSectionModel s) {
    final loops = _vm.loopsOf(s);
    final answered = _vm.answeredIn(s, _loop);
    return Container(
      color: const Color(0xFFF0F5FC),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: s.repeatable
                ? SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final l in List<int>.generate(loops, (i) => i + 1))
                          Padding(
                            key: ValueKey('vac_loopchip_${s.id}_$l'),
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text('#$l'),
                              selected: l == _loop,
                              showCheckmark: false,
                              selectedColor: _kPrimaryLight,
                              labelStyle: TextStyle(
                                color: l == _loop ? Colors.white : _kPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                              onSelected: (_) => _selectLoop(l),
                            ),
                          ),
                        if (_vm.canAddLoop(s))
                          TextButton.icon(
                            onPressed: () => _addLoop(s),
                            icon: const Icon(Icons.add, size: 18),
                            label: Text('Add (${loops}/${s.max})'),
                          ),
                        if (loops > 1)
                          IconButton(
                            tooltip: 'Remove ${s.labelFor(loops)}',
                            onPressed: () => _removeLoop(s),
                            icon: const Icon(Icons.remove_circle_outline,
                                color: _kError),
                          ),
                      ],
                    ),
                  )
                : Text(
                    s.name,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, color: _kTextDark),
                  ),
          ),
          Text('$answered/${s.items.length}',
              style: const TextStyle(
                  fontSize: 12, color: _kTextMuted, fontWeight: FontWeight.w600)),
          const SizedBox(width: 4),
          TextButton.icon(
            onPressed: answered == s.items.length
                ? null
                : () {
                    final n = _vm.markRemainingYes(s, _loop);
                    if (n > 0) {
                      _showSnack('$n item(s) of ${s.labelFor(_loop)} marked ✓');
                    }
                  },
            icon: const Icon(Icons.done_all, size: 18),
            label: const Text('Rest ✓'),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionNotes(HousingSectionModel s) {
    final notes = [
      if (s.notes.trim().isNotEmpty) s.notes.trim(),
      for (final i in s.items)
        if (i.notes.isNotEmpty) i.notes,
    ];
    if (notes.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF2E3A6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('NOTES',
              style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: _kTextDark,
                  letterSpacing: 0.6)),
          for (final n in notes) ...[
            const SizedBox(height: 6),
            Text(n, style: const TextStyle(fontSize: 12.5, color: _kTextMuted)),
          ],
        ],
      ),
    );
  }

  Widget _buildItemCard(HousingSectionModel s, int loop, HousingItemModel item) {
    final a = _vm.answer(item.id, loop);
    final isCross = a?.status == HousingAnswerModel.no;

    return Container(
      // Own identity per section + copy + item.
      key: ValueKey('vac_item_${s.id}_${loop}_${item.id}'),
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
            color: _kPrimary,
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (item.code.isNotEmpty) ...[
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.18),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(item.code,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600)),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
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
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: LayoutBuilder(builder: (context, c) {
              final wide = c.maxWidth >= 620;
              final buttons = _buildResultButtons(s, loop, item, a);
              final comment = TextField(
                key: ValueKey('vac_comment_${s.id}_${loop}_${item.id}'),
                controller: _commentFor(s, loop, item),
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
                  _buildPhotoSlots(s, loop, item),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildResultButtons(HousingSectionModel s, int loop,
      HousingItemModel item, HousingAnswerDraft? a) {
    Widget button(String code, IconData icon, Color color, String label) {
      final selected = a?.status == code;
      return SizedBox(
        height: 40,
        child: Material(
          color: selected ? color : Colors.white,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => _vm.toggleStatus(s.id, loop, item.id, code),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                    color: selected ? color : const Color(0xFFD5DCE5)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon,
                      size: 20, color: selected ? Colors.white : _kTextDark),
                  const SizedBox(width: 4),
                  Text(label,
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: selected ? Colors.white : _kTextDark)),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        button(HousingAnswerModel.yes, Icons.check, _kSuccess, 'YES'),
        const SizedBox(width: 8),
        button(HousingAnswerModel.no, Icons.close, _kError, 'NO'),
      ],
    );
  }

  // ---------------- Photos ----------------

  Future<void> _pickPhoto(HousingSectionModel s, int loop,
      HousingItemModel item, int slot, ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        imageQuality: 60,
        maxWidth: 1280,
        maxHeight: 1280,
      );
      if (file == null) return;
      final error = await _vm.addPhoto(
        sectionId: s.id,
        loopingId: loop,
        itemId: item.id,
        slot: slot,
        sourcePath: file.path,
      );
      if (error != null && mounted) _showSnack(error, isError: true);
    } catch (e) {
      debugPrint('❌ Pick housing photo error: $e');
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

  Widget _buildPhotoSlots(
      HousingSectionModel s, int loop, HousingItemModel item) {
    final photos = _vm.answer(item.id, loop)?.photos;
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
                  onTap: () => _vm.removePhoto(s.id, loop, item.id, slot),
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
                  () => _pickPhoto(s, loop, item, slot, ImageSource.camera)),
              const Divider(height: 1, color: Color(0xFFE1E9F3)),
              _photoButton(Icons.photo_library_outlined, 'Gallery',
                  () => _pickPhoto(s, loop, item, slot, ImageSource.gallery)),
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

  Widget _buildFinalSubmitStep() {
    final signFile = _vm.signatureFile;
    final signDate = _vm.signDate;
    final violationsMissing = _finalShowErrors && _vm.violations.isEmpty;
    final signMissing = _finalShowErrors && signFile == null;

    // ---- Card 1: violations statement + Yes / No + certification ----
    final violations = _card(children: [
      const Text(
        'One or more of the violations cited in this report is considered a '
        'condition which may endanger or materially impair the health or '
        'safety and well-being of any person(s) occupying the premises as '
        'determined by 105 CMR 410.750 and/or by the authorized inspector.',
        style: TextStyle(fontSize: 13.5, color: _kTextDark, height: 1.5),
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          _RadioOption(
            label: HousingInspectionModel.yes,
            selected: _vm.violations == HousingInspectionModel.yes,
            hasError: violationsMissing,
            onTap: () => _vm.setViolations(HousingInspectionModel.yes),
          ),
          const SizedBox(width: 20),
          _RadioOption(
            label: HousingInspectionModel.no,
            selected: _vm.violations == HousingInspectionModel.no,
            hasError: violationsMissing,
            onTap: () => _vm.setViolations(HousingInspectionModel.no),
          ),
        ],
      ),
      if (violationsMissing)
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text('Please choose Yes or No',
              style: TextStyle(color: _kError, fontSize: 12)),
        ),
      const SizedBox(height: 36),
      const Text(
        'This inspection report is signed and certified under the pains and '
        'penalties of perjury.',
        style: TextStyle(fontSize: 13.5, color: _kTextDark),
      ),
    ]);

    // ---- Card 2: inspector signature + date ----
    final signature = _card(children: [
      _signatureTitle(
        'Inspector Signature:',
        onClear: signFile == null
            ? null
            : () async {
                await _vm.clearSignature();
                if (mounted) setState(() => _inspectorSigVersion++);
              },
      ),
      const SizedBox(height: 14),
      _DashedBorder(
        color: signMissing ? _kError : _kTextDark,
        child: SignaturePad(
          key: ValueKey('housing_sig_inspector_$_inspectorSigVersion'),
          imagePath: signFile,
          onSigned: (png) async {
            final err = await _vm.setSignature(png);
            if (err != null && mounted) _showSnack(err, isError: true);
          },
          onCleared: () => _vm.clearSignature(),
        ),
      ),
      if (signMissing)
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text('Signature is required',
              style: TextStyle(color: _kError, fontSize: 12)),
        ),
      const SizedBox(height: 16),
      _signDateBox(signDate, () async {
        final d = await _pickDate(signDate ?? _inspectionDate);
        if (d != null) _vm.setSignDate(d);
      }),
    ]);

    // ---- Card 3: person in charge signature + date + name ----
    final picFile = _vm.personInchargeSignatureFile;
    final picDate = _vm.personInchargeSignDate;
    final personInCharge = _card(children: [
      _signatureTitle(
        'Person In Charge Signature:',
        onClear: picFile == null
            ? null
            : () async {
                await _vm.clearPersonInchargeSignature();
                if (mounted) setState(() => _picSigVersion++);
              },
      ),
      const SizedBox(height: 14),
      _DashedBorder(
        child: SignaturePad(
          key: ValueKey('housing_sig_person_incharge_$_picSigVersion'),
          imagePath: picFile,
          onSigned: (png) async {
            final err = await _vm.setPersonInchargeSignature(png);
            if (err != null && mounted) _showSnack(err, isError: true);
          },
          onCleared: () => _vm.clearPersonInchargeSignature(),
        ),
      ),
      const SizedBox(height: 16),
      _signDateBox(picDate, () async {
        final d = await _pickDate(picDate ?? _inspectionDate);
        if (d != null) _vm.setPersonInchargeSignDate(d);
      }),
      const SizedBox(height: 16),
      SizedBox(
        height: 32,
        child: TextField(
          controller: _picNameCtrl,
          textCapitalization: TextCapitalization.words,
          style: const TextStyle(fontSize: 13.5, color: _kTextDark),
          decoration: InputDecoration(
            hintText: 'Person in charge name',
            hintStyle:
                const TextStyle(fontSize: 13.5, color: Color(0xFF8A94A3)),
            isDense: true,
            filled: true,
            fillColor: Colors.white,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(3),
              borderSide: const BorderSide(color: Color(0xFFD9DEE4)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(3),
              borderSide: const BorderSide(color: Color(0xFFD9DEE4)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(3),
              borderSide: const BorderSide(color: _kPrimary),
            ),
          ),
        ),
      ),
    ]);

    return LayoutBuilder(builder: (context, c) {
      // Two signature cards side by side on tablets, stacked on phones.
      final wide = c.maxWidth >= 700;
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          violations,
          const SizedBox(height: 16),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: signature),
                const SizedBox(width: 16),
                Expanded(child: personInCharge),
              ],
            )
          else ...[
            signature,
            const SizedBox(height: 16),
            personInCharge,
          ],
        ],
      );
    });
  }

  /// "Inspector Signature:  [Clear]"
  Widget _signatureTitle(String title, {VoidCallback? onClear}) => Row(
        children: [
          Text(
            title,
            style: const TextStyle(
                fontSize: 15, fontWeight: FontWeight.w700, color: _kTextDark),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 26,
            child: ElevatedButton(
              onPressed: onClear,
              style: ElevatedButton.styleFrom(
                backgroundColor: _kError,
                foregroundColor: Colors.white,
                disabledBackgroundColor: _kError.withOpacity(0.4),
                disabledForegroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(3)),
                textStyle:
                    const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
              ),
              child: const Text('Clear'),
            ),
          ),
        ],
      );

  /// Grey date box ("08-12-2025" / "Select Date").
  Widget _signDateBox(DateTime? date, VoidCallback onTap) => Material(
        color: const Color(0xFFE9ECEF),
        borderRadius: BorderRadius.circular(3),
        child: InkWell(
          borderRadius: BorderRadius.circular(3),
          onTap: onTap,
          child: Container(
            height: 32,
            width: double.infinity,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(3),
              border: Border.all(color: const Color(0xFFD9DEE4)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Text(
              date == null ? 'Select Date' : _fmt(date),
              style: TextStyle(
                fontSize: 13.5,
                color: date == null ? const Color(0xFF8A94A3) : _kTextDark,
              ),
            ),
          ),
        ),
      );

  // =====================================================================
  // Step 4: Email (report PDF)
  // =====================================================================

  String _reportFileName() {
    final name = (_addressCtrl.text.trim().isNotEmpty
            ? _addressCtrl.text
            : _complainantCtrl.text)
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return '${name.isEmpty ? 'Housing_Inspection' : name}.pdf';
  }

  Future<void> _emailReport() async {
    try {
      final bytes = await (_reportFuture ??= _vm.buildReport(_fields()));
      await Printing.sharePdf(
        bytes: bytes,
        filename: _reportFileName(),
        subject: 'Minimum Standards of Fitness Inspection Report - '
            '${_addressCtrl.text.trim()}',
      );
    } catch (e) {
      debugPrint('❌ Share housing report error: $e');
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

/// Two buttons, Yes / No; tap again to keep (no clearing).
class _YesNo extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  final String? errorText;

  const _YesNo({required this.value, required this.onChanged, this.errorText});

  @override
  Widget build(BuildContext context) {
    Widget option(String v) {
      final selected = value == v;
      return Expanded(
        child: Material(
          color: selected ? _kPrimary : Colors.white,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => onChanged(v),
            child: Container(
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: selected
                      ? _kPrimary
                      : (errorText != null ? _kError : _kBorder),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: 18,
                    color: selected ? Colors.white : _kTextMuted,
                  ),
                  const SizedBox(width: 6),
                  Text(v,
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: selected ? Colors.white : _kTextDark)),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          option(HousingInspectionModel.yes),
          const SizedBox(width: 10),
          option(HousingInspectionModel.no),
        ]),
        if (errorText != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(errorText!,
                style: const TextStyle(color: _kError, fontSize: 12)),
          ),
      ],
    );
  }
}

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

/// Small round radio + bold label ("◯ Yes  ◯ No").
class _RadioOption extends StatelessWidget {
  final String label;
  final bool selected;
  final bool hasError;
  final VoidCallback onTap;

  const _RadioOption({
    required this.label,
    required this.selected,
    required this.onTap,
    this.hasError = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? Colors.white : const Color(0xFFDDE1E6),
                border: Border.all(
                  color: selected
                      ? _kPrimaryLight
                      : (hasError ? _kError : const Color(0xFFA9B0BA)),
                  width: selected ? 5 : 1,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(label,
                style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: _kTextDark)),
          ],
        ),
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
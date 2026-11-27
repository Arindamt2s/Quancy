import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/Camp/Database/CampDB.dart';
import 'package:quincy/Inspections/Camp/Model/CampAnswerModel.dart';
import 'package:quincy/Inspections/Camp/Model/CampChecklistModel.dart';
import 'package:quincy/Inspections/Camp/Model/CampInspectionModel.dart';
import 'package:quincy/Inspections/Camp/Model/CampPermitModel.dart';
import 'package:quincy/Inspections/Camp/ViewModel/CampChecklistViewModel.dart';
import 'package:quincy/Inspections/Camp/ViewModel/CampInspectionViewModel.dart';
import 'package:quincy/Inspector/Model/InspectorModel.dart';
import 'package:quincy/Inspector/ViewModel/InspectorViewModel.dart';
import 'package:quincy/Login/ViewModel/LoginViewModel.dart';
import 'package:quincy/PDF/CampReportPdf.dart';
import 'package:quincy/Utilities/signPad.dart';

// ---------------- Theme (same as the Food inspection) ----------------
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
const _kItemHeader = Color(0xFF0097A7); // teal, like the web form
const _kNaGrey = Color(0xFF546E7A);

const _kPhotoSlots = CampAnswerModel.photoSlots;

/// Logo printed on the report (change if your seal has another asset name).
const _kReportLogoAsset = 'assets/images/newlogo.png';

/// Where the inspection was started from.
enum CampInspectionEntryMode { newInspection, incomplete }

/// Nursing → Camp inspection:
/// 1. Establishment  2. Inspection Form  3. Final Submit  4. Email (PDF)
class CampDetailsScreen extends StatefulWidget {
  final CampInspectionEntryMode mode;

  /// New inspection: pass the permit (or just its id).
  final CampPermitModel? permit;
  final int? permitId;

  /// Opened from a schedule → sent as schedule_id (0 = normal inspection).
  final int? scheduleId;

  /// Incomplete inspection to resume.
  final String? inspectionId;

  /// Tab to open after loading (0 = Establishment … 3 = Email).
  final int initialStep;

  const CampDetailsScreen({
    super.key,
    required this.mode,
    this.permit,
    this.permitId,
    this.scheduleId,
    this.inspectionId,
    this.initialStep = 0,
  });

  @override
  State<CampDetailsScreen> createState() => _CampDetailsScreenState();
}

class _CampDetailsScreenState extends State<CampDetailsScreen> {
  static const _steps = [
    'Establishment',
    'Inspection Form',
    'Final Submit',
    'Email',
  ];
  static const _stepForm = 1;
  static const _stepFinal = 2;
  static const _stepEmail = 3;

  final _formKey = GlobalKey<FormState>();
  final ScrollController _stepScrollCtrl = ScrollController();
  final ScrollController _itemsScrollCtrl = ScrollController();
  final ImagePicker _picker = ImagePicker();

  final CampInspectionViewModel _vm = CampInspectionViewModel();

  int _currentStep = 0;
  int _maxReachedStep = 0;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isSubmitting = false;
  bool _showErrors = false;
  bool _finalShowErrors = false;

  /// Submitted: local data is deleted, only the PDF stays on screen.
  bool _completed = false;

  // ---- Establishment ----
  final _campNameCtrl = TextEditingController();
  final _permitNumberCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _ownerCtrl = TextEditingController();
  final _offSeasonCtrl = TextEditingController();
  final _directorCtrl = TextEditingController();
  final _dateCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _typeCtrl = TextEditingController();
  final _waterCtrl = TextEditingController();
  final _capacityCtrl = TextEditingController();
  DateTime? _inspectionDate;

  List<InspectorModel> _inspectorList = [];
  int? _selectedInspectorId;

  String? _inspectionId;
  int? _userId;
  int? _permitId;
  int _scheduleId = 0;

  // ---- Inspection Form ----
  List<CampChecklistSectionNode> _checklist = [];
  int _sectionIndex = 0;
  final Map<int, _ItemAnswer> _answers = {};
  final Map<int, TextEditingController> _commentCtrls = {};
  final Map<int, Timer> _commentTimers = {};

  /// Absolute folder for photos / signature (DB keeps relative paths)
  String _filesBase = '';

  // ---- Final Submit ----
  String? _signaturePath; // relative

  // ---- Email ----
  Future<Uint8List>? _reportFuture;

  bool get _isNew => widget.mode == CampInspectionEntryMode.newInspection;
  bool get _lockPermitFields => _permitId != null;

  String _abs(String rel) => p.isAbsolute(rel) ? rel : p.join(_filesBase, rel);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
  }

  @override
  void dispose() {
    _saveAllAnswers(); // flush pending comment edits
    for (final c in [
      _campNameCtrl,
      _permitNumberCtrl,
      _addressCtrl,
      _ownerCtrl,
      _offSeasonCtrl,
      _directorCtrl,
      _dateCtrl,
      _phoneCtrl,
      _typeCtrl,
      _waterCtrl,
      _capacityCtrl,
      ..._commentCtrls.values,
    ]) {
      c.dispose();
    }
    _stepScrollCtrl.dispose();
    _itemsScrollCtrl.dispose();
    _vm.dispose();
    super.dispose();
  }

  // =================================================================
  // Data
  // =================================================================

  Future<void> _loadData() async {
    _filesBase = await DBManager.instance.campInspectionFileBaseDir();

    LoginViewModel? loginVM;
    try {
      loginVM = Provider.of<LoginViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      loginVM = null;
    }
    final user = loginVM?.user ?? await DBManager.instance.getLoggedInUser();
    if (!mounted) return;
    _userId = user?.id ?? await _vm.getLoggedInUserId();

    await _loadInspectors(
      userId: _userId,
      firstName: user?.firstName ?? '',
      lastName: user?.lastName ?? '',
    );
    if (!mounted) return;

    if (_isNew) {
      _scheduleId = widget.scheduleId ?? 0;
      final permit = widget.permit ??
          (widget.permitId == null
              ? null
              : await _vm.getPermitById(widget.permitId!));
      if (permit != null) _applyPermit(permit);
    } else if (widget.inspectionId != null) {
      final saved = await _vm.getById(widget.inspectionId!);
      if (saved != null) _applySaved(saved);
    }

    _checklist = await _loadChecklist();

    if (_inspectionId != null) {
      try {
        final saved = await _vm.loadAnswers(_inspectionId!);
        _answers
          ..clear()
          ..addAll(saved.map((id, m) =>
              MapEntry(id, _ItemAnswer.fromModel(m, _abs))));
      } catch (e) {
        debugPrint('❌ Load camp answers error: $e');
      }
      try {
        final f = await _vm.loadFinal(_inspectionId!);
        final sig = f?.signature;
        if (sig != null && File(_abs(sig)).existsSync()) _signaturePath = sig;
      } catch (e) {
        debugPrint('❌ Load camp signature error: $e');
      }
    }

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (widget.initialStep > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _goToStep(widget.initialStep.clamp(0, _stepEmail));
      });
    }
  }

  Future<List<CampChecklistSectionNode>> _loadChecklist() async {
    CampChecklistViewModel vm;
    try {
      vm = Provider.of<CampChecklistViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      vm = CampChecklistViewModel();
    }
    try {
      var tree = await vm.loadTree();
      if (tree.isEmpty && await vm.sync()) tree = vm.tree; // first time
      return tree;
    } catch (e) {
      debugPrint('❌ Load camp checklist error: $e');
      return [];
    }
  }

  void _applyPermit(CampPermitModel permit) {
    _permitId = permit.id;
    _campNameCtrl.text = permit.campName ?? '';
    _permitNumberCtrl.text = permit.permitNumber ?? '';
    _addressCtrl.text = permit.address;
    _ownerCtrl.text = permit.campOwner ?? '';
    _offSeasonCtrl.text = ''; // entered by the inspector
    _directorCtrl.text = permit.directorName ?? '';
    _phoneCtrl.text = permit.campPhone ?? '';
    _typeCtrl.text = permit.campType;
    _waterCtrl.text = permit.waterSource;
    _capacityCtrl.text = permit.camperCapacity;
  }

  void _applySaved(CampInspectionModel s) {
    _inspectionId = s.inspectionId;
    _permitId = s.permitId;
    _scheduleId = s.scheduleId;
    _campNameCtrl.text = s.campName;
    _permitNumberCtrl.text = s.permitNumber;
    _addressCtrl.text = s.address;
    _ownerCtrl.text = s.ownerOperator;
    _offSeasonCtrl.text = s.offSeasonAddress;
    _directorCtrl.text = s.campDirector;
    _phoneCtrl.text = s.phone;
    _typeCtrl.text = s.campType;
    _waterCtrl.text = s.waterSource;
    _capacityCtrl.text = s.camperCapacity;
    _inspectionDate = DateTime.tryParse(s.inspectionDate);
    if (_inspectionDate != null) _dateCtrl.text = _formatDate(_inspectionDate!);
    _restoreInspector(id: s.inspectorId, name: s.inspector);
    _maxReachedStep = s.currentStep.clamp(0, _stepEmail);
  }

  // ---------------- Inspectors ----------------

  Future<void> _loadInspectors({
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
    // Nothing synced yet → offer the logged-in user (works offline)
    if (list.isEmpty && userId != null) {
      list = [
        InspectorModel(id: userId, firstName: firstName, lastName: lastName),
      ];
    }
    _inspectorList = list;
    _selectedInspectorId = null; // must be chosen
  }

  void _restoreInspector({int? id, String name = ''}) {
    if (id != null && id > 0) {
      if (!_inspectorList.any((i) => i.id == id)) {
        _inspectorList = [
          ..._inspectorList,
          InspectorModel(
            id: id,
            firstName: name.trim().isEmpty ? 'Inspector #$id' : name.trim(),
            lastName: '',
          ),
        ];
      }
      _selectedInspectorId = id;
      return;
    }
    final n = name.trim().toLowerCase();
    if (n.isEmpty) return;
    for (final i in _inspectorList) {
      if (i.fullName.trim().toLowerCase() == n) {
        _selectedInspectorId = i.id;
        return;
      }
    }
  }

  InspectorModel? get _selectedInspector {
    for (final i in _inspectorList) {
      if (i.id == _selectedInspectorId) return i;
    }
    return null;
  }

  String get _selectedInspectorName => _selectedInspector?.fullName ?? '';

  // =================================================================
  // Save
  // =================================================================

  String _toDbDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _formatDate(DateTime d) => '${d.month.toString().padLeft(2, '0')}/'
      '${d.day.toString().padLeft(2, '0')}/${d.year}';

  Future<bool> _saveEstablishment({required int nextStep}) async {
    if (_userId == null) {
      _showSnack('No logged-in user found. Please log in again.',
          isError: true);
      return false;
    }
    _inspectionId ??= CampInspectionModel.generateId(_userId!);
    final step = nextStep > _maxReachedStep ? nextStep : _maxReachedStep;

    setState(() => _isSaving = true);
    try {
      await _vm.saveEstablishment(CampInspectionModel(
        inspectionId: _inspectionId!,
        userId: _userId!,
        permitId: _permitId,
        scheduleId: _scheduleId,
        campName: _campNameCtrl.text.trim(),
        permitNumber: _permitNumberCtrl.text.trim(),
        address: _addressCtrl.text.trim(),
        ownerOperator: _ownerCtrl.text.trim(),
        offSeasonAddress: _offSeasonCtrl.text.trim(),
        campDirector: _directorCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        campType: _typeCtrl.text.trim(),
        waterSource: _waterCtrl.text.trim(),
        camperCapacity: _capacityCtrl.text.trim(),
        inspectionDate: _toDbDate(_inspectionDate!),
        inspector: _selectedInspectorName,
        inspectorId: _selectedInspectorId,
        currentStep: step,
      ));
      return true;
    } catch (e) {
      debugPrint('❌ Save camp inspection error: $e');
      if (mounted) {
        _showSnack('Could not save the establishment details.',
            isError: true);
      }
      return false;
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _persistAnswer(int itemId) async {
    final id = _inspectionId;
    final a = _answers[itemId];
    if (_completed || id == null || a == null) return;
    try {
      await _vm.saveAnswers([a.toModel(id, itemId)]);
    } catch (e) {
      debugPrint('❌ Save camp answer error: $e');
    }
  }

  Future<void> _saveAllAnswers() async {
    for (final t in _commentTimers.values) {
      t.cancel();
    }
    _commentTimers.clear();
    final id = _inspectionId;
    if (_completed || id == null || _answers.isEmpty) return;
    try {
      await _vm.saveAnswers(
          _answers.entries.map((e) => e.value.toModel(id, e.key)).toList());
    } catch (e) {
      debugPrint('❌ Save camp answers error: $e');
    }
  }

  Future<void> _saveFinal() async {
    final id = _inspectionId;
    if (_completed || id == null) return;
    try {
      await _vm.saveFinal(
          CampFinalModel(inspectionId: id, signature: _signaturePath));
    } catch (e) {
      debugPrint('❌ Save camp signature error: $e');
    }
  }

  // =================================================================
  // Navigation
  // =================================================================

  bool _validateStep(int step) {
    if (step != 0) return true;
    setState(() => _showErrors = true);
    final formOk = _formKey.currentState?.validate() ?? false;
    final inspectorOk = (_selectedInspectorId ?? 0) > 0;
    if (!formOk || !inspectorOk) {
      _showSnack(
        'Please fill Name of Camp, Permit Number, Date of Inspection '
        'and Inspected By to continue.',
        isError: true,
      );
    }
    return formOk && inspectorOk;
  }

  Future<void> _goToStep(int target) async {
    if (target == _currentStep || _isSaving || _isSubmitting) return;
    if (_completed && target != _stepEmail) return;

    if (target > _currentStep) {
      for (var s = _currentStep; s < target; s++) {
        if (!_validateStep(s)) {
          if (s != _currentStep) await _goToStep(s);
          return;
        }
      }
    }
    FocusScope.of(context).unfocus();

    if (_currentStep == _stepForm) await _saveAllAnswers();
    if (_currentStep == _stepFinal) await _saveFinal();
    if (!mounted) return;

    if (_currentStep == 0) {
      final ok = await _saveEstablishment(nextStep: target);
      if (!ok || !mounted) return;
    } else if (_inspectionId != null && target > _maxReachedStep) {
      await _vm.updateStep(_inspectionId!, target);
      if (!mounted) return;
    }

    if (target == _stepEmail && !_completed) _reportFuture = _generateReport();

    setState(() {
      _currentStep = target;
      if (target > _maxReachedStep) _maxReachedStep = target;
    });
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

  Future<bool> _confirmLeave() async {
    if (_completed) return true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Leave inspection?'),
        content: Text(_inspectionId != null
            ? 'Saved details and answers stay in Incomplete inspections. '
                'Unsaved changes on the Establishment tab will be lost.'
            : 'Any information you entered will be lost.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Stay'),
          ),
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

  void _leaveToDashboard() =>
      Navigator.of(context).popUntil((route) => route.isFirst);

  // =================================================================
  // UI
  // =================================================================

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (!await _confirmLeave() || !mounted) return;
        await _saveAllAnswers();
        await _saveFinal();
        if (!mounted) return;
        if (_completed) {
          _leaveToDashboard();
        } else {
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        backgroundColor: _kBackground,
        appBar: _buildAppBar(),
        body: _isLoading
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
        bottomNavigationBar: _isLoading ? null : _buildBottomBar(),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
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
          const Text('Camp Inspection',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 2),
          Text(
            _completed
                ? 'Submitted'
                : _inspectionId != null
                    ? '${_isNew ? 'New' : 'Incomplete'} • $_inspectionId'
                    : (_permitNumberCtrl.text.isNotEmpty
                        ? 'New inspection • ${_permitNumberCtrl.text}'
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
            final isDone = !isActive && (i < _maxReachedStep || _completed);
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
                    constraints: const BoxConstraints(minWidth: 140),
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
      case _stepForm:
        return _buildInspectionFormStep();
      case _stepFinal:
        return _buildFinalSubmitStep();
      default:
        return _buildEmailStep();
    }
  }

  // ---------------- Step 1: Establishment ----------------

  Future<void> _pickDate() async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _inspectionDate ?? now,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 2),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: Theme.of(ctx)
              .colorScheme
              .copyWith(primary: _kPrimary, onPrimary: Colors.white),
        ),
        child: child!,
      ),
    );
    if (picked == null) return;
    setState(() {
      _inspectionDate = picked;
      _dateCtrl.text = _formatDate(picked);
    });
    if (_showErrors) _formKey.currentState?.validate();
  }

  String? _required(String? v, String label) =>
      (v == null || v.trim().isEmpty) ? '$label is required' : null;

  Widget _buildEstablishmentStep() {
    final locked = _lockPermitFields;
    return Form(
      key: _formKey,
      autovalidateMode: _showErrors
          ? AutovalidateMode.onUserInteraction
          : AutovalidateMode.disabled,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          _SectionCard(
            title: 'Camp Details',
            icon: Icons.cabin_outlined,
            subtitle: locked
                ? 'Pre-filled from the permit record'
                : 'Enter the camp details',
            children: [
              _ResponsiveRow(flex: const [2, 1], children: [
                _field(
                  label: 'Name of Camp',
                  controller: _campNameCtrl,
                  required: true,
                  readOnly: locked,
                  validator: (v) => _required(v, 'Name of Camp'),
                ),
                _field(
                  label: 'Permit Number',
                  controller: _permitNumberCtrl,
                  required: true,
                  readOnly: locked,
                  validator: (v) => _required(v, 'Permit Number'),
                ),
              ]),
              _ResponsiveRow(flex: const [1], children: [
                _field(
                    label: 'Address',
                    controller: _addressCtrl,
                    readOnly: locked),
              ]),
              _ResponsiveRow(flex: const [1, 2], children: [
                _field(
                    label: 'Owner / Operator',
                    controller: _ownerCtrl,
                    readOnly: locked),
                _field(
                  label: 'Off Season Address',
                  controller: _offSeasonCtrl,
                  hint: 'Enter off season address',
                ),
              ]),
              _ResponsiveRow(flex: const [1, 1, 1], children: [
                _field(
                    label: 'Camp Director',
                    controller: _directorCtrl,
                    readOnly: locked),
                _field(
                  label: 'Date / Time of Inspection',
                  controller: _dateCtrl,
                  required: true,
                  hint: 'MM/DD/YYYY',
                  prefixIcon: Icons.calendar_month_outlined,
                  onTap: _pickDate,
                  validator: (v) => _required(v, 'Date of Inspection'),
                ),
                _field(
                  label: 'Phone',
                  controller: _phoneCtrl,
                  readOnly: locked,
                  keyboardType: TextInputType.phone,
                ),
              ]),
              _ResponsiveRow(flex: const [1, 1, 1], children: [
                _field(
                    label: 'Type of Camp',
                    controller: _typeCtrl,
                    readOnly: locked),
                _field(
                    label: 'Water Source',
                    controller: _waterCtrl,
                    readOnly: locked),
                _field(
                  label: 'Camper Capacity',
                  controller: _capacityCtrl,
                  readOnly: locked,
                  keyboardType: TextInputType.number,
                ),
              ]),
              _ResponsiveRow(flex: const [1, 2], children: [
                _inspectorDropdown(),
                const SizedBox.shrink(),
              ]),
            ],
          ),
        ],
      ),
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

  Widget _inspectorDropdown() {
    final value = _inspectorList.any((i) => i.id == _selectedInspectorId)
        ? _selectedInspectorId
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _FieldLabel(label: 'Inspected By', required: true),
        const SizedBox(height: 6),
        DropdownButtonFormField<int>(
          key: ValueKey('inspector_${value ?? 'none'}'),
          value: value,
          isExpanded: true,
          icon: const Icon(Icons.keyboard_arrow_down, color: _kPrimary),
          validator: (v) =>
              (v == null || v <= 0) ? 'Inspected By is required' : null,
          autovalidateMode: _showErrors
              ? AutovalidateMode.always
              : AutovalidateMode.disabled,
          decoration: _inputDecoration(
            hint: _inspectorList.isEmpty
                ? 'No inspectors – sync on the Dashboard'
                : 'Select inspector',
            prefixIcon: Icons.badge_outlined,
          ),
          items: _inspectorList
              .map((i) => DropdownMenuItem<int>(
                    value: i.id,
                    child: Text(i.fullName,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14)),
                  ))
              .toList(),
          onChanged: (id) => setState(() => _selectedInspectorId = id),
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
    );
  }

  // ---------------- Step 2: Inspection Form ----------------

  _ItemAnswer _answerFor(int itemId) =>
      _answers.putIfAbsent(itemId, () => _ItemAnswer());

  TextEditingController _commentFor(int itemId) =>
      _commentCtrls.putIfAbsent(itemId, () {
        final c = TextEditingController(text: _answers[itemId]?.comment ?? '');
        c.addListener(() {
          final a = _answerFor(itemId);
          if (a.comment == c.text) return;
          a.comment = c.text;
          _commentTimers[itemId]?.cancel();
          _commentTimers[itemId] = Timer(
              const Duration(milliseconds: 600), () => _persistAnswer(itemId));
        });
        return c;
      });

  int _answeredIn(Iterable<CampItemModel> items) =>
      items.where((i) => _answers[i.id]?.result != null).length;

  /// Yes / No / N/A: one choice, tap again to clear.
  void _onResultTap(int itemId, String code) {
    final a = _answerFor(itemId);
    setState(() => a.result = a.result == code ? null : code);
    _persistAnswer(itemId);
  }

  void _selectSection(int i) {
    if (i == _sectionIndex) return;
    setState(() => _sectionIndex = i);
    if (_itemsScrollCtrl.hasClients) _itemsScrollCtrl.jumpTo(0);
  }

  Widget _buildInspectionFormStep() {
    if (_checklist.isEmpty) {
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
                    'Camp sections and items have not been downloaded yet.\n'
                    'Go back to the Dashboard with internet to sync them.',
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
    final section = _checklist[_sectionIndex.clamp(0, _checklist.length - 1)];
    return Column(
      children: [
        _buildSectionTabs(),
        Expanded(
          child: ListView.builder(
            key: PageStorageKey('camp_items_$_sectionIndex'),
            controller: _itemsScrollCtrl,
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
            itemCount: section.items.length,
            itemBuilder: (_, i) {
              final item = section.items[i];
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // "Camp Director:" above the first item of a group
                    if (section.startsGroup(i))
                      _buildGroupTitle(item.itemGroupName),
                    _buildItemCard(item),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSectionTabs() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: List.generate(_checklist.length, (i) {
            final s = _checklist[i];
            final active = i == _sectionIndex;
            final done = _answeredIn(s.items);
            final total = s.itemCount;
            final complete = total > 0 && done == total;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Material(
                color: active ? _kPrimary : const Color(0xFFF0F5FC),
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _selectSection(i),
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 260),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          s.section.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: active ? Colors.white : _kPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          if (complete) ...[
                            Icon(Icons.check_circle,
                                size: 13,
                                color: active ? Colors.white : _kSuccess),
                            const SizedBox(width: 4),
                          ],
                          Text(
                            '$done / $total answered',
                            style: TextStyle(
                              fontSize: 11,
                              color: active ? Colors.white70 : _kTextMuted,
                            ),
                          ),
                        ]),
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

  /// item_group_name ("Camp Director:") above its first item
  Widget _buildGroupTitle(String name) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 6, 4, 10),
        child: Text(
          name.trim(),
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: _kTextDark,
          ),
        ),
      );

  Widget _buildItemCard(CampItemModel item) {
    final a = _answers[item.id];
    final isNo = a?.result == CampAnswerModel.no;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: isNo ? _kError.withOpacity(0.5) : const Color(0xFFE3EAF3)),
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
            color: _kItemHeader,
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Text.rich(
              TextSpan(children: [
                if (item.code.isNotEmpty)
                  TextSpan(
                    text: '${item.code}  ',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                TextSpan(text: item.name),
              ]),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                height: 1.3,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: LayoutBuilder(builder: (context, c) {
              final wide = c.maxWidth >= 620;
              final buttons = _buildResultButtons(item.id, a);
              final photos = _buildPhotoSlots(item.id);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        buttons,
                        const SizedBox(width: 24),
                        Expanded(child: photos),
                      ],
                    )
                  else ...[
                    buttons,
                    const SizedBox(height: 12),
                    photos,
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: _commentFor(item.id),
                    minLines: 2,
                    maxLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    style: const TextStyle(fontSize: 14, color: _kTextDark),
                    decoration: _inputDecoration(hint: 'Comments..'),
                  ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildResultButtons(int itemId, _ItemAnswer? a) {
    const options = [
      (CampAnswerModel.yes, 'Yes', _kSuccess),
      (CampAnswerModel.no, 'No', _kError),
      (CampAnswerModel.na, 'N/A', _kNaGrey),
    ];
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: options.map((o) {
        final (code, label, color) = o;
        final selected = a?.result == code;
        return SizedBox(
          height: 38,
          child: Material(
            color: selected ? color : Colors.white,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _onResultTap(itemId, code),
              child: Container(
                constraints: const BoxConstraints(minWidth: 52),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: selected ? color : const Color(0xFFD5DCE5)),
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
      }).toList(),
    );
  }

  // ---------------- Photos ----------------

  Future<void> _pickPhoto(int itemId, int slot, ImageSource source) async {
    final inspectionId = _inspectionId;
    if (inspectionId == null) {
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
      final rel = await _vm.storePhoto(
        inspectionId: inspectionId,
        itemId: itemId,
        slot: slot,
        sourcePath: file.path,
      );
      final a = _answerFor(itemId);
      final old = a.photos[slot];
      a.photos[slot] = rel;
      if (mounted) setState(() {});
      await _persistAnswer(itemId);
      await _vm.deleteFile(old);
    } catch (e) {
      debugPrint('❌ Camp pick photo error: $e');
      if (mounted) _showSnack('Could not add the photo.', isError: true);
    }
  }

  Future<void> _removePhoto(int itemId, int slot) async {
    final a = _answerFor(itemId);
    final old = a.photos[slot];
    setState(() => a.photos[slot] = null);
    await _persistAnswer(itemId);
    await _vm.deleteFile(old);
  }

  void _viewPhoto(String path) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Stack(children: [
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
        ]),
      ),
    );
  }

  Widget _buildPhotoSlots(int itemId) {
    final photos = _answers[itemId]?.photos;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: List.generate(_kPhotoSlots, (slot) {
        final rel = photos?[slot];
        if (rel != null) {
          final full = _abs(rel);
          return Stack(
            clipBehavior: Clip.none,
            children: [
              GestureDetector(
                onTap: () => _viewPhoto(full),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.file(
                    File(full),
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      width: 64,
                      height: 64,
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
                  onTap: () => _removePhoto(itemId, slot),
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
          width: 64,
          height: 64,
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

  Widget _photoButton(IconData icon, String tooltip, VoidCallback onTap) =>
      Expanded(
        child: Tooltip(
          message: tooltip,
          child: InkWell(
            onTap: onTap,
            child: Center(child: Icon(icon, size: 19, color: _kPrimary)),
          ),
        ),
      );

  // ---------------- Step 3: Final Submit (signature only) ----------------

  Future<void> _onSigned(Uint8List png) async {
    final id = _inspectionId;
    if (id == null) return;
    try {
      final rel = await _vm.storeSignature(inspectionId: id, bytes: png);
      final old = _signaturePath;
      setState(() => _signaturePath = rel);
      await _saveFinal();
      if (old != null && old != rel) await _vm.deleteFile(old);
    } catch (e) {
      debugPrint('❌ Save camp signature error: $e');
      if (mounted) _showSnack('Could not save the signature.', isError: true);
    }
  }

  Future<void> _onSignatureCleared() async {
    final old = _signaturePath;
    setState(() => _signaturePath = null);
    await _saveFinal();
    await _vm.deleteFile(old);
  }

  Widget _buildFinalSubmitStep() {
    final missing = _finalShowErrors && _signaturePath == null;
    final total = _checklist.fold<int>(0, (s, n) => s + n.itemCount);
    final done = _checklist.fold<int>(0, (s, n) => s + _answeredIn(n.items));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        _SectionCard(
          title: 'Summary',
          icon: Icons.fact_check_outlined,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: total == 0 ? 0 : done / total,
                      minHeight: 8,
                      backgroundColor: const Color(0xFFE8F1FC),
                      color: done == total && total > 0
                          ? _kSuccess
                          : _kPrimaryLight,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text('$done / $total answered',
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, color: _kPrimary)),
              ]),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _SectionCard(
          title: 'Signature',
          icon: Icons.draw_outlined,
          subtitle: 'Required to submit the inspection',
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _FieldLabel(label: 'Signature:', required: true),
                  const SizedBox(height: 10),
                  SignaturePad(
                    key: const ValueKey('camp_signature'),
                    imagePath:
                        _signaturePath == null ? null : _abs(_signaturePath!),
                    onSigned: _onSigned,
                    onCleared: _onSignatureCleared,
                  ),
                  if (missing)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text('Signature is required',
                          style: TextStyle(color: _kError, fontSize: 12)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ---------------- Submit ----------------

  void _logPayload(String title, Object? body) {
    if (!kDebugMode) return;
    Object? shorten(Object? v) {
      if (v is Map) return {for (final e in v.entries) '${e.key}': shorten(e.value)};
      if (v is List) return v.map(shorten).toList();
      if (v is String && v.length > 200) return '<base64 ${v.length} chars>';
      return v;
    }

    try {
      final pretty = const JsonEncoder.withIndent('  ').convert(shorten(body));
      developer.log(pretty, name: title);
      debugPrint('📤 $title');
      for (var i = 0; i < pretty.length; i += 800) {
        debugPrint(pretty.substring(i, (i + 800).clamp(0, pretty.length)));
      }
    } catch (_) {}
  }

  Future<void> _onSubmit() async {
    if (_isSubmitting) return;
    FocusScope.of(context).unfocus();

    if (_signaturePath == null) {
      setState(() => _finalShowErrors = true);
      _showSnack('Please sign before submitting.', isError: true);
      return;
    }
    final id = _inspectionId;
    if (id == null) {
      _showSnack('Inspection not saved yet.', isError: true);
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await _saveAllAnswers();
      await _saveFinal();

      // 1. /camp/inspection → 2. /camp/inspection-item → local data deleted
      final outcome = await _vm.submit(id, log: _logPayload);
      if (!mounted) return;

      if (!outcome.success) {
        _showSnack(outcome.message, isError: true);
        return;
      }

      // ---- Both APIs succeeded → back to the Dashboard ----
      _completed = true; // dispose() must not save the deleted rows again
      for (final t in _commentTimers.values) {
        t.cancel();
      }
      _commentTimers.clear();

      _showSnack(outcome.message, success: true); // shown on the Dashboard
      _leaveToDashboard();
    } catch (e, st) {
      debugPrint('❌ Camp submit error: $e\n$st');
      if (mounted) _showSnack('Could not submit the inspection.', isError: true);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  // ---------------- Step 4: Email (PDF) ----------------

  String _reportFileName() {
    final name = _campNameCtrl.text
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return '${name.isEmpty ? 'Camp_Inspection' : name}.pdf';
  }

  Future<Uint8List?> _readAbs(String? rel) async {
    if (rel == null) return null;
    try {
      final f = File(_abs(rel));
      return await f.exists() ? await f.readAsBytes() : null;
    } catch (_) {
      return null;
    }
  }

  /// Photo file → JPEG bytes for the PDF (any format, incl. HEIC, is
  /// converted; big photos are shrunk so the PDF stays small and fast).
  Future<Uint8List?> _photoForPdf(String? rel) async {
    if (rel == null || rel.isEmpty) return null;
    final path = _abs(rel);
    if (!File(path).existsSync()) {
      debugPrint('⚠️ PDF photo missing on device: $path');
      return null;
    }
    try {
      final jpg = await FlutterImageCompress.compressWithFile(
        path,
        minWidth: 900,
        minHeight: 900,
        quality: 70,
        format: CompressFormat.jpeg,
      );
      if (jpg != null && jpg.isNotEmpty) return jpg;
    } catch (e) {
      debugPrint('⚠️ PDF photo compress error: $e');
    }
    return _readAbs(rel); // fallback: original file
  }

  Future<Uint8List> _generateReport() async {
    Uint8List? logo;
    try {
      logo = (await rootBundle.load(_kReportLogoAsset)).buffer.asUint8List();
    } catch (_) {
      logo = null; // asset missing → report without logo
    }

    // ---- Answers + their photos (read from the saved files) ----
    final answers = <int, CampReportAnswer>{};
    var photoCount = 0;
    for (final e in _answers.entries) {
      final photos = <Uint8List>[];
      for (final rel in e.value.photos) {
        final bytes = await _photoForPdf(rel);
        if (bytes != null) photos.add(bytes);
      }
      photoCount += photos.length;
      answers[e.key] = CampReportAnswer(
        result: e.value.result,
        comment: e.value.comment.trim(),
        photos: photos, // printed on the "INSPECTION PHOTOS" page(s)
      );
    }
    debugPrint('🖼️ Camp PDF: $photoCount photo(s) added');

    final d = _inspectionDate;
    return CampReportPdf.build(CampReportData(
      campName: _campNameCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
      ownerOperator: _ownerCtrl.text.trim(),
      offSeasonAddress: _offSeasonCtrl.text.trim(),
      campDirector: _directorCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      inspectionDate: d == null
          ? ''
          : '${d.month.toString().padLeft(2, '0')}-'
              '${d.day.toString().padLeft(2, '0')}-${d.year}',
      campType: _typeCtrl.text.trim(),
      waterSource: _waterCtrl.text.trim(),
      camperCapacity: _capacityCtrl.text.trim(),
      inspectedBy: _selectedInspectorName,
      checklist: _checklist,
      answers: answers,
      signature: await _readAbs(_signaturePath),
      logo: logo,
    ));
  }

  Future<void> _emailReport() async {
    try {
      final bytes = await (_reportFuture ??= _generateReport());
      await Printing.sharePdf(
        bytes: bytes,
        filename: _reportFileName(),
        subject: 'Camp Inspection Report - ${_campNameCtrl.text.trim()}',
      );
    } catch (e) {
      debugPrint('❌ Share camp report error: $e');
      if (mounted) _showSnack('Could not open the PDF.', isError: true);
    }
  }

  Widget _buildEmailStep() {
    final future = _reportFuture ??= _generateReport();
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

  // ---------------- Bottom bar ----------------

  Widget _buildBottomBar() {
    final isFirst = _currentStep == 0;
    final isEmail = _currentStep == _stepEmail;
    final isFinal = _currentStep == _stepFinal;

    final VoidCallback? primary = _isSubmitting
        ? null
        : isEmail
            ? _emailReport
            : isFinal
                ? _onSubmit
                : () => _goToStep(_currentStep + 1);

    final String label = _isSubmitting
        ? 'Submitting...'
        : isEmail
            ? 'Email PDF'
            : isFinal
                ? 'Submit'
                : 'Next: ${_steps[_currentStep + 1]}';

    final IconData icon = isEmail
        ? Icons.email_outlined
        : isFinal
            ? Icons.check_circle_outline
            : Icons.arrow_forward;

    final showBack = !isFirst && !_completed;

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
              if (showBack || _completed)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isSubmitting
                        ? null
                        : _completed
                            ? _leaveToDashboard
                            : () => _goToStep(_currentStep - 1),
                    icon: Icon(_completed ? Icons.home_outlined : Icons.arrow_back),
                    label: Text(_completed ? 'Done' : 'Back'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _kPrimary,
                      side: const BorderSide(color: _kPrimary),
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              if (showBack || _completed) const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: primary,
                  icon: _isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : Icon(icon),
                  label: Text(label),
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

// =================================================================
// Reusable widgets
// =================================================================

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
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Color(0xFFEEF2F7))),
            ),
            child: Row(children: [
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
            ]),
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

/// Side-by-side on tablets, stacked on phones.
class _ResponsiveRow extends StatelessWidget {
  final List<Widget> children;
  final List<int> flex;

  const _ResponsiveRow({required this.children, required this.flex});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < 640) {
        return Column(
          children: [
            for (final w in children)
              if (w is! SizedBox)
                Padding(padding: const EdgeInsets.only(bottom: 14), child: w),
          ],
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
        text: label.toUpperCase(),
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: _kTextDark,
          letterSpacing: 0.2,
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

/// What the inspector entered for one item (photos = RELATIVE paths).
class _ItemAnswer {
  String? result;
  String comment = '';
  final List<String?> photos = List<String?>.filled(_kPhotoSlots, null);

  _ItemAnswer();

  factory _ItemAnswer.fromModel(
      CampAnswerModel m, String Function(String rel) abs) {
    final a = _ItemAnswer()
      ..result = m.result
      ..comment = m.comment;
    for (var i = 0; i < _kPhotoSlots && i < m.photos.length; i++) {
      final rel = m.photos[i];
      // Skip photos whose file was removed from the device
      a.photos[i] = (rel != null && File(abs(rel)).existsSync()) ? rel : null;
    }
    return a;
  }

  CampAnswerModel toModel(String inspectionId, int itemId) => CampAnswerModel(
        inspectionId: inspectionId,
        itemId: itemId,
        result: result,
        comment: comment,
        photos: List<String?>.from(photos),
      );
}



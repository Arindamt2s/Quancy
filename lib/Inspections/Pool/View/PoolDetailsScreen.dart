import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import 'package:quincy/API/PoolAnswerReposiratory.dart';
import 'package:quincy/API/PoolReposiratory.dart';
import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/HTTPS/apiConstants.dart';
import 'package:quincy/Inspections/Pool/Model/PoolFinalSubmitModel.dart';
import 'package:quincy/Inspections/Pool/Model/PoolInspectionAnswerModel.dart';
import 'package:quincy/Inspections/Pool/Model/PoolInspectionModel.dart';
import 'package:quincy/Inspections/Pool/Model/PoolItemModel.dart';
import 'package:quincy/Inspections/Pool/Model/PoolPermitModel.dart';
import 'package:quincy/Inspections/Pool/Model/PoolSubmitModels.dart';
import 'package:quincy/Inspections/Pool/ViewModel/PoolChecklistViewModel.dart';
import 'package:quincy/Inspections/Pool/ViewModel/PoolInspectionViewModel.dart';
import 'package:quincy/Inspector/Model/InspectorModel.dart';
import 'package:quincy/Inspector/ViewModel/InspectorViewModel.dart';
import 'package:quincy/Login/ViewModel/LoginViewModel.dart';
import 'package:quincy/PDF/PoolReportPdf.dart';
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

/// Photos allowed per item
const _kPhotoSlots = PoolInspectionAnswerModel.photoSlots;

// The database keeps file paths. Only the copy sent to the server is
// compressed and base64 encoded.
const _kUploadPhotoMaxSide = 1024;
const _kUploadPhotoQuality = 55;
const _kUploadSignWidth = 600;
const _kUploadSignHeight = 300;

/// true → print the full base64 of photos / signatures (very long!).
const _kLogFullBase64 = false;

/// Where the inspection was started from.
enum PoolInspectionEntryMode { newInspection, incomplete }

class PoolDetailsScreen extends StatefulWidget {
  final PoolInspectionEntryMode mode;

  /// Permit to pre-fill from (new inspection).
  final PoolPermitModel? permit;
  final int? permitId;

  /// Saved inspection to resume (incomplete inspection).
  final String? inspectionId;

  /// Tab to open after loading (0 = Establishment … 3 = Email / PDF).
  final int initialStep;

  const PoolDetailsScreen({
    super.key,
    required this.mode,
    this.permit,
    this.permitId,
    this.inspectionId,
    this.initialStep = 0,
  });

  @override
  State<PoolDetailsScreen> createState() => _PoolDetailsScreenState();
}

class _PoolDetailsScreenState extends State<PoolDetailsScreen> {
  static const _steps = [
    'Establishment',
    'Inspection Form',
    'Final Submit',
    'Email',
  ];

  final _establishmentFormKey = GlobalKey<FormState>();
  final ScrollController _stepScrollCtrl = ScrollController();

  int _currentStep = 0;
  int _maxReachedStep = 0;
  bool _isLoading = true;
  bool _showErrors = false;

  // ---- Establishment fields ----
  final _poolNameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _permitNumberCtrl = TextEditingController();
  final _poolTypeCtrl = TextEditingController();
  final _ownerCtrl = TextEditingController();
  final _ownerAddressCtrl = TextEditingController();
  final _inspectionDateCtrl = TextEditingController();
  final _capacityCtrl = TextEditingController();
  final _treatmentCtrl = TextEditingController();
  final _batherLoadCtrl = TextEditingController();
  final _lifeguardsCtrl = TextEditingController();
  final _waterSourceCtrl = TextEditingController();

  /// Fields filled from the permit stay read-only. Empty ones can be typed,
  /// because 13 permits have no pool type and it is required.
  final Set<TextEditingController> _lockedCtrls = {};

  DateTime? _inspectionDate;

  List<InspectorModel> _inspectorList = [];
  int? _selectedInspectorId;

  InspectorModel? get _selectedInspector {
    for (final i in _inspectorList) {
      if (i.id == _selectedInspectorId) return i;
    }
    return null;
  }

  String get _selectedInspectorName => _selectedInspector?.fullName ?? '';

  PoolPermitModel? _permit;
  String? _inspectionId;
  int? _userId;
  int? _permitId;
  bool _isSaving = false;

  final PoolInspectionViewModel _inspectionVM = PoolInspectionViewModel();
  final PoolRepository _apiRepo = PoolRepository();
  final PoolAnswerRepository _answerRepo = PoolAnswerRepository();
  bool _isSubmitting = false;

  /// Id from POST /pool/inspection. Saved in the DB, so a retry
  /// does not create the inspection twice.
  int? _serverInspectionId;

  /// True once submitted and deleted locally: nothing may be saved back.
  bool _completed = false;

  // ---- Inspection Form ----
  List<PoolItemModel> _checklist = [];
  final Map<int, _ItemAnswer> _answers = {};
  final Map<int, TextEditingController> _commentCtrls = {};
  final Map<int, TextEditingController> _readingCtrls = {};
  final Map<int, Timer> _commentTimers = {};
  final ImagePicker _picker = ImagePicker();

  // ---- Final Submit ----
  String? _operatorSignaturePath;
  String? _inspectorSignaturePath;
  final _operatorNameCtrl = TextEditingController();
  final _inspectorNameCtrl = TextEditingController();
  final _finalCommentCtrl = TextEditingController();
  Timer? _finalSaveTimer;
  bool _finalShowErrors = false;

  // ---- Email ----
  Future<Uint8List>? _reportFuture;

  bool get _isNew => widget.mode == PoolInspectionEntryMode.newInspection;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
  }

  @override
  void dispose() {
    // Values are read before the controllers are disposed.
    _saveAllAnswers();
    _saveFinal();

    for (final c in [
      _poolNameCtrl,
      _addressCtrl,
      _permitNumberCtrl,
      _poolTypeCtrl,
      _ownerCtrl,
      _ownerAddressCtrl,
      _inspectionDateCtrl,
      _capacityCtrl,
      _treatmentCtrl,
      _batherLoadCtrl,
      _lifeguardsCtrl,
      _waterSourceCtrl,
      _operatorNameCtrl,
      _inspectorNameCtrl,
      _finalCommentCtrl,
      ..._commentCtrls.values,
      ..._readingCtrls.values,
    ]) {
      c.dispose();
    }
    _stepScrollCtrl.dispose();
    _inspectionVM.dispose();
    super.dispose();
  }

  // ---------------- Data ----------------

  Future<void> _loadData() async {
    LoginViewModel? loginVM;
    try {
      loginVM = Provider.of<LoginViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      loginVM = null;
    }
    final user = loginVM?.user ?? await DBManager.instance.getLoggedInUser();
    if (!mounted) return;
    _userId = user?.id ?? await _inspectionVM.getLoggedInUserId();

    await _loadInspectors(
      userId: _userId,
      firstName: user?.firstName ?? '',
      lastName: user?.lastName ?? '',
    );
    if (!mounted) return;

    if (_isNew && (widget.permit != null || widget.permitId != null)) {
      final permit = widget.permit ??
          await _inspectionVM.getPermitById(widget.permitId!);
      if (!mounted) return;
      if (permit != null) _applyPermit(permit);
    } else if (!_isNew && widget.inspectionId != null) {
      final saved = await _inspectionVM.getById(widget.inspectionId!);
      if (!mounted) return;
      if (saved != null) _applySaved(saved);
    }

    _checklist = await _loadChecklist();

    if (_inspectionId != null) {
      try {
        final saved = await _answerRepo.loadAnswers(_inspectionId!);
        _answers
          ..clear()
          ..addAll(saved.map(
              (itemId, m) => MapEntry(itemId, _ItemAnswer.fromModel(m))));
      } catch (e) {
        debugPrint('❌ Load answers error: $e');
      }

      try {
        final f = await _answerRepo.loadFinalSubmit(_inspectionId!);
        if (f != null) _applyFinal(f);
      } catch (e) {
        debugPrint('❌ Load final submit error: $e');
      }
    }

    // The inspector name defaults to the selected inspector.
    if (_inspectorNameCtrl.text.trim().isEmpty) {
      _inspectorNameCtrl.text = _selectedInspectorName;
    }

    _finalCommentCtrl.addListener(_scheduleFinalSave);
    _operatorNameCtrl.addListener(_scheduleFinalSave);
    _inspectorNameCtrl.addListener(_scheduleFinalSave);

    if (mounted) setState(() => _isLoading = false);

    if (widget.initialStep > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _goToStep(widget.initialStep.clamp(0, _steps.length - 1));
      });
    }
  }

  Future<List<PoolItemModel>> _loadChecklist() async {
    final vm = PoolChecklistViewModel();
    try {
      var tree = await vm.loadTree();
      // Nothing saved yet → try to download it now (needs internet).
      if (tree.isEmpty && await vm.sync()) tree = vm.tree;
      return tree;
    } catch (e) {
      debugPrint('❌ Load Pool checklist error: $e');
      return [];
    } finally {
      vm.dispose();
    }
  }

  void _setPermitField(TextEditingController ctrl, String? value) {
    final text = value?.trim() ?? '';
    ctrl.text = text;
    if (text.isEmpty) {
      _lockedCtrls.remove(ctrl);
    } else {
      _lockedCtrls.add(ctrl);
    }
  }

  void _applyPermit(PoolPermitModel permit) {
    _permit = permit;
    _permitId = permit.id;
    _setPermitField(_poolNameCtrl, permit.businessName);
    _setPermitField(_addressCtrl, permit.businessAddress);
    _setPermitField(_permitNumberCtrl, permit.permitNumber);
    _setPermitField(_poolTypeCtrl, permit.establishmentType);
    _setPermitField(_ownerCtrl, permit.ownerName);
    _setPermitField(_ownerAddressCtrl, permit.businessAddress);
    _setPermitField(_capacityCtrl, permit.maximumPoolCapacity);
    _setPermitField(_treatmentCtrl, permit.disinfectionMethod);
    _setPermitField(_waterSourceCtrl, permit.sourceOfWater);
  }

  void _applySaved(PoolInspectionModel saved) {
    _inspectionId = saved.inspectionId;
    _permitId = saved.permitId;
    _serverInspectionId = saved.serverInspectionId;

    void fill(TextEditingController c, String v) {
      if (saved.permitId != null) {
        _setPermitField(c, v);
      } else {
        c.text = v;
      }
    }

    fill(_poolNameCtrl, saved.businessName);
    fill(_addressCtrl, saved.address);
    fill(_permitNumberCtrl, saved.permitNumber);
    fill(_poolTypeCtrl, saved.poolType);
    fill(_ownerCtrl, saved.ownerName);
    fill(_ownerAddressCtrl, saved.ownerAddress);
    fill(_capacityCtrl, saved.poolCapacity);
    fill(_treatmentCtrl, saved.treatmentMethod);
    fill(_waterSourceCtrl, saved.waterSource);
    _batherLoadCtrl.text = saved.batherLoad;
    _lifeguardsCtrl.text = saved.lifeguards;

    _inspectionDate = DateTime.tryParse(saved.inspectionDate);
    if (_inspectionDate != null) {
      _inspectionDateCtrl.text = _formatDate(_inspectionDate!);
    }
    _restoreInspector(id: saved.inspectorId, name: saved.inspector);
    _maxReachedStep = saved.currentStep.clamp(0, _steps.length - 1);
  }

  // ---------------- Save ----------------

  String _toDbDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<bool> _saveEstablishment({required int nextStep}) async {
    if (_userId == null) {
      _showSnack('No logged-in user found. Please log in again.',
          isError: true);
      return false;
    }

    _inspectionId ??= PoolInspectionModel.generateId(_userId!);
    final step = nextStep > _maxReachedStep ? nextStep : _maxReachedStep;

    final inspection = PoolInspectionModel(
      inspectionId: _inspectionId!,
      userId: _userId!,
      permitId: _permitId,
      businessName: _poolNameCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
      permitNumber: _permitNumberCtrl.text.trim(),
      poolType: _poolTypeCtrl.text.trim(),
      ownerName: _ownerCtrl.text.trim(),
      ownerAddress: _ownerAddressCtrl.text.trim(),
      inspectionDate: _toDbDate(_inspectionDate!),
      poolCapacity: _capacityCtrl.text.trim(),
      treatmentMethod: _treatmentCtrl.text.trim(),
      batherLoad: _batherLoadCtrl.text.trim(),
      lifeguards: _lifeguardsCtrl.text.trim(),
      waterSource: _waterSourceCtrl.text.trim(),
      inspector: _selectedInspectorName,
      inspectorId: _realInspectorId,
      currentStep: step,
    );

    setState(() => _isSaving = true);
    try {
      await _inspectionVM.saveEstablishment(inspection);
      return true;
    } catch (e) {
      debugPrint('❌ Save inspection error: $e');
      if (mounted) {
        _showSnack('Could not save establishment details.', isError: true);
      }
      return false;
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _persistAnswer(int itemId) async {
    if (_completed) return;
    final id = _inspectionId;
    final a = _answers[itemId];
    if (id == null || a == null) return;
    try {
      await _answerRepo.saveAnswer(a.toModel(id, itemId));
    } catch (e) {
      debugPrint('❌ Save answer error: $e');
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
      await _answerRepo.saveAnswers(
        _answers.entries.map((e) => e.value.toModel(id, e.key)).toList(),
      );
    } catch (e) {
      debugPrint('❌ Save answers error: $e');
    }
  }

  void _applyFinal(PoolFinalSubmitModel f) {
    String? existing(String? path) =>
        (path != null && File(path).existsSync()) ? path : null;
    _operatorSignaturePath = existing(f.operatorSignature);
    _inspectorSignaturePath = existing(f.inspectorSignature);
    _operatorNameCtrl.text = f.operatorName;
    _inspectorNameCtrl.text = f.inspectorName;
    _finalCommentCtrl.text = f.finalComment;
  }

  /// Read synchronously, so it is safe in dispose.
  PoolFinalSubmitModel? _finalSnapshot() {
    final id = _inspectionId;
    if (id == null) return null;
    return PoolFinalSubmitModel(
      inspectionId: id,
      operatorSignature: _operatorSignaturePath,
      operatorName: _operatorNameCtrl.text.trim(),
      inspectorSignature: _inspectorSignaturePath,
      inspectorName: _inspectorNameCtrl.text.trim(),
      finalComment: _finalCommentCtrl.text.trim(),
    );
  }

  Future<void> _saveFinal() async {
    _finalSaveTimer?.cancel();
    _finalSaveTimer = null;
    if (_completed) return;
    final data = _finalSnapshot();
    if (data == null) return;
    try {
      await _answerRepo.saveFinalSubmit(data);
    } catch (e) {
      debugPrint('❌ Save final submit error: $e');
    }
  }

  void _scheduleFinalSave() {
    _finalSaveTimer?.cancel();
    _finalSaveTimer = Timer(const Duration(milliseconds: 600), _saveFinal);
  }

  // ---------------- Pickers ----------------

  String _formatDate(DateTime d) => '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}-${d.year}';

  ThemeData _pickerTheme(BuildContext ctx) => Theme.of(ctx).copyWith(
        colorScheme: Theme.of(ctx).colorScheme.copyWith(
              primary: _kPrimary,
              onPrimary: Colors.white,
            ),
      );

  Future<void> _pickDate() async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _inspectionDate ?? now,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 2),
      builder: (ctx, child) => Theme(data: _pickerTheme(ctx), child: child!),
    );
    if (picked == null) return;
    setState(() {
      _inspectionDate = picked;
      _inspectionDateCtrl.text = _formatDate(picked);
    });
    _revalidate();
  }

  void _revalidate() {
    if (_showErrors) _establishmentFormKey.currentState?.validate();
  }

  // ---------------- Validation ----------------

  String? _required(String? v, String label) =>
      (v == null || v.trim().isEmpty) ? '$label is required' : null;

  bool _validateStep(int step) {
    if (step != 0) return true;
    setState(() => _showErrors = true);
    final formOk = _establishmentFormKey.currentState?.validate() ?? false;
    final inspectorOk = _realInspectorId != null;
    if (!formOk || !inspectorOk) {
      _showSnack(
        'Please fill the required fields and select the Inspector to continue.',
        isError: true,
      );
    }
    return formOk && inspectorOk;
  }

  // ---------------- Step navigation ----------------

  Future<void> _goToStep(int target) async {
    if (target == _currentStep || _isSaving) return;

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

    if (_currentStep == 1) {
      await _saveAllAnswers();
      if (!mounted) return;
    }
    if (_currentStep == 2) {
      await _saveFinal();
      if (!mounted) return;
    }

    if (_currentStep == 0) {
      final saved = await _saveEstablishment(nextStep: target);
      if (!saved || !mounted) return;
    } else if (_inspectionId != null && target > _maxReachedStep) {
      await _inspectionVM.updateStep(_inspectionId!, target);
      if (!mounted) return;
    }

    // Opening the Email tab → build the report from the saved data
    if (target == 3) _reportFuture = _generateReport();

    setState(() {
      _currentStep = target;
      if (target > _maxReachedStep) _maxReachedStep = target;
    });
    _scrollStepIntoView(target);
  }

  void _scrollStepIntoView(int step) {
    if (!_stepScrollCtrl.hasClients) return;
    final max = _stepScrollCtrl.position.maxScrollExtent;
    final target = (max / (_steps.length - 1)) * step;
    _stepScrollCtrl.animateTo(
      target.clamp(0, max),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          behavior: SnackBarBehavior.floating,
          backgroundColor: isError ? _kError : _kPrimary,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
  }

  Future<bool> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Leave inspection?'),
        content: Text(
          _inspectionId != null
              ? 'Saved details and checklist answers stay in Incomplete '
                  'inspections. Unsaved changes on the Establishment tab '
                  'will be lost.'
              : 'Any information you entered will be lost.',
        ),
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


  // ---------------- UI ----------------

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (!await _confirmLeave() || !mounted) return;
        await _saveAllAnswers();
        await _saveFinal();
        if (mounted) Navigator.pop(context);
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
    final number = _permit?.permitNumber ?? '';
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
          const Text(
            'Pool Inspection',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 2),
          Text(
            _inspectionId != null
                ? '${_isNew ? 'New' : 'Incomplete'} • $_inspectionId'
                : (number.isNotEmpty
                    ? 'New inspection • $number'
                    : 'New inspection'),
            style: const TextStyle(fontSize: 12, color: Colors.white70),
          ),
        ],
      ),
    );
  }

  // ---------- Step header ----------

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
            final isDone = !isActive && i < _maxReachedStep;

            return Padding(
              padding: EdgeInsets.only(right: i == _steps.length - 1 ? 0 : 8),
              child: Material(
                color: isActive ? _kPrimary : _kStepInactive,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _goToStep(i),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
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
                          child: isDone && !isActive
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

  // ---------- Step 1: Establishment ----------

  Widget _permitField(
    String label,
    TextEditingController controller, {
    bool required = false,
  }) =>
      _field(
        label: label,
        controller: controller,
        required: required,
        readOnly: _lockedCtrls.contains(controller),
        validator: required ? (v) => _required(v, label) : null,
      );

  Widget _buildEstablishmentStep() {
    return Form(
      key: _establishmentFormKey,
      autovalidateMode: _showErrors
          ? AutovalidateMode.onUserInteraction
          : AutovalidateMode.disabled,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          _SectionCard(
            title: 'Establishment Details',
            icon: Icons.pool,
            subtitle: _lockedCtrls.isNotEmpty
                ? 'Pre-filled from the permit record'
                : 'Enter the pool details',
            children: [
              _ResponsiveRow(flex: const [5, 7], children: [
                _permitField('Name of Pool', _poolNameCtrl, required: true),
                _permitField('Address', _addressCtrl),
              ]),
              _ResponsiveRow(flex: const [1, 1, 2], children: [
                _permitField('Permit Number', _permitNumberCtrl,
                    required: true),
                _permitField('Type of Pool', _poolTypeCtrl, required: true),
                _permitField('Owner Name', _ownerCtrl),
              ]),
              _ResponsiveRow(flex: const [1], children: [
                _permitField('Address', _ownerAddressCtrl),
              ]),
              _ResponsiveRow(flex: const [1, 1, 2], children: [
                _field(
                  label: 'Inspection Date',
                  controller: _inspectionDateCtrl,
                  required: true,
                  hint: 'MM-DD-YYYY',
                  prefixIcon: Icons.calendar_month_outlined,
                  onTap: _pickDate,
                  validator: (v) => _required(v, 'Inspection Date'),
                ),
                _permitField('Pool Capacity # of Gallons', _capacityCtrl),
                _inspectorDropdown(),
              ]),
              _ResponsiveRow(flex: const [2, 1, 1], children: [
                _permitField('Method of water treatment', _treatmentCtrl),
                _field(
                  label: 'Bather Load',
                  controller: _batherLoadCtrl,
                  keyboardType: TextInputType.number,
                  validator: _validateBatherLoad,
                ),
                _field(
                  label: '# lifeguards',
                  controller: _lifeguardsCtrl,
                ),
              ]),
              _ResponsiveRow(flex: const [1, 2], children: [
                _permitField('Water source', _waterSourceCtrl),
                const SizedBox.shrink(),
              ]),
            ],
          ),
        ],
      ),
    );
  }

  /// bather_load is an integer in the API.
  String? _validateBatherLoad(String? v) {
    final text = v?.trim() ?? '';
    if (text.isEmpty || int.tryParse(text) != null) return null;
    return 'Enter a whole number';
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
        _FieldLabel(label: label, required: required, locked: locked),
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


  // ---------------- Inspector (shared by Establishment + Final Submit) ----

  String _norm(String? s) =>
      (s ?? '').toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

  /// Finds an inspector in the list by email, id or name.
  InspectorModel? _matchInspector({int? id, String? email, String? name}) {
    final e = _norm(email);
    if (e.isNotEmpty) {
      for (final i in _inspectorList) {
        if (_norm(i.email) == e) return i;
      }
    }
    if (id != null) {
      for (final i in _inspectorList) {
        if (i.id == id) return i;
      }
    }
    final n = _norm(name);
    if (n.isNotEmpty) {
      for (final i in _inspectorList) {
        if (_norm(i.fullName) == n || _norm(i.nickName) == n) return i;
      }
    }
    return null;
  }

  /// Loads the inspector list (InspectorViewModel → inspectors table).
  /// Nothing is pre-selected: the inspector must be chosen.
  /// If nothing is synced yet, the logged-in user is offered so the
  /// inspection can still be done offline.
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

    if (list.isEmpty && userId != null) {
      final name = '$firstName $lastName'.trim();
      if (name.isNotEmpty) {
        list = [
          InspectorModel(id: userId, firstName: firstName, lastName: lastName),
        ];
      }
    }

    _inspectorList = list;
    _selectedInspectorId = null; // blank until the inspector picks one
  }

  /// The selected inspector's real id (placeholders have negative ids).
  int? get _realInspectorId {
    final id = _selectedInspectorId;
    return (id != null && id > 0) ? id : null;
  }

  /// Re-selects the inspector saved with an incomplete inspection.
  /// A saved id wins; if that inspector is not in the synced list yet it
  /// is added with its REAL id, so the API still gets it.
  void _restoreInspector({int? id, String name = ''}) {
    if (id != null && id > 0) {
      if (!_inspectorList.any((i) => i.id == id)) {
        final n = name.trim();
        _inspectorList = [
          ..._inspectorList,
          InspectorModel(
            id: id,
            firstName: n.isEmpty ? 'Inspector #$id' : n,
            lastName: '',
          ),
        ];
      }
      _selectedInspectorId = id;
      return;
    }
    if (name.trim().isNotEmpty) _selectInspectorByName(name);
  }

  /// Selects the inspector whose name was saved in the database.
  /// A name that is no longer in the list stays selectable (negative id;
  /// a real id is resolved for the API in [_inspectorIdForApi]).
  void _selectInspectorByName(String name) {
    if (_norm(name).isEmpty) return;
    final match = _matchInspector(name: name);
    if (match != null) {
      _selectedInspectorId = match.id;
      return;
    }
    final placeholder = InspectorModel(
      id: -(_inspectorList.length + 1),
      firstName: name.trim(),
      lastName: '',
    );
    _inspectorList = [..._inspectorList, placeholder];
    _selectedInspectorId = placeholder.id;
  }

  /// One selection for both tabs: also fills the Final Submit inspector name.
  void _onInspectorChanged(int? id) {
    if (id == null || id == _selectedInspectorId) return;
    setState(() {
      _selectedInspectorId = id;
      _inspectorNameCtrl.text = _selectedInspectorName; // → Final table
    });
    _revalidate(); // clears the "Inspector is required" error

    // Changed on another tab → keep the PoolInspection row in step
    // (the Establishment tab saves itself when you leave it).
    if (_currentStep != 0 &&
        _inspectionId != null &&
        _inspectionDate != null) {
      _saveEstablishment(nextStep: _currentStep);
    }
  }

  /// inspector_id for /pool/inspection: the selected inspector
  /// (required, so it is always set by the time Submit runs);
  /// the id saved in the DB is a safety fallback.
  Future<int?> _inspectorIdForApi(PoolInspectionModel inspection) async {
    final id = _realInspectorId;
    if (id != null) return id;
    try {
      final savedId = await DBManager.instance
          .getPoolInspectionInspectorId(inspection.inspectionId);
      if (savedId != null && savedId > 0) return savedId;
    } catch (e) {
      debugPrint('❌ Read inspector id error: $e');
    }
    return null;
  }

  /// Dropdown: shows the name, value is the inspector id.
  /// Required: a placeholder (old saved name without an id) does not count.
  Widget _inspectorSelect({String? errorText}) {
    final value = _inspectorList.any((i) => i.id == _selectedInspectorId)
        ? _selectedInspectorId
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
      // Show the error right away once Next / Submit was tapped
      autovalidateMode: (_showErrors || _finalShowErrors)
          ? AutovalidateMode.always
          : AutovalidateMode.disabled,
      decoration: _inputDecoration(
        hint: _inspectorList.isEmpty
            ? 'No inspectors – sync on the Dashboard'
            : 'Select inspector',
        prefixIcon: Icons.badge_outlined,
      ).copyWith(errorText: errorText),
      items: _inspectorList
          .map((i) => DropdownMenuItem<int>(
                value: i.id,
                child: Text(
                  i.fullName,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14),
                ),
              ))
          .toList(),
      onChanged: _onInspectorChanged,
    );
  }

  Widget _inspectorDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _FieldLabel(label: 'Inspector', required: true),
        const SizedBox(height: 6),
        _inspectorSelect(),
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


  // ---------- Step 2: Inspection Form ----------

  _ItemAnswer _answerFor(int itemId) =>
      _answers.putIfAbsent(itemId, () => _ItemAnswer());

  void _scheduleAnswerSave(int itemId) {
    _commentTimers[itemId]?.cancel();
    _commentTimers[itemId] = Timer(
      const Duration(milliseconds: 600),
      () => _persistAnswer(itemId),
    );
  }

  TextEditingController _commentFor(int itemId) =>
      _commentCtrls.putIfAbsent(itemId, () {
        final c = TextEditingController(text: _answers[itemId]?.comment ?? '');
        c.addListener(() {
          final a = _answerFor(itemId);
          if (a.comment == c.text) return; // cursor/selection change only
          a.comment = c.text;
          _scheduleAnswerSave(itemId);
        });
        return c;
      });

  TextEditingController _readingFor(int itemId) =>
      _readingCtrls.putIfAbsent(itemId, () {
        final c = TextEditingController(text: _answers[itemId]?.reading ?? '');
        c.addListener(() {
          final a = _answerFor(itemId);
          if (a.reading == c.text) return;
          a.reading = c.text;
          _scheduleAnswerSave(itemId);
        });
        return c;
      });

  /// Tap to select, tap again to clear.
  void _onResultTap(int itemId, String code) {
    final a = _answerFor(itemId);
    setState(() => a.result = a.result == code ? null : code);
    _persistAnswer(itemId);
  }

  int get _answeredCount =>
      _checklist.where((i) => _answers[i.id]?.result != null).length;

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
                    'Questions have not been downloaded yet.\n'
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

    final total = _checklist.length;
    final done = _answeredCount;

    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: done / total,
                    minHeight: 6,
                    backgroundColor: const Color(0xFFE8F1FC),
                    color: done == total ? _kSuccess : _kPrimaryLight,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '$done / $total answered',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _kPrimary,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
            itemCount: total,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) => _buildItemCard(_checklist[i]),
          ),
        ),
      ],
    );
  }

  Widget _buildItemCard(PoolItemModel item) {
    final a = _answers[item.id];
    final isCross = a?.result == PoolInspectionAnswerModel.resultNo;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isCross ? _kError.withOpacity(0.5) : const Color(0xFFE3EAF3),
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
            color: _kPrimary,
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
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
              final buttons = _buildResultButtons(item.id, a);
              final comment = _buildCommentField(item.id);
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
                  if (item.children.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _buildReadings(item.children, c.maxWidth),
                  ],
                  const SizedBox(height: 12),
                  _buildPhotoSlots(item.id),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _resultButton({
    required int itemId,
    required String code,
    required IconData icon,
    required Color color,
    required bool selected,
  }) {
    return SizedBox(
      width: 52,
      height: 40,
      child: Material(
        color: selected ? color : Colors.white,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => _onResultTap(itemId, code),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected ? color : const Color(0xFFD5DCE5),
              ),
            ),
            child: Icon(
              icon,
              size: 22,
              color: selected ? Colors.white : _kTextDark,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResultButtons(int itemId, _ItemAnswer? a) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _resultButton(
          itemId: itemId,
          code: PoolInspectionAnswerModel.resultYes,
          icon: Icons.check,
          color: _kSuccess,
          selected: a?.result == PoolInspectionAnswerModel.resultYes,
        ),
        const SizedBox(width: 8),
        _resultButton(
          itemId: itemId,
          code: PoolInspectionAnswerModel.resultNo,
          icon: Icons.close,
          color: _kError,
          selected: a?.result == PoolInspectionAnswerModel.resultNo,
        ),
      ],
    );
  }

  Widget _buildCommentField(int itemId) {
    return TextField(
      controller: _commentFor(itemId),
      minLines: 2,
      maxLines: 4,
      textCapitalization: TextCapitalization.sentences,
      style: const TextStyle(fontSize: 14, color: _kTextDark),
      decoration: _inputDecoration(hint: 'Comments..'),
    );
  }

  /// Poolside readings: one value box per child item.
  Widget _buildReadings(List<PoolItemModel> children, double maxWidth) {
    final columns = maxWidth >= 620 ? 2 : 1;
    final width = (maxWidth - (columns - 1) * 12) / columns;
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        for (final child in children)
          SizedBox(
            width: width,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _FieldLabel(label: child.displayName),
                const SizedBox(height: 6),
                TextField(
                  controller: _readingFor(child.id),
                  style: const TextStyle(fontSize: 14, color: _kTextDark),
                  decoration: _inputDecoration(hint: 'Enter reading'),
                ),
              ],
            ),
          ),
      ],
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
      // Smaller capture → smaller file on disk and faster upload later
      final file = await _picker.pickImage(
        source: source,
        imageQuality: 60,
        maxWidth: 1280,
        maxHeight: 1280,
      );
      if (file == null) return;

      // Copy into the app's photo folder (picker files are temporary).
      // The DATABASE stores this FILE PATH.
      final savedPath = await _answerRepo.storePhoto(
        inspectionId: inspectionId,
        itemId: itemId,
        slot: slot,
        sourcePath: file.path,
      );

      final a = _answerFor(itemId);
      final oldPath = a.photos[slot];
      a.photos[slot] = savedPath;
      if (mounted) setState(() {});

      await _persistAnswer(itemId);
      await _answerRepo.deletePhoto(oldPath);
    } catch (e) {
      debugPrint('❌ Pick photo error: $e');
      if (mounted) {
        _showSnack(
            'Could not add the photo from the ${source == ImageSource.camera ? 'camera' : 'gallery'}.',
            isError: true);
      }
    }
  }

  Future<void> _removePhoto(int itemId, int slot) async {
    final a = _answerFor(itemId);
    final oldPath = a.photos[slot];
    setState(() => a.photos[slot] = null);
    await _persistAnswer(itemId);
    await _answerRepo.deletePhoto(oldPath);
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
    final photos = _answers[itemId]?.photos;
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
              _photoButton(
                Icons.photo_camera_outlined,
                'Camera',
                () => _pickPhoto(itemId, slot, ImageSource.camera),
              ),
              const Divider(height: 1, color: Color(0xFFE1E9F3)),
              _photoButton(
                Icons.photo_library_outlined,
                'Gallery',
                () => _pickPhoto(itemId, slot, ImageSource.gallery),
              ),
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

  /// Saves a new signature PNG file. The DATABASE stores the FILE PATH.
  Future<void> _onSigned(
      {required bool isInspector, required Uint8List png}) async {
    final id = _inspectionId;
    if (id == null) return;
    try {
      final path = await _answerRepo.storeSignature(
        inspectionId: id,
        who: isInspector ? 'inspector' : 'operator',
        bytes: png,
      );
      final String? old;
      if (isInspector) {
        old = _inspectorSignaturePath;
        _inspectorSignaturePath = path;
      } else {
        old = _operatorSignaturePath;
        _operatorSignaturePath = path;
      }
      if (mounted) setState(() {});
      await _saveFinal();
      if (old != null && old != path) await _answerRepo.deletePhoto(old);
    } catch (e) {
      debugPrint('❌ Save signature error: $e');
      if (mounted) _showSnack('Could not save the signature.', isError: true);
    }
  }

  Future<void> _onSignatureCleared(bool isInspector) async {
    final String? old;
    if (isInspector) {
      old = _inspectorSignaturePath;
      _inspectorSignaturePath = null;
    } else {
      old = _operatorSignaturePath;
      _operatorSignaturePath = null;
    }
    if (mounted) setState(() {});
    await _saveFinal();
    await _answerRepo.deletePhoto(old);
  }

  // ---------------- Base64 for the server (compressed) ----------------
  // Database = original file paths. Server = compressed base64 strings.

  /// DB paths may be relative ("MFI-3-.../photo.jpg") – resolve them
  /// against the app documents folder. null if empty or missing on device.
  Future<String?> _resolvePath(String? path) async {
    if (path == null || path.trim().isEmpty) return null;
    var full = path;
    if (!p.isAbsolute(path)) {
      final dir = await getApplicationDocumentsDirectory();
      full = p.join(dir.path, path);
    }
    if (!File(full).existsSync()) {
      debugPrint('⚠️ Photo missing on device, skipped: $full');
      return null;
    }
    return full;
  }

  /// Item photo → resized JPEG → base64. '' if the file is missing.
  Future<String> _photoBase64(String? dbPath) async {
    final path = await _resolvePath(dbPath);
    if (path == null) return '';
    try {
      final bytes = await FlutterImageCompress.compressWithFile(
        path,
        minWidth: _kUploadPhotoMaxSide, // scaled down to fit this box
        minHeight: _kUploadPhotoMaxSide,
        quality: _kUploadPhotoQuality,
        format: CompressFormat.jpeg,
        keepExif: false, // drop GPS / camera metadata
      );
      if (bytes == null || bytes.isEmpty) return await _fileBase64(path);
      return base64Encode(bytes);
    } catch (e) {
      debugPrint('❌ Compress photo error: $e');
      return await _fileBase64(path); // fallback: original file
    }
  }

  /// Signature → smaller PNG (keeps sharp lines) → base64. '' if missing.
  Future<String> _signatureBase64(String? dbPath) async {
    final path = await _resolvePath(dbPath);
    if (path == null) return '';
    try {
      final bytes = await FlutterImageCompress.compressWithFile(
        path,
        minWidth: _kUploadSignWidth,
        minHeight: _kUploadSignHeight,
        format: CompressFormat.png,
      );
      if (bytes == null || bytes.isEmpty) return await _fileBase64(path);
      return base64Encode(bytes);
    } catch (e) {
      debugPrint('❌ Compress signature error: $e');
      return await _fileBase64(path);
    }
  }

  /// Uncompressed fallback.
  Future<String> _fileBase64(String? path) async {
    final bytes = await _readFile(path);
    return bytes == null ? '' : base64Encode(bytes);
  }

  /// One item's photos (file paths from the DB) → compressed base64,
  /// one entry per slot (image, image1, image2, image3). '' = empty slot.
  Future<List<String>> _itemPhotosBase64(
      PoolInspectionAnswerModel a) async {
    const slots = PoolInspectionItemRequest.imageKeys;
    return [
      for (var i = 0; i < slots.length; i++)
        await _photoBase64(i < a.photos.length ? a.photos[i] : null),
    ];
  }

  // ---------------- Payload log ----------------

  /// Prints a request body as clean, copy-ready JSON (debug builds only).
  /// * developer.log → IDE Debug Console / Run tab (no length limit)
  /// * debugPrint in 800-char chunks → terminal (`flutter run`) and logcat,
  ///   so long JSON is not cut off.
  /// Long base64 strings are shortened unless [_kLogFullBase64] is true.
  void _logPayload(String title, Object? body) {
    if (!kDebugMode) return;
    try {
      final pretty = const JsonEncoder.withIndent('  ')
          .convert(_kLogFullBase64 ? body : _shortenBase64(body));
      developer.log(pretty, name: title); // IDE Debug Console
      debugPrint('📤 $title'); // terminal / logcat
      for (var i = 0; i < pretty.length; i += 800) {
        debugPrint(pretty.substring(i, (i + 800).clamp(0, pretty.length)));
      }
    } catch (e) {
      debugPrint('⚠️ Could not log payload for $title: $e');
    }
  }

  /// Copy of [v] with long strings (base64 images) replaced by a summary.
  Object? _shortenBase64(Object? v) {
    if (v is Map) {
      return {for (final e in v.entries) '${e.key}': _shortenBase64(e.value)};
    }
    if (v is List) return v.map(_shortenBase64).toList();
    if (v is String && v.length > 200) {
      return '<base64 ${v.length} chars: ${v.substring(0, 30)}…>';
    }
    return v;
  }

  /// Required Final Submit fields that are still empty.
  List<String> _missingFinalFields() => [
        if (_operatorSignaturePath == null) 'Operator signature',
        if (_operatorNameCtrl.text.trim().isEmpty) 'Operator name',
        if (_inspectorSignaturePath == null) 'Health Department signature',
        if (_inspectorNameCtrl.text.trim().isEmpty) 'Health Department name',
      ];

  Future<void> _onSubmit() async {
    if (_isSubmitting) return;
    FocusScope.of(context).unfocus();

    final missing = _missingFinalFields();
    if (missing.isNotEmpty) {
      setState(() => _finalShowErrors = true);
      _showSnack('Please fill: ${missing.join(', ')}.', isError: true);
      return;
    }

    final id = _inspectionId;
    if (id == null) {
      _showSnack('Inspection not saved yet.', isError: true);
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final token = await DBManager.instance.getAccessToken();
      if (token == null || token.trim().isEmpty) {
        if (mounted) {
          _showSnack('Session expired. Please log in again.', isError: true);
        }
        return;
      }

      await _saveAllAnswers();
      await _saveFinal();
      final answers = await _answerRepo.loadAnswers(id);

      // API 1 – skipped on retry if it already succeeded
      if (_serverInspectionId == null) {
        final inspection = await _inspectionVM.getById(id);
        final finalData = await _answerRepo.loadFinalSubmit(id);
        if (inspection == null || finalData == null) {
          if (mounted) {
            _showSnack('Saved inspection data not found.', isError: true);
          }
          return;
        }

        final inspectorId = await _inspectorIdForApi(inspection);
        if (inspectorId == null) {
          if (mounted) {
            _showSnack('Please select the Inspector.', isError: true);
          }
          return;
        }

        final request =
            await _buildSubmitRequest(inspection, finalData, inspectorId);
        _logPayload(
            'POST ${URLConstants.poolInspectionSubmit}', request.toJson());
        final result =
            await _apiRepo.submitInspection(request, token: token);
        if (!mounted) return;

        if (!result.isSuccess) {
          _showSnack(result.error ?? 'Submission failed.', isError: true);
          return;
        }
        _serverInspectionId = result.data;
        await _inspectionVM.setServerInspectionId(id, result.data!);
        if (!mounted) return;
      }

      // API 2 – items with compressed photos
      final itemRequests = <PoolInspectionItemRequest>[];
      for (final a in answers.values) {
        final req = PoolInspectionItemRequest.fromAnswer(
          a,
          _serverInspectionId!,
          imagesBase64: await _itemPhotosBase64(a),
        );
        if (req.hasData) itemRequests.add(req);
      }

      _logPayload(
        'POST ${URLConstants.poolInspectionItemSubmit} '
        '(${itemRequests.length} items)',
        PoolRepository.buildItemsBody(itemRequests),
      );
      final itemResult =
          await _apiRepo.submitItems(items: itemRequests, token: token);
      if (!mounted) return;

      if (!itemResult.isSuccess) {
        _showSnack(
          'Inspection saved, but items failed: ${itemResult.error}. '
          'Tap Submit to retry.',
          isError: true,
        );
        return;
      }

      // Everything is on the server → remove it from Incomplete.
      _completed = true; // dispose() must not save it back
      for (final t in _commentTimers.values) {
        t.cancel();
      }
      _finalSaveTimer?.cancel();
      try {
        await _inspectionVM.delete(id);
      } catch (e) {
        debugPrint('❌ Delete local inspection error: $e');
      }
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Inspection submitted successfully.'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: _kSuccess,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e, st) {
      debugPrint('❌ Submit inspection error: $e\n$st');
      if (mounted) {
        _showSnack('Could not submit the inspection.', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<PoolInspectionRequest> _buildSubmitRequest(
    PoolInspectionModel inspection,
    PoolFinalSubmitModel f,
    int inspectorId,
  ) async {
    int? scheduleId;
    try {
      scheduleId = await DBManager.instance.getPoolScheduleIdForPermit(
        inspection.permitId,
        inspection.inspectionDate,
      );
    } catch (e) {
      debugPrint('❌ Find schedule for permit error: $e');
    }

    return PoolInspectionRequest(
      poolPermitId: inspection.permitId ?? 0,
      inspectorId: inspectorId,
      inspectionDate: _apiDate(inspection.inspectionDate),
      permitNumber: inspection.permitNumber,
      batherLoad: int.tryParse(inspection.batherLoad),
      lifeGuards: inspection.lifeguards,
      operatorName: f.operatorName,
      quincyHealthDepartment: f.inspectorName,
      finalComment: f.finalComment,
      operatorSign: await _signatureBase64(f.operatorSignature),
      quincyHealthDeptSign: await _signatureBase64(f.inspectorSignature),
      scheduleId: scheduleId ?? 0,
    );
  }

  /// yyyy-MM-dd → MM-dd-yyyy
  String _apiDate(String db) {
    final d = DateTime.tryParse(db);
    return d == null ? db : _formatDate(d);
  }

  Widget _finalCard({required List<Widget> children}) {
    return Container(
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
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _textArea(TextEditingController ctrl, String hint) {
    return TextField(
      controller: ctrl,
      minLines: 5,
      maxLines: 8,
      textCapitalization: TextCapitalization.sentences,
      style: const TextStyle(fontSize: 14, color: _kTextDark),
      decoration: _inputDecoration(hint: hint),
    );
  }

  Widget _buildSignatureCard({
    required String title,
    required bool isInspector,
  }) {
    final path = isInspector ? _inspectorSignaturePath : _operatorSignaturePath;
    final nameCtrl = isInspector ? _inspectorNameCtrl : _operatorNameCtrl;
    final nameMissing = _finalShowErrors && nameCtrl.text.trim().isEmpty;

    return _finalCard(children: [
      _FieldLabel(label: title),
      const SizedBox(height: 10),
      SignaturePad(
        key: ValueKey(isInspector ? 'sig_inspector' : 'sig_operator'),
        imagePath: path,
        onSigned: (png) => _onSigned(isInspector: isInspector, png: png),
        onCleared: () => _onSignatureCleared(isInspector),
      ),
      const SizedBox(height: 14),
      TextField(
        controller: nameCtrl,
        textCapitalization: TextCapitalization.words,
        style: const TextStyle(
            fontSize: 14, color: _kTextDark, fontWeight: FontWeight.w500),
        onChanged: (_) {
          if (_finalShowErrors) setState(() {}); // refresh error text
        },
        decoration: _inputDecoration(hint: 'Enter name').copyWith(
          errorText: nameMissing ? 'Name is required' : null,
        ),
      ),
    ]);
  }

  Widget _buildFinalSubmitStep() {
    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 900;
      const gap = SizedBox(width: 16, height: 16);

      final operatorCard = _buildSignatureCard(
          title: 'Signature of Operator:', isInspector: false);
      final inspectorCard = _buildSignatureCard(
          title: 'QUINCY HEALTH DEPARTMENT:', isInspector: true);
      final comment = _finalCard(children: [
        const _FieldLabel(label: 'Final Comment:'),
        const SizedBox(height: 10),
        _textArea(_finalCommentCtrl, 'Enter final comment'),
      ]);

      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: operatorCard),
                gap,
                Expanded(child: inspectorCard),
                gap,
                Expanded(child: comment),
              ],
            )
          else ...[
            operatorCard,
            gap,
            inspectorCard,
            gap,
            comment,
          ],
        ],
      );
    });
  }

  // ---------- Step 4: Email (inspection report PDF) ----------

  String _reportFileName() {
    final name = _poolNameCtrl.text
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return '${name.isEmpty ? 'Pool_Inspection' : name}.pdf';
  }

  Future<Uint8List?> _readFile(String? path) async {
    if (path == null) return null;
    try {
      final f = File(path);
      return await f.exists() ? await f.readAsBytes() : null;
    } catch (_) {
      return null;
    }
  }

  Future<PoolReportData> _reportData() async {
    final answers = <int, PoolReportAnswer>{};
    for (final e in _answers.entries) {
      final photos = <Uint8List>[];
      for (final path in e.value.photos) {
        final bytes = await _readFile(path);
        if (bytes != null) photos.add(bytes);
      }
      answers[e.key] = PoolReportAnswer(
        result: e.value.result,
        comment: e.value.comment,
        reading: e.value.reading,
        photos: photos,
      );
    }

    final d = _inspectionDate;
    return PoolReportData(
      poolName: _poolNameCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
      ownerName: _ownerCtrl.text.trim(),
      poolType: _poolTypeCtrl.text.trim(),
      inspectionDate: d == null
          ? ''
          : '${d.month.toString().padLeft(2, '0')}/'
              '${d.day.toString().padLeft(2, '0')}/${d.year}',
      poolCapacity: _capacityCtrl.text.trim(),
      inspector: _selectedInspectorName,
      treatmentMethod: _treatmentCtrl.text.trim(),
      batherLoad: _batherLoadCtrl.text.trim(),
      lifeguards: _lifeguardsCtrl.text.trim(),
      waterSource: _waterSourceCtrl.text.trim(),
      checklist: _checklist,
      answers: answers,
      operatorSignature: await _readFile(_operatorSignaturePath),
      operatorName: _operatorNameCtrl.text.trim(),
      inspectorSignature: await _readFile(_inspectorSignaturePath),
      inspectorName: _inspectorNameCtrl.text.trim(),
      finalComment: _finalCommentCtrl.text.trim(),
    );
  }

  Future<Uint8List> _generateReport() async =>
      PoolReportPdf.build(await _reportData());

  /// Opens the share sheet with the PDF (choose Mail / Gmail / Outlook).
  Future<void> _emailReport() async {
    try {
      final bytes = await (_reportFuture ??= _generateReport());
      await Printing.sharePdf(
        bytes: bytes,
        filename: _reportFileName(),
        subject: 'Swimming Pool Inspection Report - '
            '${_poolNameCtrl.text.trim()}',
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
            child: Text(
              'Could not create the PDF.\n$error',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _kError),
            ),
          ),
        ),
      ),
    );
  }

  // ---------- Bottom bar ----------

  Widget _buildBottomBar() {
    final isFirst = _currentStep == 0;
    final isLast = _currentStep == _steps.length - 1;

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
              if (!isFirst)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isSubmitting
                        ? null
                        : () => _goToStep(_currentStep - 1),
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Back'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _kPrimary,
                      side: const BorderSide(color: _kPrimary),
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              if (!isFirst) const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _isSubmitting
                      ? null
                      : (isLast
                          ? _emailReport
                          : (_currentStep == 2
                              ? _onSubmit
                              : () => _goToStep(_currentStep + 1))),
                  icon: _isSubmitting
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
                  label: Text(_isSubmitting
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
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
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
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: _kTextDark,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style:
                              const TextStyle(fontSize: 12, color: _kTextMuted),
                        ),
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
      final wide = constraints.maxWidth >= 640;

      if (!wide) {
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
  final bool locked;

  const _FieldLabel({
    required this.label,
    this.required = false,
    this.locked = false,
  });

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

/// What the inspector entered for one item.
class _ItemAnswer {
  /// PoolInspectionAnswerModel.resultYes / resultNo
  String? result;
  String comment = '';
  String reading = '';

  /// Absolute file paths, one per photo slot.
  final List<String?> photos = List<String?>.filled(_kPhotoSlots, null);

  _ItemAnswer();

  factory _ItemAnswer.fromModel(PoolInspectionAnswerModel m) {
    final a = _ItemAnswer()
      ..result = m.result
      ..comment = m.comment
      ..reading = m.reading;
    for (var i = 0; i < _kPhotoSlots && i < m.photos.length; i++) {
      final path = m.photos[i];
      // Skip photos whose file was removed from the device
      a.photos[i] = (path != null && File(path).existsSync()) ? path : null;
    }
    return a;
  }

  PoolInspectionAnswerModel toModel(String inspectionId, int itemId) =>
      PoolInspectionAnswerModel(
        inspectionId: inspectionId,
        itemId: itemId,
        result: result,
        comment: comment,
        reading: reading,
        photos: List<String?>.from(photos),
      );
}

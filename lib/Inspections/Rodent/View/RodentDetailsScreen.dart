import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import 'package:quincy/Inspections/Rodent/Model/RodentModels.dart';
import 'package:quincy/Inspections/Rodent/ViewModel/RodentInspectionFormViewModel.dart';
import 'package:quincy/Inspector/ViewModel/InspectorViewModel.dart';
import 'package:quincy/Login/ViewModel/LoginViewModel.dart';
import 'package:quincy/Utilities/signPad.dart';

// ---------------- Theme (same as the other inspections) ----------------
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

/// Rodent inspection – 4 tabs:
/// Establishment → Inspection Form → Final Submit → Email (PDF).
///
/// Dashboard → Rodent → New opens this directly:
/// `RodentDetailsScreen(mode: RodentEntryMode.newInspection)`.
/// Incomplete inspections: `mode: RodentEntryMode.incomplete, inspectionId: …`.
class RodentDetailsScreen extends StatefulWidget {
  final RodentEntryMode mode;

  /// Saved inspection to resume (incomplete inspection).
  final String? inspectionId;

  /// Tab to open after loading (0 = Establishment … 3 = Email / PDF).
  final int initialStep;

  /// Schedule tapped in RodentInspectionScheduleScreen. Its complaint
  /// fills the Establishment tab; the complaint id is sent as schedule_id.
  final RodentScheduleModel? schedule;

  const RodentDetailsScreen({
    super.key,
    this.mode = RodentEntryMode.newInspection,
    this.inspectionId,
    this.initialStep = 0,
    this.schedule,
  });

  @override
  State<RodentDetailsScreen> createState() => _RodentDetailsScreenState();
}

class _RodentDetailsScreenState extends State<RodentDetailsScreen> {
  static const _steps = [
    'Establishment',
    'Inspection Form',
    'Final Submit',
    'Email',
  ];

  late final RodentInspectionFormViewModel _vm;

  final _formKey = GlobalKey<FormState>();
  final ScrollController _stepScrollCtrl = ScrollController();
  final ImagePicker _picker = ImagePicker();

  int _currentStep = 0;
  bool _showErrors = false;
  bool _finalShowErrors = false;

  // ---- Establishment ----
  String _establishmentType = '';
  final _addressCtrl = TextEditingController();
  final _complaintDateCtrl = TextEditingController();
  final _natureCtrl = TextEditingController();
  final _inspectionDateCtrl = TextEditingController();
  final _complainantCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  DateTime? _complaintDate;
  DateTime? _inspectionDate;

  /// Rebuilt when the complaint is cleared, so the search box empties.
  int _complaintFieldVersion = 0;

  // ---- Inspection Form ----
  final Map<int, TextEditingController> _commentCtrls = {};

  // ---- Final Submit ----
  final _arsCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _latCtrl = TextEditingController();
  final _longCtrl = TextEditingController();

  /// Bumped by Clear so the signature pad starts empty again.
  int _signVersion = 0;

  // ---- Email ----
  Future<Uint8List>? _reportFuture;

  List<TextEditingController> get _allCtrls => [
        _addressCtrl, _complaintDateCtrl, _natureCtrl, _inspectionDateCtrl,
        _complainantCtrl, _phoneCtrl, _arsCtrl, _notesCtrl, _latCtrl,
        _longCtrl,
      ];

  @override
  void initState() {
    super.initState();
    _vm = RodentInspectionFormViewModel(
      mode: widget.mode,
      inspectionId: widget.inspectionId,
      schedule: widget.schedule,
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

    final s = _vm.saved;
    if (s != null) {
      _establishmentType = s.establishmentType;
      _addressCtrl.text = s.establishmentAddress;
      _natureCtrl.text = s.natureOfComplaint;
      _complainantCtrl.text = s.complainantName;
      _phoneCtrl.text = s.phone;
      _setComplaintDate(DateTime.tryParse(s.dateOfComplaint));
      _setInspectionDate(DateTime.tryParse(s.dateOfInspection));
    } else if (_vm.complaint != null) {
      // Opened from the Schedule list → values of its complaint.
      _fillFromComplaint(_vm.complaint!);
      _complaintFieldVersion++;
    }
    if (_inspectionDate == null) _setInspectionDate(DateTime.now());

    _arsCtrl.text = _vm.arsScore;
    _notesCtrl.text = _vm.notes;
    _latCtrl.text = _vm.lat;
    _longCtrl.text = _vm.long;
    _arsCtrl.addListener(() => _vm.setArsScore(_arsCtrl.text));
    _notesCtrl.addListener(() => _vm.setNotes(_notesCtrl.text));
    _latCtrl.addListener(() => _vm.setLat(_latCtrl.text));
    _longCtrl.addListener(() => _vm.setLong(_longCtrl.text));
    setState(() {});

    if (widget.initialStep > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _goToStep(widget.initialStep.clamp(0, _steps.length - 1));
      });
    }
  }

  // ---------------- Helpers ----------------

  String _fmt(DateTime d) => '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}-${d.year}';

  void _setComplaintDate(DateTime? d) {
    _complaintDate = d;
    _complaintDateCtrl.text = d == null ? '' : _fmt(d);
  }

  void _setInspectionDate(DateTime? d) {
    _inspectionDate = d;
    _inspectionDateCtrl.text = d == null ? '' : _fmt(d);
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

  Future<DateTime?> _pickDate(DateTime? initial) async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    return showDatePicker(
      context: context,
      initialDate: initial ?? now,
      firstDate: DateTime(now.year - 10),
      lastDate: DateTime(now.year + 3),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: Theme.of(ctx)
              .colorScheme
              .copyWith(primary: _kPrimary, onPrimary: Colors.white),
        ),
        child: child!,
      ),
    );
  }

  RodentEstablishmentFields _fields() => RodentEstablishmentFields(
        establishmentType: _establishmentType,
        establishmentAddress: _addressCtrl.text,
        dateOfComplaint: _complaintDate,
        natureOfComplaint: _natureCtrl.text,
        dateOfInspection: _inspectionDate,
        complainantName: _complainantCtrl.text,
        phone: _phoneCtrl.text,
      );

  // ---------------- Complaint ----------------

  Future<void> _onComplaintSelected(RodentComplaintModel c) async {
    FocusScope.of(context).unfocus();
    await _vm.selectComplaint(c);
    if (!mounted) return;
    setState(() {
      _fillFromComplaint(c);
      // Rebuild the field so its options overlay closes for good.
      _complaintFieldVersion++;
    });
  }

  /// Complaint (+ its schedule date) → Establishment fields.
  void _fillFromComplaint(RodentComplaintModel c) {
    _addressCtrl.text = c.establishmentAddress ?? '';
    _natureCtrl.text = c.natureOfComplaint ?? '';
    _complainantCtrl.text = c.complainant ?? '';
    _phoneCtrl.text = c.complainantTel ?? '';
    _setComplaintDate(DateTime.tryParse(c.dateReceived ?? ''));
    final scheduled = DateTime.tryParse(_vm.schedule?.scheduleDate ?? '');
    if (scheduled != null) _setInspectionDate(scheduled);
  }

  void _clearComplaintFields() {
    for (final c in [_addressCtrl, _natureCtrl, _complainantCtrl, _phoneCtrl]) {
      c.clear();
    }
    _setComplaintDate(null);
  }

  void _onWithComplaintChanged(bool value) {
    setState(() {
      if (_vm.complaint != null) _clearComplaintFields();
      _vm.setWithComplaint(value);
      _complaintFieldVersion++;
    });
  }

  // ---------------- Step navigation ----------------

  bool _validateEstablishment() {
    setState(() => _showErrors = true);
    final formOk = _formKey.currentState?.validate() ?? false;
    final complaintOk = !_vm.withComplaint || _vm.complaint != null;
    final ok = formOk &&
        complaintOk &&
        _establishmentType.isNotEmpty &&
        _inspectionDate != null &&
        _vm.realInspectorId != null;
    if (!ok) {
      _showSnack(
        complaintOk
            ? 'Please fill the required fields to continue.'
            : 'Please select a complaint number.',
        isError: true,
      );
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
    final id = _vm.inspectionId;
    final number = _vm.complaintNumber;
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
          const Text('Rodent Inspection',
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
                              : Text('${i + 1}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color:
                                        isActive ? _kPrimary : _kPrimaryLight,
                                  )),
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

  Widget _buildEstablishmentStep() {
    final locked = _vm.fieldsLocked;
    return Form(
      key: _formKey,
      autovalidateMode: _showErrors
          ? AutovalidateMode.onUserInteraction
          : AutovalidateMode.disabled,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          _SectionCard(
            title: 'Complaint',
            icon: Icons.assignment_outlined,
            subtitle: _vm.withComplaint
                ? 'Choose the complaint number'
                : 'Inspection without a complaint',
            children: [
              _ResponsiveRow(flex: const [1, 2], children: [
                Padding(
                  padding: const EdgeInsets.only(top: 22),
                  child: CheckboxListTile(
                    value: _vm.withComplaint,
                    // Fixed when opened from the Schedule list.
                    onChanged: _vm.fromSchedule
                        ? null
                        : (v) => _onWithComplaintChanged(v ?? false),
                    title: const Text('WITH COMPLAINT',
                        style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: _kTextDark)),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: _kPrimaryLight,
                  ),
                ),
                _vm.withComplaint
                    ? _complaintField()
                    : const SizedBox.shrink(),
              ]),
              if (_vm.withComplaint &&
                  _vm.complaints.isEmpty &&
                  !_vm.fromSchedule)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(children: [
                    const Expanded(
                      child: Text(
                        'No complaints downloaded yet. Connect to the '
                        'internet and tap Download.',
                        style: TextStyle(color: _kTextMuted, fontSize: 13),
                      ),
                    ),
                    _downloadButton(),
                  ]),
                ),
            ],
          ),
          const SizedBox(height: 16),
          _SectionCard(
            title: 'Establishment',
            icon: Icons.home_work_outlined,
            subtitle: locked ? 'Pre-filled from the complaint' : null,
            children: [
              _ResponsiveRow(flex: const [1, 1, 1], children: [
                _establishmentTypeField(),
                _field(
                  label: 'Establishment address',
                  controller: _addressCtrl,
                  readOnly: locked,
                ),
                _field(
                  label: 'Date of Complaint',
                  controller: _complaintDateCtrl,
                  hint: 'Select Date',
                  prefixIcon: Icons.calendar_month_outlined,
                  readOnly: locked,
                  onTap: locked
                      ? null
                      : () async {
                          final d = await _pickDate(_complaintDate);
                          if (d != null) setState(() => _setComplaintDate(d));
                        },
                ),
              ]),
              _ResponsiveRow(flex: const [1, 1, 1], children: [
                _field(
                  label: 'Nature of Complaint',
                  controller: _natureCtrl,
                  readOnly: locked,
                ),
                _field(
                  label: 'Date of Inspection',
                  controller: _inspectionDateCtrl,
                  required: true,
                  hint: 'Select Date',
                  prefixIcon: Icons.calendar_month_outlined,
                  onTap: () async {
                    final d = await _pickDate(_inspectionDate);
                    if (d != null) setState(() => _setInspectionDate(d));
                  },
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Date of Inspection is required'
                      : null,
                ),
                _inspectorField(),
              ]),
              _ResponsiveRow(flex: const [1, 1, 1], children: [
                _field(
                  label: 'Name of Complainant',
                  controller: _complainantCtrl,
                  readOnly: locked,
                ),
                _field(
                  label: 'Phone',
                  controller: _phoneCtrl,
                  readOnly: locked,
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox.shrink(),
              ]),
            ],
          ),
        ],
      ),
    );
  }

  Widget _downloadButton() => OutlinedButton.icon(
        onPressed: _vm.isDownloading
            ? null
            : () async {
                final ok = await _vm.downloadData();
                if (!ok && mounted) {
                  _showSnack('Could not download all rodent data.',
                      isError: true);
                }
              },
        icon: _vm.isDownloading
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.download),
        label: const Text('Download'),
      );

  /// "COMPLAINANT NUMBER" search box with the dropdown of complaints.
  Widget _complaintField() {
    final missing = _showErrors && _vm.complaint == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _FieldLabel(label: 'COMPLAINANT NUMBER', required: true),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, constraints) => Autocomplete<RodentComplaintModel>(
            key: ValueKey('rodent_complaint_$_complaintFieldVersion'),
            initialValue: TextEditingValue(text: _vm.complaintNumber),
            displayStringForOption: (c) => c.label,
            // No dropdown once a complaint number is selected (or when
            // opened from a schedule). Clear (×) or edit the text to
            // choose another one.
            optionsBuilder: (v) => _vm.fromSchedule ||
                    (_vm.complaint != null && v.text == _vm.complaintNumber)
                ? const <RodentComplaintModel>[]
                : _vm.searchComplaints(v.text),
            onSelected: _onComplaintSelected,
            fieldViewBuilder: (context, ctrl, focus, onSubmit) => TextFormField(
              controller: ctrl,
              focusNode: focus,
              readOnly: _vm.fromSchedule,
              textCapitalization: TextCapitalization.characters,
              style: const TextStyle(fontSize: 14, color: _kTextDark),
              decoration: _inputDecoration(
                hint: 'Type CR-… to search',
                prefixIcon: Icons.search,
              ).copyWith(
                errorText: missing ? 'Please select a complaint' : null,
                suffixIcon: _vm.complaint == null || _vm.fromSchedule
                    ? null
                    : IconButton(
                        tooltip: 'Clear',
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => setState(() {
                          _vm.clearComplaint();
                          _clearComplaintFields();
                          _complaintFieldVersion++;
                        }),
                      ),
              ),
              onChanged: (v) {
                // Typing a new number drops the previous selection.
                if (_vm.complaint != null && v != _vm.complaintNumber) {
                  _vm.clearComplaint();
                  setState(_clearComplaintFields);
                }
              },
            ),
            optionsViewBuilder: (context, onSelected, options) => Align(
              alignment: Alignment.topLeft,
              child: Material(
                elevation: 4,
                borderRadius: BorderRadius.circular(8),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                      maxHeight: 260, maxWidth: constraints.maxWidth),
                  child: ListView.builder(
                    padding: EdgeInsets.zero,
                    shrinkWrap: true,
                    itemCount: options.length,
                    itemBuilder: (_, i) {
                      final c = options.elementAt(i);
                      final sub = [c.complainant, c.establishmentAddress]
                          .whereType<String>()
                          .join(' · ');
                      return ListTile(
                        dense: true,
                        title: Text(c.label,
                            style: const TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w600)),
                        subtitle: sub.isEmpty
                            ? null
                            : Text(sub,
                                maxLines: 1, overflow: TextOverflow.ellipsis),
                        onTap: () => onSelected(c),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _establishmentTypeField() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _FieldLabel(label: 'Establishment type', required: true),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            key: ValueKey('rodent_type_$_establishmentType'),
            value: kRodentEstablishmentTypes.contains(_establishmentType)
                ? _establishmentType
                : null,
            isExpanded: true,
            icon: const Icon(Icons.keyboard_arrow_down, color: _kPrimary),
            decoration: _inputDecoration(hint: 'Select Establishment'),
            validator: (v) =>
                (v == null || v.isEmpty) ? 'Establishment type is required' : null,
            items: kRodentEstablishmentTypes
                .map((t) => DropdownMenuItem(
                    value: t,
                    child: Text(t, style: const TextStyle(fontSize: 14))))
                .toList(),
            onChanged: (v) => setState(() => _establishmentType = v ?? ''),
          ),
        ],
      );

  Widget _inspectorField() {
    final list = _vm.inspectors;
    final value = list.any((i) => i.id == _vm.selectedInspectorId)
        ? _vm.selectedInspectorId
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _FieldLabel(label: 'Name of Inspector', required: true),
        const SizedBox(height: 6),
        DropdownButtonFormField<int>(
          key: ValueKey('rodent_inspector_${value ?? 'none'}'),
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
                : 'Select Inspector',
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
        ),
      ],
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
    int maxLines = 1,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
  }) {
    final isPicker = onTap != null;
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
          maxLines: maxLines,
          inputFormatters: inputFormatters,
          validator: validator,
          style: TextStyle(
            fontSize: 14,
            color: readOnly ? _kTextMuted : _kTextDark,
            fontWeight: FontWeight.w500,
          ),
          decoration: _inputDecoration(
            hint: hint,
            locked: readOnly,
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

  TextEditingController _commentFor(RodentSectionModel s, RodentItemModel item) =>
      _commentCtrls.putIfAbsent(item.id, () {
        final c = TextEditingController(text: _vm.answer(item.id)?.comment ?? '');
        c.addListener(() => _vm.setComment(s.id, item.id, c.text));
        return c;
      });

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
                child: _downloadButton(),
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
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: Row(children: [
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
                    fontSize: 12, fontWeight: FontWeight.w600, color: _kPrimary)),
          ]),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
            children: [
              for (final s in sections) ...[
                _sectionHeader(s),
                for (final item in s.items) ...[
                  _buildItemCard(s, item),
                  const SizedBox(height: 10),
                ],
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// "ARS INDICATORS   3/10   [Rest ✓]"
  Widget _sectionHeader(RodentSectionModel s) {
    final answered = _vm.answeredIn(s);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 0, 8),
      child: Row(children: [
        Expanded(
          child: Text(s.name.toUpperCase(),
              style: const TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w800, color: _kTextDark)),
        ),
        Text('$answered/${s.items.length}',
            style: const TextStyle(
                fontSize: 12, color: _kTextMuted, fontWeight: FontWeight.w600)),
        const SizedBox(width: 4),
        TextButton.icon(
          onPressed: answered == s.items.length
              ? null
              : () {
                  final n = _vm.markRemainingYes(s);
                  if (n > 0) _showSnack('$n item(s) of ${s.name} marked ✓');
                },
          icon: const Icon(Icons.done_all, size: 18),
          label: const Text('Rest ✓'),
        ),
      ]),
    );
  }

  Widget _buildItemCard(RodentSectionModel s, RodentItemModel item) {
    final a = _vm.answer(item.id);
    final isCross = a?.status == RodentAnswerModel.no;
    return Container(
      key: ValueKey('rodent_item_${item.id}'),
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
            child: Text(item.displayName,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600)),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: LayoutBuilder(builder: (context, c) {
              final wide = c.maxWidth >= 620;
              final buttons = _resultButtons(s, item, a?.status);
              final comment = TextField(
                key: ValueKey('rodent_comment_${item.id}'),
                controller: _commentFor(s, item),
                minLines: 2,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                style: const TextStyle(fontSize: 14, color: _kTextDark),
                decoration: _inputDecoration(
                    hint: isCross ? 'Describe the violation…' : 'Comments..'),
              );
              final photo = _photoSlot(s, item, a?.photo);
              if (wide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    buttons,
                    const SizedBox(width: 16),
                    Expanded(child: comment),
                    const SizedBox(width: 12),
                    photo,
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  buttons,
                  const SizedBox(height: 12),
                  comment,
                  const SizedBox(height: 12),
                  photo,
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _resultButtons(
      RodentSectionModel s, RodentItemModel item, String? status) {
    Widget button(String code, IconData icon, Color color, String label) {
      final selected = status == code;
      return SizedBox(
        height: 40,
        child: Material(
          color: selected ? color : Colors.white,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => _vm.toggleStatus(s.id, item.id, code),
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
        button(RodentAnswerModel.yes, Icons.check, _kSuccess, 'YES'),
        const SizedBox(width: 8),
        button(RodentAnswerModel.no, Icons.close, _kError, 'NO'),
      ],
    );
  }

  // ---------------- Photo (one per item) ----------------

  Future<void> _pickPhoto(
      RodentSectionModel s, RodentItemModel item, ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        imageQuality: 60,
        maxWidth: 1280,
        maxHeight: 1280,
      );
      if (file == null) return;
      final error = await _vm.setPhoto(
          sectionId: s.id, itemId: item.id, sourcePath: file.path);
      if (error != null && mounted) _showSnack(error, isError: true);
    } catch (e) {
      debugPrint('❌ Pick rodent photo error: $e');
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

  Widget _photoSlot(RodentSectionModel s, RodentItemModel item, String? rel) {
    final path = _vm.fileOf(rel);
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
              onTap: () => _vm.removePhoto(s.id, item.id),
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
    Widget button(IconData icon, String tip, ImageSource source) => Expanded(
          child: Tooltip(
            message: tip,
            child: InkWell(
              onTap: () => _pickPhoto(s, item, source),
              child: Center(child: Icon(icon, size: 20, color: _kPrimary)),
            ),
          ),
        );
    return Container(
      width: 76,
      height: 76,
      decoration: BoxDecoration(
        color: const Color(0xFFF6F9FD),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFD5E2F2)),
      ),
      child: Column(children: [
        button(Icons.photo_camera_outlined, 'Camera', ImageSource.camera),
        const Divider(height: 1, color: Color(0xFFE1E9F3)),
        button(Icons.photo_library_outlined, 'Gallery', ImageSource.gallery),
      ]),
    );
  }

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

  Widget _buildFinalSubmitStep() {
    final signFile = _vm.signatureFile;
    final signMissing = _finalShowErrors && signFile == null;
    final decimal = [FilteringTextInputFormatter.allow(RegExp(r'[-0-9.]'))];

    final details = _SectionCard(
      title: 'Final details',
      icon: Icons.fact_check_outlined,
      children: [
        _ResponsiveRow(flex: const [1, 2], children: [
          _field(
            label: 'TOTAL ARS SCORE FOR PROPERTY',
            controller: _arsCtrl,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          ),
          _field(
            label: 'OTHER NOTES OF INSPECTOR',
            controller: _notesCtrl,
            maxLines: 3,
          ),
        ]),
        _ResponsiveRow(flex: const [1, 1, 1], children: [
          _field(
            label: 'Lat',
            controller: _latCtrl,
            hint: 'e.g. 42.2529',
            keyboardType: const TextInputType.numberWithOptions(
                decimal: true, signed: true),
            inputFormatters: decimal,
          ),
          _field(
            label: 'Long',
            controller: _longCtrl,
            hint: 'e.g. -71.0023',
            keyboardType: const TextInputType.numberWithOptions(
                decimal: true, signed: true),
            inputFormatters: decimal,
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _FieldLabel(label: 'Baiting'),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                value: kRodentBaitingOptions.contains(_vm.baiting)
                    ? _vm.baiting
                    : null,
                isExpanded: true,
                icon: const Icon(Icons.keyboard_arrow_down, color: _kPrimary),
                decoration: _inputDecoration(hint: 'Select Baiting'),
                items: kRodentBaitingOptions
                    .map((b) => DropdownMenuItem(
                        value: b,
                        child: Text(b, style: const TextStyle(fontSize: 14))))
                    .toList(),
                onChanged: _vm.setBaiting,
              ),
            ],
          ),
        ]),
      ],
    );

    final signature = Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE3EAF3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Text('Inspector:',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _kTextDark)),
            const SizedBox(width: 8),
            SizedBox(
              height: 26,
              child: ElevatedButton(
                onPressed: signFile == null
                    ? null
                    : () async {
                        await _vm.clearSignature();
                        if (mounted) setState(() => _signVersion++);
                      },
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
                ),
                child: const Text('Clear'),
              ),
            ),
          ]),
          const SizedBox(height: 14),
          _DashedBorder(
            color: signMissing ? _kError : _kTextDark,
            child: SignaturePad(
              key: ValueKey('rodent_sig_inspector_$_signVersion'),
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
        ],
      ),
    );

    return LayoutBuilder(builder: (context, c) {
      final half = c.maxWidth >= 700;
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          details,
          const SizedBox(height: 16),
          if (half)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: signature),
                const Expanded(child: SizedBox.shrink()),
              ],
            )
          else
            signature,
        ],
      );
    });
  }

  // =====================================================================
  // Step 4: Email (report PDF)
  // =====================================================================

  String _reportFileName() {
    final base = (_vm.complaintNumber.isNotEmpty
            ? _vm.complaintNumber
            : _addressCtrl.text)
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return '${base.isEmpty ? 'Rodent_Inspection' : 'Rodent_$base'}.pdf';
  }

  Future<void> _emailReport() async {
    try {
      final bytes = await (_reportFuture ??= _vm.buildReport(_fields()));
      await Printing.sharePdf(
        bytes: bytes,
        filename: _reportFileName(),
        subject: 'Rodent Inspection Report - ${_addressCtrl.text.trim()}',
      );
    } catch (e) {
      debugPrint('❌ Share rodent report error: $e');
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
                          style:
                              const TextStyle(fontSize: 12, color: _kTextMuted)),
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
              .where((c) => c is! SizedBox)
              .map((c) =>
                  Padding(padding: const EdgeInsets.only(bottom: 14), child: c))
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
              Expanded(flex: i < flex.length ? flex[i] : 1, child: children[i]),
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
  Widget build(BuildContext context) => CustomPaint(
        foregroundPainter: _DashedRectPainter(color),
        child: Padding(padding: const EdgeInsets.all(1.5), child: child),
      );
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

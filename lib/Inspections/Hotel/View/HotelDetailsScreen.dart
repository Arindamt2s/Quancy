import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/BodyArtBuilding/View/BuildingBodyArtUi.dart';
import 'package:quincy/Inspections/Hotel/Model/HotelModels.dart';
import 'package:quincy/Inspections/Hotel/ViewModel/HotelInspectionViewModel.dart';
import 'package:quincy/Login/ViewModel/LoginViewModel.dart';
import 'package:quincy/PDF/HotelReportPdf.dart';
import 'package:quincy/Utilities/signPad.dart';

/// Photo slots per item → API fields image, image1, image2, image3.
const _kPhotoSlots = HotelAnswerModel.photoSlots;

/// Item card body (grey, like the web form).
const _kItemBodyBg = Color(0xFFEDEDED);

/// Room / section panel titles (blue, like the web form).
const _kPanelTitle = Color(0xFF1A5DC8);

/// Where the inspection was started from.
enum HotelEntryMode { newInspection, incomplete }

/// Hotel inspection:
/// Establishment → Inspection Items (per room, grouped by section)
/// → Final Submit → Email.
class HotelDetailsScreen extends StatefulWidget {
  final HotelEntryMode mode;

  /// New inspection from a permit: pass [permit] or [permitId].
  final HotelPermitModel? permit;
  final int? permitId;

  /// New inspection from a schedule.
  final HotelScheduleModel? schedule;

  /// Saved inspection to resume (incomplete).
  final String? inspectionId;

  /// Tab to open after loading (0 = Establishment … 3 = Email).
  final int initialStep;

  const HotelDetailsScreen({
    super.key,
    required this.mode,
    this.permit,
    this.permitId,
    this.schedule,
    this.inspectionId,
    this.initialStep = 0,
  });

  @override
  State<HotelDetailsScreen> createState() => _HotelDetailsScreenState();
}

class _HotelDetailsScreenState extends State<HotelDetailsScreen> {
  static const _steps = [
    'Establishment',
    'Inspection Items',
    'Final Submit',
    'Email',
  ];

  final HotelInspectionViewModel _vm = HotelInspectionViewModel();
  final ScrollController _stepScrollCtrl = ScrollController();
  final ImagePicker _picker = ImagePicker();

  /// Text controllers (created once, so typing never loses the cursor).
  final Map<String, TextEditingController> _commentCtrls = {}; // "loop:item"
  final TextEditingController _newRoomCtrl = TextEditingController();
  String? _roomError;
  final Map<String, TextEditingController> _referralCtrls = {}; // referral key
  TextEditingController? _floorsCtrl;
  TextEditingController? _inspectorNameCtrl;
  TextEditingController? _representativeNameCtrl;

  /// Open panels on the Inspection Items tab: "room_<looping>" and
  /// "sec_<looping>_<section id>" (all closed at the start, like the web).
  final Set<String> _expanded = {};

  int _currentStep = 0;
  bool _showErrors = false;
  bool _itemsShowErrors = false;
  bool _finalShowErrors = false;

  Future<Uint8List>? _reportFuture;

  bool get _isNew => widget.mode == HotelEntryMode.newInspection;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    for (final c in [
      ..._commentCtrls.values,
      _newRoomCtrl,
      ..._referralCtrls.values,
      _floorsCtrl,
      _inspectorNameCtrl,
      _representativeNameCtrl,
    ]) {
      c?.dispose();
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

    await _vm.load(
      userId: user?.id,
      defaultInspectorName:
          '${user?.firstName ?? ''} ${user?.lastName ?? ''}'.trim(),
      permit: _isNew ? widget.permit : null,
      permitId: _isNew ? widget.permitId : null,
      schedule: _isNew ? widget.schedule : null,
      inspectionId: _isNew ? null : widget.inspectionId,
    );
    if (!mounted) return;

    _floorsCtrl = TextEditingController(text: _vm.floors)
      ..addListener(() => _vm.setFloors(_floorsCtrl!.text));
    _inspectorNameCtrl = TextEditingController(text: _vm.inspectorName)
      ..addListener(() => _vm.setInspectorName(_inspectorNameCtrl!.text));
    _representativeNameCtrl = TextEditingController(text: _vm.representativeName)
      ..addListener(() => _vm.setRepresentativeName(_representativeNameCtrl!.text));
    setState(() {});

    if (widget.initialStep > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _goToStep(widget.initialStep.clamp(0, _steps.length - 1));
      });
    }
  }

  // ---------------- Step navigation ----------------

  bool _validateStep(int step) {
    List<String> missing;
    switch (step) {
      case 0:
        missing = _vm.missingEstablishment();
        if (missing.isNotEmpty) setState(() => _showErrors = true);
      case 1:
        missing = _vm.missingItems();
        if (missing.isNotEmpty) setState(() => _itemsShowErrors = true);
      case 2:
        missing = _vm.missingFinal();
        if (missing.isNotEmpty) setState(() => _finalShowErrors = true);
      default:
        missing = const [];
    }
    if (missing.isEmpty) return true;
    _showSnack('Please fill: ${missing.join(', ')}.', isError: true);
    return false;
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

  // ---------------- Pickers & inputs ----------------

  String _fmt(DateTime? d) => d == null ? '' : HotelInspectionViewModel.apiDate(d);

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
        builder: (context, _) {
          final loading = _vm.isLoading || _floorsCtrl == null;
          return Scaffold(
            backgroundColor: kBbaBackground,
            appBar: _buildAppBar(),
            body: loading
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
            bottomNavigationBar: loading ? null : _buildBottomBar(),
          );
        },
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
          const Text('Hotel Inspection',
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
    final floorsBad = missing.any((m) => m.startsWith('Number of Floors'));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        BbaSectionCard(
          title: 'Establishment',
          icon: Icons.hotel_outlined,
          subtitle: _vm.fromSchedule
              ? 'Pre-filled from the inspection schedule'
              : (_vm.lockPermitFields
                  ? 'Pre-filled from the permit record'
                  : 'Details from the saved inspection'),
          children: [
            BbaResponsiveRow(flex: const [3, 2], children: [
              _readOnlyField('Name of Establishment', _vm.establishmentName,
                  required: true),
              _readOnlyField('Permit Number', _vm.permitNumber, required: true),
            ]),
            BbaResponsiveRow(flex: const [2, 3], children: [
              _labeled(
                'Date of Inspection',
                required: true,
                child: _dateField(
                  value: _vm.inspectionDate,
                  error: missing.contains('Date of Inspection')
                      ? 'Date of Inspection is required'
                      : null,
                  onPicked: _vm.setInspectionDate,
                ),
              ),
              _readOnlyField('Address', _vm.address),
            ]),
            BbaResponsiveRow(flex: const [1, 1], children: [
              _labeled(
                'Number of Floors',
                child: TextField(
                  controller: _floorsCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: const TextStyle(fontSize: 14, color: kBbaTextDark),
                  decoration: _inputDecoration(hint: 'Number of Floors').copyWith(
                    errorText: floorsBad ? 'Numbers only' : null,
                  ),
                ),
              ),
              _readOnlyField('Number of Rooms', _vm.numberOfRooms),
            ]),
            BbaResponsiveRow(flex: const [1, 1], children: [
              _readOnlyField('Property Owner', _vm.propertyOwner),
              _readOnlyField('Phone Number', _vm.phone),
            ]),
            BbaResponsiveRow(flex: const [1], children: [
              _readOnlyField('Address', _vm.ownerAddress),
            ]),
          ],
        ),
        const SizedBox(height: 16),
        BbaSectionCard(
          title: 'INSPECTION REFERRALS',
          icon: Icons.fact_check_outlined,
          subtitle: 'Check those which apply, if any',
          children: [
            for (final r in HotelReferral.all) _referralRow(r),
          ],
        ),
      ],
    );
  }

  TextEditingController _referralCtrl(String key) =>
      _referralCtrls.putIfAbsent(key, () {
        final c = TextEditingController(text: _vm.referrals[key]?.text ?? '');
        c.addListener(() => _vm.setReferralText(key, c.text));
        return c;
      });

  /// [☐] BUILDING DEPARTMENT   [ text ............ ]
  Widget _referralRow(HotelReferral r) {
    final v = _vm.referrals[r.key];
    final checked = v?.checked ?? false;
    final box = InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () => _vm.setReferralChecked(r.key, !checked),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Checkbox(
            value: checked,
            activeColor: kBbaPrimary,
            visualDensity: VisualDensity.compact,
            onChanged: (c) => _vm.setReferralChecked(r.key, c ?? false),
          ),
          Flexible(
            child: Text(r.label,
                style: const TextStyle(
                    fontSize: 13.5, fontWeight: FontWeight.w600, color: kBbaTextDark)),
          ),
        ],
      ),
    );
    final field = TextField(
      controller: _referralCtrl(r.key),
      textCapitalization: TextCapitalization.sentences,
      style: const TextStyle(fontSize: 14, color: kBbaTextDark),
      decoration: _inputDecoration(hint: r.label == 'OTHER' ? 'Specify' : 'Details'),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: LayoutBuilder(builder: (context, c) {
        if (c.maxWidth < 520) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [box, const SizedBox(height: 4), field],
          );
        }
        return Row(
          children: [
            SizedBox(width: 240, child: box),
            const SizedBox(width: 12),
            Expanded(child: field),
          ],
        );
      }),
    );
  }

  // ---------- Step 2: Inspection Items (per room) ----------

  TextEditingController _commentFor(int loopingId, int itemId) =>
      _commentCtrls.putIfAbsent(HotelAnswerModel.keyOf(loopingId, itemId), () {
        final item = _vm.items.firstWhere((i) => i.id == itemId);
        final c = TextEditingController(
            text: _vm.answerOf(loopingId, itemId)?.comment ?? '');
        c.addListener(() => _vm.setComment(loopingId, item, c.text));
        return c;
      });

  static String _roomKey(int loopingId) => 'room_$loopingId';
  static String _sectionKey(int loopingId, HotelSectionModel? s) =>
      'sec_${loopingId}_${s?.id ?? -1}';

  void _toggle(String key) => setState(() {
        if (!_expanded.remove(key)) _expanded.add(key);
      });

  Future<void> _addRoom() async {
    final error = await _vm.addRoom(_newRoomCtrl.text);
    if (!mounted) return;
    if (error != null) {
      setState(() => _roomError = error);
      return;
    }
    final added = _vm.rooms.last;
    _newRoomCtrl.clear();
    FocusScope.of(context).unfocus();
    setState(() {
      _roomError = null;
      _expanded.add(_roomKey(added.loopingId)); // open the new room
    });
  }

  Future<void> _renameRoom(HotelRoomModel room) async {
    final ctrl = TextEditingController(text: room.roomNo);
    String? error;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) {
          Future<void> save() async {
            final e = await _vm.renameRoom(room.loopingId, ctrl.text);
            if (e == null) {
              if (ctx.mounted) Navigator.pop(ctx);
            } else {
              setDialog(() => error = e);
            }
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Text('Room number'),
            content: TextField(
              controller: ctrl,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              onSubmitted: (_) => save(),
              decoration: _inputDecoration(hint: 'Enter Room Number')
                  .copyWith(errorText: error),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              TextButton(onPressed: save, child: const Text('Save')),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmRemoveRoom(HotelRoomModel room) async {
    final answered = _vm.answeredInRoom(room.loopingId);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Remove ${room.label()}?'),
        content: Text(answered == 0
            ? 'This room has no answers yet.'
            : 'The $answered answer(s), comments and photos of this room will be deleted.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: kBbaError),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    _commentCtrls.removeWhere((k, c) {
      final drop = k.startsWith('${room.loopingId}:');
      if (drop) c.dispose();
      return drop;
    });
    _expanded.removeWhere((k) =>
        k == _roomKey(room.loopingId) || k.startsWith('sec_${room.loopingId}_'));
    await _vm.removeRoom(room.loopingId);
  }

  /// Like the web form:
  ///   [ Enter Room Number ] [Add Room]
  ///   ROOM: 110 🗑   → BATHROOM / KITCHEN / SLEEPING ROOM (parent_id set)
  ///   ROOM: 201 🗑
  ///   LIVING ROOM, EXTERIOR, GENERAL, COMMON AREAS AND EXITS (parent_id null)
  Widget _buildItemsStep() {
    if (_vm.items.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          BbaSectionCard(
            title: 'Inspection items not available',
            icon: Icons.cloud_download_outlined,
            subtitle: 'Connect to the internet and sync Hotel from the Dashboard '
                'to download the sections and items.',
            children: [],
          ),
        ],
      );
    }

    final c = _vm.checklist;
    return ListView(
      key: const PageStorageKey('hotel_items'),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: [
        if (c.hasRoomSections) ...[
          _buildAddRoomBar(),
          if (_vm.rooms.isEmpty) _buildNoRoomsHint(c.roomGroups),
          for (final room in _vm.rooms) _buildRoomPanel(room, c.roomGroups),
        ],
        for (final g in c.generalGroups)
          _buildSectionPanel(HotelInspectionViewModel.generalLoopingId, g),
      ],
    );
  }

  Widget _buildAddRoomBar() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: TextField(
              controller: _newRoomCtrl,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _addRoom(),
              onChanged: (_) {
                if (_roomError != null) setState(() => _roomError = null);
              },
              style: const TextStyle(fontSize: 14, color: kBbaTextDark),
              decoration: _inputDecoration(hint: 'Enter Room Number')
                  .copyWith(errorText: _roomError),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            height: 47,
            child: ElevatedButton(
              onPressed: _addRoom,
              style: ElevatedButton.styleFrom(
                backgroundColor: kBbaTeal,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              child: const Text('Add Room'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoRoomsHint(List<HotelItemGroup> roomGroups) {
    final names = roomGroups
        .map((g) => g.section?.name ?? '')
        .where((n) => n.isNotEmpty)
        .join(', ');
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kBbaStepInactive,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, color: kBbaPrimary, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'No rooms added. Enter a room number and tap Add Room'
              '${names.isEmpty ? '' : ' to inspect $names'}.',
              style: const TextStyle(fontSize: 13, color: kBbaTextDark, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }

  /// White panel with a tappable header; [body] only when expanded.
  Widget _panel({required Widget header, Widget? body, bool nested = false}) {
    return Container(
      margin: EdgeInsets.only(bottom: nested ? 10 : 12),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: nested ? const Color(0xFFF7F9FC) : Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: kBbaCardBorder),
        boxShadow: nested
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          if (body != null) ...[
            const Divider(height: 1, color: kBbaCardBorder),
            Padding(padding: EdgeInsets.all(nested ? 10 : 12), child: body),
          ],
        ],
      ),
    );
  }

  /// "ROOM: 110 🗑 ✎ ........ 3/27 ⌄"
  Widget _panelHeader({
    required String title,
    required bool expanded,
    required VoidCallback onTap,
    required int done,
    required int total,
    List<Widget> actions = const [],
    bool error = false,
  }) {
    final all = total > 0 && done >= total;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 50),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        title.toUpperCase(),
                        style: TextStyle(
                          color: error ? kBbaError : _kPanelTitle,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    ...actions,
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: all ? kBbaSuccess : kBbaStepInactive,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$done/$total',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: all ? Colors.white : kBbaPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              Icon(expanded ? Icons.expand_less : Icons.expand_more,
                  color: kBbaTextMuted),
            ],
          ),
        ),
      ),
    );
  }

  Widget _headerIcon(IconData icon, Color color, String tooltip, VoidCallback onTap) =>
      IconButton(
        tooltip: tooltip,
        onPressed: onTap,
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
        icon: Icon(icon, size: 19, color: color),
      );

  /// One added room → its sections (BATHROOM, KITCHEN, SLEEPING ROOM).
  Widget _buildRoomPanel(HotelRoomModel room, List<HotelItemGroup> groups) {
    final key = _roomKey(room.loopingId);
    final open = _expanded.contains(key);
    final total = groups.fold<int>(0, (s, g) => s + g.items.length);
    return _panel(
      header: _panelHeader(
        title: room.title,
        error: _itemsShowErrors && room.roomNo.trim().isEmpty,
        expanded: open,
        onTap: () => _toggle(key),
        done: _vm.answeredInRoom(room.loopingId),
        total: total,
        actions: [
          const SizedBox(width: 6),
          _headerIcon(Icons.delete, kBbaError, 'Remove room',
              () => _confirmRemoveRoom(room)),
          _headerIcon(Icons.edit_outlined, kBbaTextMuted, 'Change room number',
              () => _renameRoom(room)),
        ],
      ),
      body: open
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final g in groups)
                  _buildSectionPanel(room.loopingId, g, nested: true),
              ],
            )
          : null,
    );
  }

  /// One section ("LIVING ROOM", or "BATHROOM" inside a room) with its items.
  Widget _buildSectionPanel(int loopingId, HotelItemGroup g, {bool nested = false}) {
    final key = _sectionKey(loopingId, g.section);
    final open = _expanded.contains(key);
    final done = g.items.where((i) => _vm.isAnswered(loopingId, i)).length;
    final title = g.section?.name.isNotEmpty == true ? g.section!.name : 'Other items';
    final notes = g.section?.noteLines ?? const <String>[];

    return _panel(
      nested: nested,
      header: _panelHeader(
        title: title,
        expanded: open,
        onTap: () => _toggle(key),
        done: done,
        total: g.items.length,
      ),
      body: open
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < g.items.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _buildItemCard(loopingId, i + 1, g.items[i]),
                  ),
                if (notes.isNotEmpty) _buildSectionNotes(notes),
              ],
            )
          : null,
    );
  }

  /// Section footnotes from the API ("* …", "** …").
  Widget _buildSectionNotes(List<String> notes) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFFFE082)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final n in notes)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text(n,
                  style: const TextStyle(
                      fontSize: 12.5, height: 1.35, color: kBbaTextDark)),
            ),
        ],
      ),
    );
  }

  String _itemMark(int number, HotelItemModel item) {
    final code = item.code?.trim() ?? '';
    return code.isEmpty ? '$number' : code;
  }

  String _itemTitle(String mark, String name) {
    final n = name.trim();
    if (!n.startsWith(mark)) return n;
    return n.substring(mark.length).replaceFirst(RegExp(r'^\s*[>.:\-)]?\s*'), '');
  }

  /// Teal header "1 > Item name", then ✓ / ✗, Comments, 4 photo slots.
  Widget _buildItemCard(int loopingId, int number, HotelItemModel item) {
    final a = _vm.answerOf(loopingId, item.id);
    final isNo = item.hasYesNo && a?.status == 'N';
    final mark = _itemMark(number, item);
    final photoCount = (a?.photos ?? const <String?>[])
        .where((p) => p != null && p.isNotEmpty)
        .length;

    final comment = item.hasText
        ? TextField(
            key: ValueKey('comment_${loopingId}_${item.id}'),
            controller: _commentFor(loopingId, item.id),
            minLines: 2,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(fontSize: 14, color: kBbaTextDark),
            decoration: _inputDecoration(hint: 'Comments..'),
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
          Container(
            color: kBbaTeal,
            padding: const EdgeInsets.all(12),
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
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
            child: LayoutBuilder(builder: (context, c) {
              final wide = c.maxWidth >= 640;
              final left = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (item.hasYesNo) ...[
                    _yesNoButtons(loopingId, item, a?.status),
                    const SizedBox(height: 12),
                  ],
                  if (!wide && comment != null) ...[
                    comment,
                    const SizedBox(height: 12),
                  ],
                  _buildPhotoSlots(loopingId, item),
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

  /// ✓ (green when selected) / ✗ (red). Tap the selected one again to clear.
  Widget _yesNoButtons(int loopingId, HotelItemModel item, String? status) {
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
            onTap: () => _vm.toggleStatus(loopingId, item, code),
            child: Container(
              width: 46,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: selected ? color : const Color(0xFFCCCCCC)),
              ),
              child: Icon(icon, size: 20, color: selected ? Colors.white : kBbaTextDark),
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

  Future<void> _pickPhoto(
      int loopingId, HotelItemModel item, int slot, ImageSource source) async {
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
      await _vm.setPhoto(loopingId, item, slot, file.path);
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

  Widget _buildPhotoSlots(int loopingId, HotelItemModel item) {
    final photos = _vm.answerOf(loopingId, item.id)?.photos;
    return Wrap(
      spacing: 18,
      runSpacing: 12,
      children: List.generate(
        _kPhotoSlots,
        (slot) => _photoSlot(loopingId, item, slot, photos?[slot]),
      ),
    );
  }

  static const double _kSlotWidth = 80;

  Widget _photoSlot(int loopingId, HotelItemModel item, int slot, String? path) {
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
                    child: const Icon(Icons.broken_image_outlined, color: kBbaTextMuted),
                  ),
                ),
              ),
            ),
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
                        color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
              ),
            ),
            Positioned(
              top: -8,
              right: -8,
              child: InkWell(
                onTap: () => _vm.removePhoto(loopingId, item, slot),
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
              () => _pickPhoto(loopingId, item, slot, ImageSource.camera)),
          const SizedBox(width: 8),
          _photoButton(Icons.image_outlined, 'Gallery (photo ${slot + 1})',
              () => _pickPhoto(loopingId, item, slot, ImageSource.gallery)),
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

  Widget _buildViolationsCard() {
    final missing = _finalShowErrors && _vm.violations == null;
    Widget radio(String value) => InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => _vm.setViolations(value),
          child: Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Radio<String>(
                  value: value,
                  groupValue: _vm.violations,
                  activeColor: kBbaPrimary,
                  visualDensity: VisualDensity.compact,
                  onChanged: _vm.setViolations,
                ),
                Text(value,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600, color: kBbaTextDark)),
              ],
            ),
          ),
        );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: missing ? kBbaError : kBbaCardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(HotelReportPdf.violationsText,
              style: TextStyle(fontSize: 14, height: 1.4, color: kBbaTextDark)),
          const SizedBox(height: 8),
          Row(children: [
            radio(HotelInspectionViewModel.violationsYes),
            radio(HotelInspectionViewModel.violationsNo),
          ]),
          if (missing)
            const Text('Please select Yes or No',
                style: TextStyle(color: kBbaError, fontSize: 12)),
          const SizedBox(height: 8),
          const Text(HotelReportPdf.certifyText,
              style: TextStyle(
                  fontSize: 13, fontStyle: FontStyle.italic, color: kBbaTextMuted)),
        ],
      ),
    );
  }

  Widget _buildSignatureCard({required String title, required bool inspector}) {
    final path = inspector ? _vm.inspectorSignPath : _vm.representativeSignPath;
    final date = inspector ? _vm.inspectorSignDate : _vm.representativeSignDate;
    final name = inspector ? _vm.inspectorName : _vm.representativeName;
    final signMissing = _finalShowErrors && path == null;
    final nameMissing = _finalShowErrors && name.trim().isEmpty;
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
            key: ValueKey(inspector ? 'hotel_sig_inspector' : 'hotel_sig_representative'),
            imagePath: path,
            onSigned: (png) async {
              try {
                await _vm.setSignature(inspector: inspector, png: png);
              } catch (e) {
                debugPrint('❌ Save signature error: $e');
                if (mounted) _showSnack('Could not save the signature.', isError: true);
              }
            },
            onCleared: () => _vm.clearSignature(inspector: inspector),
          ),
          if (signMissing)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('Signature is required',
                  style: TextStyle(color: kBbaError, fontSize: 12)),
            ),
          const SizedBox(height: 14),
          _labeled(
            'Name',
            required: true,
            child: TextField(
              controller: inspector ? _inspectorNameCtrl : _representativeNameCtrl,
              textCapitalization: TextCapitalization.words,
              style: const TextStyle(fontSize: 14, color: kBbaTextDark),
              decoration: _inputDecoration(
                hint: inspector ? 'Inspector name' : 'Representative name',
                prefixIcon: Icons.person_outline,
              ).copyWith(errorText: nameMissing ? 'Name is required' : null),
            ),
          ),
          const SizedBox(height: 14),
          _labeled(
            'Date',
            required: true,
            child: _dateField(
              value: date,
              error: dateMissing ? 'Date is required' : null,
              onPicked: (d) => _vm.setSignDate(inspector: inspector, date: d),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFinalSubmitStep() {
    return LayoutBuilder(builder: (context, c) {
      final inspectorCard =
          _buildSignatureCard(title: 'Inspector Signature', inspector: true);
      final repCard =
          _buildSignatureCard(title: 'Representative Signature', inspector: false);
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          _buildViolationsCard(),
          const SizedBox(height: 16),
          if (c.maxWidth >= 640)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: inspectorCard),
                const SizedBox(width: 16),
                Expanded(child: repCard),
              ],
            )
          else ...[
            inspectorCard,
            const SizedBox(height: 16),
            repCard,
          ],
        ],
      );
    });
  }

  Future<void> _onSubmit() async {
    FocusScope.of(context).unfocus();
    if (!_validateStep(0) || !_validateStep(1) || !_validateStep(2)) return;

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
      HotelReportPdf.build(await _vm.buildReportData());

  Future<void> _emailReport() async {
    try {
      final bytes = await (_reportFuture ??= _generateReport());
      await Printing.sharePdf(
        bytes: bytes,
        filename: _vm.reportFileName(),
        subject: 'Hotel Inspection Report - ${_vm.establishmentName}',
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
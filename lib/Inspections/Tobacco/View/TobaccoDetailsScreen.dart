import 'package:flutter/material.dart';
// VoiceReply: whichever of these declares / exports it (same as Dashboard).
import 'package:quincy/AI/AIBrain.dart' show VoiceReply;
import 'package:quincy/AI/SubmitFlowReply.dart' show VoiceReply;
import 'package:quincy/AI/TobaccoVoiceCommands.dart';
import 'package:quincy/Dashboard/View/AIGuidePanel.dart';
import 'package:quincy/Dashboard/ViewModel/VoiceAssistantViewModel.dart';
import 'package:quincy/Inspections/Tobacco/Model/TobaccoPermitModel.dart';
import 'package:quincy/Inspections/Tobacco/View/Widgets/TobaccoEstablishmentTab.dart';
import 'package:quincy/Inspections/Tobacco/View/Widgets/TobaccoInspectionFormTab.dart';
import 'package:quincy/Inspections/Tobacco/View/widgets/TobaccoFinalSubmitTab.dart';
import 'package:quincy/Inspections/Tobacco/View/widgets/TobaccoEmailTab.dart';

import 'package:quincy/Inspections/Tobacco/View/widgets/TobaccoTheme.dart';
import 'package:quincy/Inspections/Tobacco/ViewModel/TobaccoInspectionViewModel.dart';



/// Tobacco inspection: 1. Establishment → 2. Inspection Form → 3. Final Submit
/// (no Temperature tab).
///
/// Path: lib/Inspections/Tobacco/View/TobaccoDetailsScreen.dart
///
/// * From the permit list   → scheduleId 0.
/// * From the schedule list → scheduleId = schedule.id.
/// * [inspectionId]         → resume a saved inspection.
/// * [enableVoice]          → AI Guide (AI mode): "question 5 yes",
///   "24 B no", "next", "submit" … see [TobaccoVoiceCommands].
class TobaccoDetailsScreen extends StatefulWidget {
  const TobaccoDetailsScreen({
    super.key,
    this.mode = TobaccoInspectionEntryMode.newInspection,
    this.permit,
    this.permitId,
    this.scheduleId = 0,
    this.inspectionId,
    this.inspectorId,
    this.enableVoice = false,
  });

  final TobaccoInspectionEntryMode mode;
  final TobaccoPermitModel? permit;
  final int? permitId;
  final int scheduleId;
  final String? inspectionId;

  /// Pre-selects this inspector (e.g. the schedule's inspector).
  final int? inspectorId;

  /// AI Guide on this screen (Dashboard passes true in AI mode).
  final bool enableVoice;

  @override
  State<TobaccoDetailsScreen> createState() => _TobaccoDetailsScreenState();
}

class _TobaccoDetailsScreenState extends State<TobaccoDetailsScreen> {
  late final TobaccoInspectionViewModel _vm;
  VoiceAssistantViewModel? _voiceVM;
  late final TobaccoVoiceCommands _voice;

  /// Submit is running (bottom bar shows a spinner, buttons disabled).
  bool _submitting = false;

  static const _steps = [
    'Establishment',
    'Inspection Form',
    'Final Submit',
    'Email',
  ];

  @override
  void initState() {
    super.initState();
    _vm = TobaccoInspectionViewModel(
      permit: widget.permit,
      permitId: widget.permitId,
      scheduleId: widget.scheduleId,
      inspectionId: widget.inspectionId,
      preferredInspectorId: widget.inspectorId,
      resume: widget.mode == TobaccoInspectionEntryMode.resume,
    );
    _voice = TobaccoVoiceCommands(_vm);
    _vm.init();

    if (widget.enableVoice) {
      final voice = _voiceVM = VoiceAssistantViewModel();
      voice.onCommand = _handleVoice;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await voice.init();
      });
    }
  }

  @override
  void dispose() {
    _voiceVM?.dispose();
    _vm.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ AI Guide

  Future<VoiceReply> _handleVoice(String text) async {
    final r = await _voice.handle(text);
    if (!mounted) return const VoiceReply('');
    switch (r.action) {
      case TobaccoVoiceAction.none:
        return VoiceReply(r.say, keepListening: r.keepListening);
      case TobaccoVoiceAction.closePanel:
        return VoiceReply(r.say,
            keepListening: false, afterSpeak: () async => _voiceVM?.closePanel());
      case TobaccoVoiceAction.previewPdf:
        return VoiceReply(r.say, keepListening: false, afterSpeak: () async {
          await _voiceVM?.closePanel();
          await _vm.flush();
          await _vm.goToStep(TobaccoInspectionViewModel.stepEmail);
        });
      case TobaccoVoiceAction.submit:
        return VoiceReply(r.say, keepListening: false, afterSpeak: _submit);
    }
    // ignore: dead_code
    return VoiceReply(r.say);
  }

  /// Leaving Establishment (any tab tap) first checks the 4 required
  /// fields – red "is required" lines appear on the tab – and saves.
  Future<bool> _leaveEstablishment() async {
    if (_vm.step != TobaccoInspectionViewModel.stepEstablishment) return true;
    final err = await _vm.validateAndSaveEstablishment();
    if (err == null || !mounted) return err == null;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(err)));
    return false;
  }

  Future<void> _goToTab(int i) async {
    if (i == _vm.step) return;
    if (!await _leaveEstablishment()) return;
    await _vm.goToStep(i);
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      await _vm.flush();
      final msg = await _vm.submit();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      if (_vm.inspection?.isCompleted ?? false) {
        Navigator.of(context).maybePop();
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  // ------------------------------------------------------------------ UI

  @override
  Widget build(BuildContext context) {
    final voice = _voiceVM;
    return Scaffold(
      backgroundColor: TbColors.page,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [TbColors.appBarStart, TbColors.appBarEnd],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
          ),
        ),
        title: ListenableBuilder(
          listenable: _vm,
          builder: (_, __) {
            final ins = _vm.inspection;
            final sub = ins == null
                ? ''
                : _vm.isSaved
                    ? 'Incomplete · ${ins.inspectionId}'
                    : 'New · ${ins.businessName}';
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Tobacco Inspection',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                if (sub.isNotEmpty)
                  Text(sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 11, color: Colors.white70)),
              ],
            );
          },
        ),
        actions: [
          ListenableBuilder(
            listenable: _vm,
            builder: (_, __) => (_vm.inspection?.scheduleId ?? _vm.scheduleId) > 0
                ? Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Chip(
                      visualDensity: VisualDensity.compact,
                      backgroundColor: Colors.white24,
                      side: BorderSide.none,
                      label: Text('Schedule #${_vm.submitScheduleId}',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 12)),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          // AI Guide in the app bar so it never covers Next / Submit.
          if (voice != null)
            ListenableBuilder(
              listenable: voice,
              builder: (_, __) => voice.isPanelOpen
                  ? const SizedBox.shrink()
                  : TextButton.icon(
                      style: TextButton.styleFrom(foregroundColor: Colors.white),
                      onPressed: voice.openPanel,
                      icon: const Icon(Icons.support_agent),
                      label: const Text('AI Guide'),
                    ),
            ),
        ],
      ),
      // Back / Next / Submit – same buttons and colours as the Food screens.
      bottomNavigationBar: ListenableBuilder(
        listenable: _vm,
        builder: (_, __) => (_vm.loading || _vm.inspection == null)
            ? const SizedBox.shrink()
            : _buildBottomBar(),
      ),
      body: Stack(
        children: [
          ListenableBuilder(
            listenable: _vm,
            builder: (context, _) {
              if (_vm.loading) {
                return const Center(
                    child: CircularProgressIndicator(color: TbColors.teal));
              }
              if (_vm.inspection == null) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_vm.error ?? 'Inspection not found.',
                        textAlign: TextAlign.center),
                  ),
                );
              }
              return Column(
                children: [
                  _StepHeader(
                    titles: _steps,
                    current: _vm.step,
                    enabled: _vm.isSaved,
                    onTap: _goToTab,
                    isDone: _vm.isStepDone,
                  ),
                  Expanded(
                    child: IndexedStack(
                      index: _vm.step,
                      children: [
                        TobaccoEstablishmentTab(vm: _vm),
                        TobaccoInspectionFormTab(vm: _vm),
                        TobaccoFinalSubmitTab(vm: _vm),
                        // Built only while selected → fresh PDF each time.
                        _vm.step == TobaccoInspectionViewModel.stepEmail
                            ? TobaccoEmailTab(vm: _vm)
                            : const SizedBox.shrink(),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
          if (voice != null)
            ListenableBuilder(
              listenable: voice,
              builder: (_, __) => voice.isPanelOpen
                  ? Positioned(
                      left: 12,
                      right: 12,
                      bottom: 12 + MediaQuery.paddingOf(context).bottom,
                      child: AIGuidePanel(vm: voice),
                    )
                  : const SizedBox.shrink(),
            ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ Bottom bar

  /// Same design as the Food / Mobile Food / Temp Food bottom bar:
  /// outlined "Back" + blue "Next: …" / "Submit" button.
  Widget _buildBottomBar() {
    final step = _vm.step;
    final isFirst = step == 0;
    final isFinal = step == _steps.indexOf('Final Submit'); // index 2
    final isLast = step == _steps.length - 1; // Email: PDF tab has its tools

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
                    onPressed: _submitting ? null : () => _goToTab(step - 1),
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Back'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _kStepPrimary,
                      side: const BorderSide(color: _kStepPrimary),
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              if (!isFirst && !isLast) const SizedBox(width: 12),
              if (!isLast)
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _submitting
                        ? null
                        : (isFinal ? _submit : () => _goToTab(step + 1)),
                    icon: _submitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : Icon(isFinal
                            ? Icons.check_circle_outline
                            : Icons.arrow_forward),
                    label: Text(_submitting
                        ? 'Submitting...'
                        : (isFinal ? 'Submit' : 'Next: ${_steps[step + 1]}')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _kStepPrimary,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: _kStepPrimary.withOpacity(0.6),
                      disabledForegroundColor: Colors.white,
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

// Step header colours – same as the Food / Mobile Food / Temp Food screens.
const _kStepPrimary = Color(0xFF1565C0);
const _kStepPrimaryLight = Color(0xFF1E88E5);
const _kStepInactive = Color(0xFFDCEAFB);

/// Step tabs exactly like the Food inspection:
/// 1 Establishment · 2 Inspection Form · 3 Final Submit · 4 Email.
/// Current tab dark blue with a white number circle; other tabs light blue;
/// done tabs show a blue check circle. Scrolls so the current tab is visible.
class _StepHeader extends StatefulWidget {
  const _StepHeader({
    required this.titles,
    required this.current,
    required this.enabled,
    required this.onTap,
    required this.isDone,
  });

  final List<String> titles;
  final int current;
  final bool enabled;
  final ValueChanged<int> onTap;
  final bool Function(int step) isDone;

  @override
  State<_StepHeader> createState() => _StepHeaderState();
}

class _StepHeaderState extends State<_StepHeader> {
  final ScrollController _ctrl = ScrollController();

  @override
  void didUpdateWidget(covariant _StepHeader old) {
    super.didUpdateWidget(old);
    if (old.current != widget.current) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollTo());
    }
  }

  /// Keeps the current tab in view (same as Food's _scrollStepIntoView).
  void _scrollTo() {
    if (!mounted || !_ctrl.hasClients || widget.titles.length < 2) return;
    final max = _ctrl.position.maxScrollExtent;
    final target = (max / (widget.titles.length - 1)) * widget.current;
    _ctrl.animateTo(
      target.clamp(0.0, max),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final titles = widget.titles;
    return Container(
      color: Colors.white,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: SingleChildScrollView(
        controller: _ctrl,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: List.generate(titles.length, (i) {
            final isActive = i == widget.current;
            final isDone = !isActive && widget.isDone(i);

            return Padding(
              padding: EdgeInsets.only(right: i == titles.length - 1 ? 0 : 8),
              child: Material(
                color: isActive ? _kStepPrimary : _kStepInactive,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  // Every tab is tappable; leaving Establishment validates it.
                  onTap: () => widget.onTap(i),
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
                                : (isDone ? _kStepPrimaryLight : Colors.white),
                          ),
                          child: isDone
                              ? const Icon(Icons.check,
                                  size: 16, color: Colors.white)
                              : Text(
                                  '${i + 1}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: isActive
                                        ? _kStepPrimary
                                        : _kStepPrimaryLight,
                                  ),
                                ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          titles[i],
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight:
                                isActive ? FontWeight.w700 : FontWeight.w600,
                            color: isActive ? Colors.white : _kStepPrimary,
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
}
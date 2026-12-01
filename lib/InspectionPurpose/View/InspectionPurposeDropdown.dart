import 'package:flutter/material.dart';

import 'package:quincy/InspectionPurpose/Model/InspectionPurposeModel.dart';
import 'package:quincy/InspectionPurpose/ViewModel/InspectionPurposeViewModel.dart';

/// "Purpose of Inspection" dropdown for any inspection type.
///
/// The list comes from the inspection_purposes table (synced on the
/// Dashboard); if nothing is saved yet it is downloaded once. The value is
/// the purpose id. A saved purpose that is no longer in the list (old
/// inspection, or saved by name only) is still shown, so it is not lost.
///
/// ```dart
/// InspectionPurposeDropdown(
///   module: InspectionPurposeModule.food,
///   value: _purposeId,
///   savedName: _purposeName,        // optional (old rows saved the name)
///   decoration: _inputDecoration(hint: 'Select purpose'),
///   onChanged: (p) => setState(() { _purposeId = p?.id; _purposeName = p?.name; }),
/// )
/// ```
class InspectionPurposeDropdown extends StatefulWidget {
  final InspectionPurposeModule module;
  final int? value;

  /// Name saved with the inspection, used when [value] is null or not in
  /// the list.
  final String? savedName;
  final ValueChanged<InspectionPurposeModel?> onChanged;
  final InputDecoration? decoration;
  final bool required;
  final bool enabled;

  /// Show the "required" error now (e.g. after Submit was tapped).
  final bool showError;

  /// Called once the list is loaded (e.g. to resolve a saved name to an id).
  final ValueChanged<List<InspectionPurposeModel>>? onLoaded;

  const InspectionPurposeDropdown({
    super.key,
    required this.module,
    required this.value,
    required this.onChanged,
    this.savedName,
    this.decoration,
    this.required = false,
    this.enabled = true,
    this.showError = false,
    this.onLoaded,
  });

  @override
  State<InspectionPurposeDropdown> createState() =>
      _InspectionPurposeDropdownState();
}

class _InspectionPurposeDropdownState extends State<InspectionPurposeDropdown> {
  List<InspectionPurposeModel> _list = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant InspectionPurposeDropdown old) {
    super.didUpdateWidget(old);
    if (old.module != widget.module) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final list = await InspectionPurposeViewModel.loadFor(widget.module);
    if (!mounted) return;
    setState(() {
      _list = list;
      _loading = false;
    });
    widget.onLoaded?.call(list);
  }

  @override
  Widget build(BuildContext context) {
    final selected = findInspectionPurpose(_list,
        id: widget.value, name: widget.savedName);

    // Keep a saved purpose visible even if it left the list.
    final items = [..._list];
    InspectionPurposeModel? extra;
    if (selected == null &&
        ((widget.value ?? 0) > 0 || (widget.savedName ?? '').trim().isNotEmpty)) {
      extra = InspectionPurposeModel(
        id: (widget.value ?? 0) > 0 ? widget.value! : -1,
        name: (widget.savedName ?? '').trim().isNotEmpty
            ? widget.savedName!.trim()
            : 'Purpose #${widget.value}',
      );
      items.add(extra);
    }
    final value = selected?.id ?? extra?.id;

    final base = widget.decoration ??
        const InputDecoration(border: OutlineInputBorder(), isDense: true);
    final hint = _loading
        ? 'Loading…'
        : (_list.isEmpty
            ? 'No purposes – sync on the Dashboard'
            : (base.hintText ?? 'Select purpose'));
    final missing = widget.required && widget.showError && value == null;

    return DropdownButtonFormField<int>(
      key: ValueKey('purpose_${widget.module.key}_${value ?? 'none'}_${items.length}'),
      value: value,
      isExpanded: true,
      icon: _loading
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.keyboard_arrow_down),
      decoration: base.copyWith(
        hintText: hint,
        errorText: missing ? 'Purpose of Inspection is required' : null,
      ),
      validator: widget.required
          ? (v) => v == null ? 'Purpose of Inspection is required' : null
          : null,
      onTap: () => FocusScope.of(context).unfocus(),
      items: [
        for (final p in items)
          DropdownMenuItem<int>(
            value: p.id,
            child: Text(p.name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14)),
          ),
      ],
      onChanged: !widget.enabled || _loading
          ? null
          : (id) {
              FocusScope.of(context).unfocus();
              widget.onChanged(id == null
                  ? null
                  : items.firstWhere((p) => p.id == id,
                      orElse: () => InspectionPurposeModel(id: id, name: '')));
            },
    );
  }
}

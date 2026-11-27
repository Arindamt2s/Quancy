import 'package:flutter/material.dart';

import 'package:quincy/Inspections/BodyArt/Model/BodyArtPermitModel.dart';
import 'package:quincy/Inspections/BodyArt/View/BodyArtDetailsScreen.dart';
import 'package:quincy/Inspections/BodyArt/ViewModel/BodyArtPermitViewModel.dart';

// ---------------- Theme (same as Food permit list) ----------------
const _kPrimary = Color(0xFF1565C0);
const _kPrimaryLight = Color(0xFF1E88E5);
const _kBackground = Color(0xFFF5F7FA);
const _kTextDark = Color(0xFF1A2B3C);
const _kTextMuted = Color(0xFF6B7A90);

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "2026-07-23" / "2026-07-23T10:00:00Z" → "Jul 23, 2026"
String _formatDate(String? raw) {
  if (raw == null || raw.trim().isEmpty) return '';
  final d = DateTime.tryParse(raw);
  if (d == null) return raw;
  return '${_months[d.month - 1]} ${d.day.toString().padLeft(2, '0')}, ${d.year}';
}

/// "11:30:00" → "11:30 AM"
String _formatTime(String? raw) {
  if (raw == null || raw.trim().isEmpty) return '';
  final parts = raw.split(':');
  final h = int.tryParse(parts[0]);
  final m = parts.length > 1 ? int.tryParse(parts[1]) : 0;
  if (h == null || m == null) return raw;
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$h12:${m.toString().padLeft(2, '0')} ${h < 12 ? 'AM' : 'PM'}';
}

String _hours(Map<String, dynamic> raw, String from, String to) {
  final f = _formatTime(raw[from]?.toString());
  final t = _formatTime(raw[to]?.toString());
  if (f.isEmpty && t.isEmpty) return '';
  return '$f – $t';
}

String _permitDate(BodyArtPermitModel p) =>
    _formatDate(p.date ?? p.createdAt);

/// "facility_name" → "Facility Name"
String _label(String key) => key
    .replaceAll('_', ' ')
    .split(' ')
    .where((w) => w.isNotEmpty)
    .map((w) => w[0].toUpperCase() + w.substring(1))
    .join(' ');

/// Body Art permits list (offline-first), opened from Dashboard → Body Art.
class BodyArtPermitListScreen extends StatefulWidget {
  const BodyArtPermitListScreen({
    super.key,
    this.viewModel,
    this.initialQuery,
    this.highlightPermitId,
    this.onPermitTap,
  });

  /// Pass the Dashboard's ViewModel to reuse already-synced data.
  final BodyArtPermitViewModel? viewModel;
  final String? initialQuery;
  final int? highlightPermitId;

  /// Called from "Start New Inspection". Null → opens [BodyArtDetailsScreen].
  final void Function(BodyArtPermitModel permit)? onPermitTap;

  @override
  State<BodyArtPermitListScreen> createState() =>
      _BodyArtPermitListScreenState();
}

class _BodyArtPermitListScreenState extends State<BodyArtPermitListScreen> {
  late final BodyArtPermitViewModel _vm;
  late final bool _ownsVm;
  final TextEditingController _searchCtrl = TextEditingController();

  String get _query => _searchCtrl.text.trim();

  @override
  void initState() {
    super.initState();
    _ownsVm = widget.viewModel == null;
    _vm = widget.viewModel ?? BodyArtPermitViewModel();

    final q = widget.initialQuery ?? '';
    _searchCtrl.text = q;
    _vm.setQuery(q);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (_ownsVm) {
        await _vm.init();
      } else if (!_vm.initialised) {
        await _vm.loadFromDb();
      }
      if (!mounted) return;

      final id = widget.highlightPermitId;
      if (id == null) return;
      final permit = _vm.byId(id);
      if (permit != null) {
        await Future.delayed(const Duration(milliseconds: 300));
        if (mounted) _showPermitDetails(permit);
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    if (_ownsVm) _vm.dispose();
    super.dispose();
  }

  // ---------------- Actions ----------------

  void _showPermitDetails(BodyArtPermitModel permit) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => BodyArtPermitDetailsSheet(
        permit: permit,
        onStartInspection: () {
          Navigator.pop(sheetContext);
          if (widget.onPermitTap != null) {
            widget.onPermitTap!(permit);
          } else {
            _startInspection(permit);
          }
        },
      ),
    );
  }

  void _startInspection(BodyArtPermitModel permit) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BodyArtDetailsScreen(
          mode: BodyArtInspectionEntryMode.newInspection,
          permit: permit,
          permitId: permit.id,
        ),
      ),
    );
  }

  // ---------------- UI ----------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBackground,
      body: ListenableBuilder(
        listenable: _vm,
        builder: (context, _) {
          final filtered = _vm.permits;
          return Column(
            children: [
              _buildHeader(_vm.totalCount, filtered.length),
              if (_vm.isLoading && _vm.hasData)
                const LinearProgressIndicator(minHeight: 2, color: _kPrimary),
              if (_vm.isOffline && _vm.hasData) _buildOfflineBanner(),
              Expanded(child: _buildBody(filtered)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader(int total, int shown) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [_kPrimaryLight, _kPrimary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    onPressed: () => Navigator.maybePop(context),
                  ),
                  const SizedBox(width: 4),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Body Art Permits',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Select a permit to start a new inspection',
                          style: TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _query.isEmpty ? '$total' : '$shown / $total',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: _buildSearchField(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchField() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: TextField(
        controller: _searchCtrl,
        onChanged: _vm.setQuery,
        textInputAction: TextInputAction.search,
        style: const TextStyle(fontSize: 15, color: _kTextDark),
        decoration: InputDecoration(
          hintText: 'Search facility, permit #, address, applicant',
          hintStyle: const TextStyle(color: _kTextMuted, fontSize: 14),
          prefixIcon: const Icon(Icons.search, color: _kPrimary),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close, color: _kTextMuted),
                  onPressed: () {
                    _searchCtrl.clear();
                    _vm.setQuery('');
                    FocusScope.of(context).unfocus();
                  },
                ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
        ),
      ),
    );
  }

  Widget _buildOfflineBanner() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.orange.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off, size: 18, color: Colors.orange.shade800),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Offline – showing saved permits',
              style: TextStyle(color: Colors.orange.shade900, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(List<BodyArtPermitModel> filtered) {
    if (!_vm.initialised || (_vm.isLoading && !_vm.hasData)) {
      return const Center(child: CircularProgressIndicator(color: _kPrimary));
    }

    if (!_vm.hasData) {
      return _buildEmptyState(
        icon: Icons.inventory_2_outlined,
        title: 'No permits saved',
        message: _vm.error ?? 'Pull down to download permits.',
        onRefresh: _vm.refresh,
      );
    }

    if (filtered.isEmpty) {
      return _buildEmptyState(
        icon: Icons.search_off,
        title: 'No matching permits',
        message: 'Nothing matches "$_query". Try another search.',
      );
    }

    return RefreshIndicator(
      color: _kPrimary,
      onRefresh: _vm.refresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        itemCount: filtered.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          final p = filtered[i];
          return _PermitCard(
            permit: p,
            formattedDate: _permitDate(p),
            location: p.cityStateZip,
            query: _query,
            isHighlighted: p.id == widget.highlightPermitId,
            onTap: () => _showPermitDetails(p),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String message,
    Future<void> Function()? onRefresh,
  }) {
    final content = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 80),
        Center(
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 44, color: _kPrimary),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: _kTextDark,
          ),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _kTextMuted, fontSize: 14),
          ),
        ),
      ],
    );

    return onRefresh == null
        ? content
        : RefreshIndicator(
            color: _kPrimary, onRefresh: onRefresh, child: content);
  }
}

// ---------------- Permit card ----------------

class _PermitCard extends StatelessWidget {
  final BodyArtPermitModel permit;
  final String formattedDate;
  final String location;
  final String query;
  final bool isHighlighted;
  final VoidCallback onTap;

  const _PermitCard({
    required this.permit,
    required this.formattedDate,
    required this.location,
    required this.query,
    required this.isHighlighted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final name = permit.facilityName ?? 'Unnamed facility';
    final types = permit.bodyArtTypes;

    return Material(
      color: isHighlighted ? const Color(0xFFF0F6FF) : Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isHighlighted ? _kPrimaryLight : const Color(0xFFE3EAF3),
              width: isHighlighted ? 1.5 : 1,
            ),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 5,
                  decoration: const BoxDecoration(
                    color: _kPrimaryLight,
                    borderRadius:
                        BorderRadius.horizontal(left: Radius.circular(16)),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.brush_outlined,
                                  color: _kPrimary, size: 22),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _HighlightText(
                                    text: name,
                                    query: query,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: _kTextDark,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  _PermitChip(
                                    text: permit.permitNumber ?? 'No permit #',
                                    query: query,
                                  ),
                                ],
                              ),
                            ),
                            if (!permit.isActive)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade200,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  permit.status ?? 'Inactive',
                                  style: const TextStyle(
                                      fontSize: 11, color: _kTextMuted),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Divider(height: 1, color: Color(0xFFEEF2F7)),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _InfoItem(
                                icon: Icons.calendar_today_outlined,
                                label: 'Date',
                                value: formattedDate.isEmpty ? '—' : formattedDate,
                                query: query,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _InfoItem(
                                icon: Icons.location_on_outlined,
                                label: 'Location',
                                value: location.isEmpty ? '—' : location,
                                query: query,
                              ),
                            ),
                          ],
                        ),
                        if (types.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: types
                                .map((t) => Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF0F5FC),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                            color: const Color(0xFFD5E2F2)),
                                      ),
                                      child: Text(
                                        t,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: _kPrimary,
                                        ),
                                      ),
                                    ))
                                .toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Icon(Icons.chevron_right, color: _kTextMuted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PermitChip extends StatelessWidget {
  final String text;
  final String query;

  const _PermitChip({required this.text, required this.query});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFE8F1FC),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.badge_outlined, size: 13, color: _kPrimary),
          const SizedBox(width: 4),
          Flexible(
            child: _HighlightText(
              text: text,
              query: query,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _kPrimary,
                letterSpacing: 0.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String query;

  const _InfoItem({
    required this.icon,
    required this.label,
    required this.value,
    required this.query,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: _kPrimaryLight),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label.toUpperCase(),
                style: const TextStyle(
                  fontSize: 10,
                  color: _kTextMuted,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: 2),
              _HighlightText(
                text: value,
                query: query,
                style: const TextStyle(
                  fontSize: 13,
                  color: _kTextDark,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 2,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Highlights the part of [text] that matches the search [query].
class _HighlightText extends StatelessWidget {
  final String text;
  final String query;
  final TextStyle style;
  final int maxLines;

  const _HighlightText({
    required this.text,
    required this.query,
    required this.style,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    final q = query.toLowerCase();
    final start = q.isEmpty ? -1 : text.toLowerCase().indexOf(q);

    if (start < 0) {
      return Text(text,
          style: style, maxLines: maxLines, overflow: TextOverflow.ellipsis);
    }

    final end = start + q.length;
    return RichText(
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(
        style: style,
        children: [
          TextSpan(text: text.substring(0, start)),
          TextSpan(
            text: text.substring(start, end),
            style: style.copyWith(
              backgroundColor: const Color(0xFFFFF3B0),
              fontWeight: FontWeight.w800,
            ),
          ),
          TextSpan(text: text.substring(end)),
        ],
      ),
    );
  }
}

// ---------------- Permit details popup ----------------

class BodyArtPermitDetailsSheet extends StatelessWidget {
  final BodyArtPermitModel permit;

  /// Null → details only (no "Start New Inspection" button).
  final VoidCallback? onStartInspection;

  const BodyArtPermitDetailsSheet({
    super.key,
    required this.permit,
    this.onStartInspection,
  });

  /// API keys already shown in the sections above "More details"
  /// (and internal fields that mean nothing to an inspector).
  static const _shownKeys = {
    'id', 'permit_number', 'permit_email', 'facility_name',
    'facility_address', 'city', 'state', 'zip', 'facility_telephone',
    'mailing_address', 'facility_applicant', 'applicant_address',
    'applicant_city', 'applicant_state', 'applicant_zip', 'phone',
    'owner_name', 'partner_name', 'partner_title', 'partner_address',
    'partner_city', 'partner_state', 'partner_zip', 'incorporation_state',
    'response_person_name', 'response_person_phone',
    'license_type_body_piercing', 'license_type_scarification',
    'license_type_tattooing', 'license_type_branding',
    'operation_hours_sun_thurs_from', 'operation_hours_sun_thurs_to',
    'operation_hours_fri_sat_from', 'operation_hours_fri_sat_to',
    'date', 'status', 'isDelete', 'created_at', 'updated_at', 'deleted_at',
    'applicant_signature', 'new_or_renewal', 'inspector',
  };

  String _join(List<String?> parts, [String sep = ', ']) =>
      parts.where((e) => e != null && e.trim().isNotEmpty).join(sep);

  @override
  Widget build(BuildContext context) {
    final p = permit;
    final raw = p.raw;
    String r(String k) => raw[k]?.toString().trim() ?? '';

    final more = <String, String>{
      for (final e in raw.entries)
        if (!_shownKeys.contains(e.key) &&
            e.value != null &&
            e.value is! Map &&
            e.value is! List &&
            e.value.toString().trim().isNotEmpty &&
            e.value.toString() != '0')
          _label(e.key): e.key.endsWith('_date') || e.key.endsWith('_at')
              ? _formatDate(e.value.toString())
              : e.value.toString(),
    };

    final applicantCity = _join([
      r('applicant_city'),
      _join([r('applicant_state'), r('applicant_zip')], ' '),
    ]);
    final partnerCity = _join([
      r('partner_city'),
      _join([r('partner_state'), r('partner_zip')], ' '),
    ]);

    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.45,
      maxChildSize: 0.95,
      builder: (context, scrollCtrl) => Container(
        decoration: const BoxDecoration(
          color: _kBackground,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 10, 12, 20),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [_kPrimaryLight, _kPrimary],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: Colors.white54,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.brush_outlined,
                            color: Colors.white, size: 26),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.facilityName ?? 'Unnamed facility',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                p.permitNumber ?? 'No permit #',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: scrollCtrl,
                padding: const EdgeInsets.all(16),
                children: [
                  _Section(
                    title: 'Permit',
                    icon: Icons.assignment_outlined,
                    rows: {
                      'Date': _permitDate(p),
                      'Status': p.status ?? '',
                      'Body art': p.bodyArtTypes.join(', '),
                      'Sun – Thu': _hours(raw, 'operation_hours_sun_thurs_from',
                          'operation_hours_sun_thurs_to'),
                      'Fri – Sat': _hours(raw, 'operation_hours_fri_sat_from',
                          'operation_hours_fri_sat_to'),
                    },
                  ),
                  _Section(
                    title: 'Facility',
                    icon: Icons.storefront_outlined,
                    rows: {
                      'Address': p.facilityAddress ?? '',
                      'City / State / Zip': p.cityStateZip,
                      'Phone': p.facilityTelephone ?? '',
                      'Email': p.permitEmail ?? '',
                      'Mailing address': p.mailingAddress ?? '',
                    },
                  ),
                  _Section(
                    title: 'Applicant',
                    icon: Icons.person_outline,
                    rows: {
                      'Name': p.facilityApplicant ?? '',
                      'Address': r('applicant_address'),
                      'City / State / Zip': applicantCity,
                      'Phone': p.applicantPhone ?? '',
                      'Owner': p.ownerName ?? '',
                      'Incorporated in': r('incorporation_state'),
                    },
                  ),
                  _Section(
                    title: 'Partner / Officer',
                    icon: Icons.groups_outlined,
                    rows: {
                      'Name': p.partnerName ?? '',
                      'Title': r('partner_title'),
                      'Address': r('partner_address'),
                      'City / State / Zip': partnerCity,
                    },
                  ),
                  _Section(
                    title: 'Emergency response person',
                    icon: Icons.support_agent_outlined,
                    rows: {
                      'Name': p.responsePersonName ?? '',
                      'Phone': p.responsePersonPhone ?? '',
                    },
                  ),
                  _Section(
                    title: 'More details',
                    icon: Icons.info_outline,
                    rows: more,
                  ),
                ],
              ),
            ),
            if (onStartInspection != null)
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _kPrimary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onPressed: onStartInspection,
                      icon: const Icon(Icons.play_circle_outline),
                      label: const Text('Start New Inspection'),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final IconData icon;
  final Map<String, String> rows;

  const _Section({required this.title, required this.icon, required this.rows});

  @override
  Widget build(BuildContext context) {
    final visible = rows.entries.where((e) => e.value.trim().isNotEmpty);
    if (visible.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE3EAF3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: _kPrimary),
              const SizedBox(width: 8),
              Text(
                title.toUpperCase(),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _kPrimary,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...visible.map(
            (e) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 120,
                    child: Text(e.key,
                        style: const TextStyle(fontSize: 13, color: _kTextMuted)),
                  ),
                  Expanded(
                    child: Text(
                      e.value,
                      style: const TextStyle(
                        fontSize: 14,
                        color: _kTextDark,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

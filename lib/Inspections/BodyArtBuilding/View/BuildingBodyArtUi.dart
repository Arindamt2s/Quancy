import 'package:flutter/material.dart';

// ---------------- Theme (same as Food / Body Art Nursing) ----------------
const kBbaPrimary = Color(0xFF1565C0);
const kBbaPrimaryLight = Color(0xFF1E88E5);
const kBbaStepInactive = Color(0xFFDCEAFB);
const kBbaBackground = Color(0xFFF5F7FA);
const kBbaTextDark = Color(0xFF1A2B3C);
const kBbaTextMuted = Color(0xFF6B7A90);
const kBbaBorder = Color(0xFFDCE3EC);
const kBbaReadOnlyFill = Color(0xFFEFF2F6);
const kBbaError = Color(0xFFD32F2F);
const kBbaSuccess = Color(0xFF2E7D32);
const kBbaTeal = Color(0xFF0097B2); // web form item header
const kBbaCardBorder = Color(0xFFE3EAF3);

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "2026-07-23", "2026-07-23T10:00:00Z", "07-23-2026", "07/23/2026"
/// → "Jul 23, 2026"
String bbaFormatDate(String? raw) {
  final t = raw?.trim() ?? '';
  if (t.isEmpty) return '';
  DateTime? d = DateTime.tryParse(t);
  if (d == null) {
    final m = RegExp(r'^(\d{1,2})[-/](\d{1,2})[-/](\d{4})').firstMatch(t);
    if (m != null) {
      d = DateTime(int.parse(m[3]!), int.parse(m[1]!), int.parse(m[2]!));
    }
  }
  if (d == null) return t;
  return '${_months[d.month - 1]} ${d.day.toString().padLeft(2, '0')}, ${d.year}';
}

/// "11:30:00" → "11:30 AM" (anything else is returned unchanged)
String bbaFormatTime(String? raw) {
  final t = raw?.trim() ?? '';
  if (t.isEmpty) return '';
  final parts = t.split(':');
  final h = int.tryParse(parts[0]);
  final m = parts.length > 1 ? int.tryParse(parts[1]) : 0;
  if (h == null || m == null || h > 23) return t;
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$h12:${m.toString().padLeft(2, '0')} ${h < 12 ? 'AM' : 'PM'}';
}

String bbaUpdatedAgo(String? iso) {
  final d = iso == null ? null : DateTime.tryParse(iso);
  if (d == null) return '';
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'Updated just now';
  if (diff.inMinutes < 60) return 'Updated ${diff.inMinutes} min ago';
  if (diff.inHours < 24) return 'Updated ${diff.inHours} h ago';
  if (diff.inDays < 7) return 'Updated ${diff.inDays} d ago';
  return 'Updated ${bbaFormatDate(d.toIso8601String())}';
}

// ---------------- List screen header (title + count + search) ----------------

class BbaListHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final int total;
  final int shown;
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final Widget? bottom;

  const BbaListHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.total,
    required this.shown,
    required this.controller,
    required this.hint,
    required this.onChanged,
    required this.onClear,
    this.bottom,
  });

  @override
  Widget build(BuildContext context) {
    final query = controller.text.trim();
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [kBbaPrimaryLight, kBbaPrimary],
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
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            )),
                        const SizedBox(height: 2),
                        Text(subtitle,
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 13)),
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
                      query.isEmpty ? '$total' : '$shown / $total',
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Container(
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
                    controller: controller,
                    onChanged: onChanged,
                    textInputAction: TextInputAction.search,
                    style: const TextStyle(fontSize: 15, color: kBbaTextDark),
                    decoration: InputDecoration(
                      hintText: hint,
                      hintStyle:
                          const TextStyle(color: kBbaTextMuted, fontSize: 14),
                      prefixIcon: const Icon(Icons.search, color: kBbaPrimary),
                      suffixIcon: query.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close, color: kBbaTextMuted),
                              onPressed: onClear,
                            ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ),
              if (bottom != null) ...[
                const SizedBox(height: 10),
                Padding(padding: const EdgeInsets.only(left: 8), child: bottom!),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------- Empty state ----------------

class BbaEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final Future<void> Function()? onRefresh;

  const BbaEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final content = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 80),
        Center(
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration:
                BoxDecoration(color: Colors.blue.shade50, shape: BoxShape.circle),
            child: Icon(icon, size: 44, color: kBbaPrimary),
          ),
        ),
        const SizedBox(height: 16),
        Text(title,
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 17, fontWeight: FontWeight.w600, color: kBbaTextDark)),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Text(message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: kBbaTextMuted, fontSize: 14)),
        ),
      ],
    );
    return onRefresh == null
        ? content
        : RefreshIndicator(color: kBbaPrimary, onRefresh: onRefresh!, child: content);
  }
}

class BbaOfflineBanner extends StatelessWidget {
  final String text;
  const BbaOfflineBanner({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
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
            child: Text(text,
                style: TextStyle(color: Colors.orange.shade900, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

// ---------------- Cards / rows / labels ----------------

/// Card shell used by the permit / schedule / incomplete lists.
class BbaListCard extends StatelessWidget {
  final Color stripe;
  final VoidCallback onTap;
  final Widget child;
  final bool highlighted;

  const BbaListCard({
    super.key,
    required this.onTap,
    required this.child,
    this.stripe = kBbaPrimaryLight,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: highlighted ? const Color(0xFFF0F6FF) : Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: highlighted ? kBbaPrimaryLight : kBbaCardBorder,
              width: highlighted ? 1.5 : 1,
            ),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 5,
                  decoration: BoxDecoration(
                    color: stripe,
                    borderRadius:
                        const BorderRadius.horizontal(left: Radius.circular(16)),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 4, 14),
                    child: child,
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Icon(Icons.chevron_right, color: kBbaTextMuted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Icon + title + chip row at the top of a list card.
class BbaCardTitle extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBackground;
  final String title;
  final String chipText;
  final Widget? trailing;

  const BbaCardTitle({
    super.key,
    required this.icon,
    required this.title,
    required this.chipText,
    this.iconColor = kBbaPrimary,
    this.iconBackground = const Color(0xFFE3F2FD),
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: iconBackground,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: iconColor, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: kBbaTextDark,
                ),
              ),
              const SizedBox(height: 4),
              BbaChip(icon: Icons.badge_outlined, text: chipText),
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class BbaChip extends StatelessWidget {
  final IconData icon;
  final String text;

  const BbaChip({super.key, required this.icon, required this.text});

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
          Icon(icon, size: 13, color: kBbaPrimary),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: kBbaPrimary,
                letterSpacing: 0.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class BbaInfoItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const BbaInfoItem({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: kBbaPrimaryLight),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 10,
                    color: kBbaTextMuted,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                  )),
              const SizedBox(height: 2),
              Text(value.isEmpty ? '—' : value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: kBbaTextDark,
                    fontWeight: FontWeight.w500,
                  )),
            ],
          ),
        ),
      ],
    );
  }
}

class BbaSectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final String? subtitle;
  final List<Widget> children;

  const BbaSectionCard({
    super.key,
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
        border: Border.all(color: kBbaCardBorder),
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
                  child: Icon(icon, size: 20, color: kBbaPrimary),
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
                            color: kBbaTextDark,
                          )),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(subtitle!,
                            style: const TextStyle(
                                fontSize: 12, color: kBbaTextMuted)),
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

/// Fields side-by-side on tablets, stacked on phones.
class BbaResponsiveRow extends StatelessWidget {
  final List<Widget> children;
  final List<int> flex;

  const BbaResponsiveRow({super.key, required this.children, required this.flex});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth < 640) {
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

class BbaFieldLabel extends StatelessWidget {
  final String label;
  final bool required;

  const BbaFieldLabel({super.key, required this.label, this.required = false});

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        text: label,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: kBbaTextDark,
        ),
        children: [
          if (required)
            const TextSpan(
              text: ' *',
              style: TextStyle(color: kBbaError, fontWeight: FontWeight.w700),
            ),
        ],
      ),
    );
  }
}

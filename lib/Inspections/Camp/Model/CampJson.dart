/// Small helpers so the Camp models accept the API's key names even if the
/// backend uses a slightly different spelling (e.g. "camp_name" vs
/// "name_of_camp"). Change the key lists in the models if your API differs.
class CampJson {
  CampJson._();

  /// First non-empty value of [keys] as a trimmed String, or null.
  static String? str(Map<String, dynamic> j, List<String> keys) {
    for (final k in keys) {
      final v = j[k];
      if (v == null || v is Map || v is List) continue;
      final s = v.toString().trim();
      if (s.isNotEmpty && s.toLowerCase() != 'null') return s;
    }
    return null;
  }

  /// First value of [keys] that parses as an int, or null.
  static int? integer(Map<String, dynamic> j, List<String> keys) {
    for (final k in keys) {
      final v = j[k];
      if (v == null) continue;
      if (v is int) return v;
      if (v is num) return v.toInt();
      if (v is bool) return v ? 1 : 0;
      final n = int.tryParse(v.toString().trim());
      if (n != null) return n;
    }
    return null;
  }

  /// First value of [keys] that is a Map, or null.
  static Map<String, dynamic>? map(Map<String, dynamic> j, List<String> keys) {
    for (final k in keys) {
      final v = j[k];
      if (v is Map) return Map<String, dynamic>.from(v);
    }
    return null;
  }

  /// "active", "1", 1, true or nothing → active. "inactive", "0", 0 → not.
  static bool isActive(Object? status, Object? deletedAt) {
    final deleted = deletedAt?.toString().trim() ?? '';
    if (deleted.isNotEmpty && deleted.toLowerCase() != 'null') return false;
    if (status == null) return true;
    final s = status.toString().trim().toLowerCase();
    return s.isEmpty || s == 'active' || s == '1' || s == 'true';
  }

  static String? mapToString(Object? v) {
    if (v == null) return null;
    final s = v.toString().trim();
    return s.isEmpty || s.toLowerCase() == 'null' ? null : s;
  }
}

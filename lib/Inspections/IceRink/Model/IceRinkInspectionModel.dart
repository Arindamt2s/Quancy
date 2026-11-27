import 'dart:convert';

/// Mon … Sun checkboxes of "Number of resurfacing per day".
/// [key] is the request key ("monday" …), [label] the text on screen / PDF.
class IceRinkWeekday {
  final String key;
  final String label;
  const IceRinkWeekday(this.key, this.label);

  static const List<IceRinkWeekday> all = [
    IceRinkWeekday('monday', 'Mon'),
    IceRinkWeekday('tuesday', 'Tues'),
    IceRinkWeekday('wednesday', 'Wed'),
    IceRinkWeekday('thursday', 'Thur'),
    IceRinkWeekday('friday', 'Fri'),
    IceRinkWeekday('saturday', 'Sat'),
    IceRinkWeekday('sunday', 'Sun'),
  ];
}

/// "Type of Ventilation" → Supply / Exhaust dropdowns (On / Off).
class IceRinkVentilation {
  static const List<String> options = ['On', 'Off'];
}

/// One row of the Air Test tab (and of "Indoor Air Test Results for
/// Skating Rinks" in the PDF).
class IceRinkAirSample {
  final String date; // yyyy-MM-dd or ''
  final String time; // HH:mm or ''
  final String carbonMonoxide; // ppm
  final String nitrogenDioxide; // ppm
  final String airSampleDevice;
  final String remarks;

  const IceRinkAirSample({
    this.date = '',
    this.time = '',
    this.carbonMonoxide = '',
    this.nitrogenDioxide = '',
    this.airSampleDevice = '',
    this.remarks = '',
  });

  bool get isEmpty => [
        date,
        time,
        carbonMonoxide,
        nitrogenDioxide,
        airSampleDevice,
        remarks,
      ].every((v) => v.trim().isEmpty);

  IceRinkAirSample copyWith({
    String? date,
    String? time,
    String? carbonMonoxide,
    String? nitrogenDioxide,
    String? airSampleDevice,
    String? remarks,
  }) =>
      IceRinkAirSample(
        date: date ?? this.date,
        time: time ?? this.time,
        carbonMonoxide: carbonMonoxide ?? this.carbonMonoxide,
        nitrogenDioxide: nitrogenDioxide ?? this.nitrogenDioxide,
        airSampleDevice: airSampleDevice ?? this.airSampleDevice,
        remarks: remarks ?? this.remarks,
      );

  Map<String, String> toJson() => {
        'date': date,
        'time': time,
        'carbonMonoxide': carbonMonoxide,
        'nitrogenDioxide': nitrogenDioxide,
        'airSampleDevice': airSampleDevice,
        'remarks': remarks,
      };

  factory IceRinkAirSample.fromJson(Map<String, dynamic> j) {
    String s(String k) => j[k]?.toString() ?? '';
    return IceRinkAirSample(
      date: s('date'),
      time: s('time'),
      carbonMonoxide: s('carbonMonoxide'),
      nitrogenDioxide: s('nitrogenDioxide'),
      airSampleDevice: s('airSampleDevice'),
      remarks: s('remarks'),
    );
  }
}

/// The two groups × three times of the Air Test tab.
/// [key] = request key prefix: "outSide20min" → outSide20minDate, …
class IceRinkAirTest {
  final String groupKey; // "outSide" / "immediately"
  final String groupLabel;
  final int minutes; // 20 / 40 / 60
  const IceRinkAirTest(this.groupKey, this.groupLabel, this.minutes);

  String get key => '$groupKey${minutes}min';
  String get label => '$minutes Minutes After Resurface';

  static const List<String> groupKeys = ['outSide', 'immediately'];

  static String groupLabelOf(String groupKey) => groupKey == 'outSide'
      ? 'Outside Ambient Air'
      : 'Immediately After Resurface';

  static List<IceRinkAirTest> get all => [
        for (final g in groupKeys)
          for (final m in const [20, 40, 60])
            IceRinkAirTest(g, groupLabelOf(g), m),
      ];

  static List<IceRinkAirTest> ofGroup(String groupKey) =>
      all.where((t) => t.groupKey == groupKey).toList();
}

/// One row of the IceRinkInspection table: Establishment + Air Test +
/// Final Submit. Dates are stored as yyyy-MM-dd, times as HH:mm.
class IceRinkInspectionModel {
  static const String statusIncomplete = 'incomplete';

  final String inspectionId;
  final int userId;
  final int? permitId;
  final int? serverInspectionId;

  // ---- Establishment ----
  final String inspectionDate; // yyyy-MM-dd
  final String inspectionTime; // HH:mm ("time")
  final String inspector; // name
  final int? inspectorId; // inspection_conducted_by
  final String permitNumber;
  final String nameOfRink;
  final String street;
  final String city;
  final String state;
  final String zip;
  final String contact;
  final String telephoneNumber;
  final String faxNumber;
  final String resurfacingPrior;
  final String resurfacingPerDay;

  /// Checked weekdays only: "monday" → number typed ("" when empty).
  final Map<String, String> weekdays;
  final String supply;
  final String supplyCapacity;
  final String exhaust;
  final String exhaustCapacity;
  final String squareFeet;
  final String ceilingHeight;

  // ---- Air Test ----
  /// IceRinkAirTest.key → sample.
  final Map<String, IceRinkAirSample> airSamples;

  // ---- Final Submit ----
  final String reinspectionDate; // yyyy-MM-dd or ''
  final String finalComment; // "Other Information"
  final String? inspectorSignPath; // relative file path
  final String inspectorSignDate; // yyyy-MM-dd
  final String personInChargeName;
  final String? personInChargeSignPath; // relative file path
  final String personInChargeSignDate; // yyyy-MM-dd or ''

  final String status;
  final int currentStep;
  final String? createdAt;
  final String? updatedAt;

  const IceRinkInspectionModel({
    required this.inspectionId,
    required this.userId,
    this.permitId,
    this.serverInspectionId,
    required this.inspectionDate,
    this.inspectionTime = '',
    this.inspector = '',
    this.inspectorId,
    this.permitNumber = '',
    this.nameOfRink = '',
    this.street = '',
    this.city = '',
    this.state = '',
    this.zip = '',
    this.contact = '',
    this.telephoneNumber = '',
    this.faxNumber = '',
    this.resurfacingPrior = '',
    this.resurfacingPerDay = '',
    this.weekdays = const {},
    this.supply = '',
    this.supplyCapacity = '',
    this.exhaust = '',
    this.exhaustCapacity = '',
    this.squareFeet = '',
    this.ceilingHeight = '',
    this.airSamples = const {},
    this.reinspectionDate = '',
    this.finalComment = '',
    this.inspectorSignPath,
    this.inspectorSignDate = '',
    this.personInChargeName = '',
    this.personInChargeSignPath,
    this.personInChargeSignDate = '',
    this.status = statusIncomplete,
    this.currentStep = 0,
    this.createdAt,
    this.updatedAt,
  });

  static String generateId(int userId) =>
      'IR-$userId-${DateTime.now().millisecondsSinceEpoch}';

  /// "1 Example St., Quincy, MA 02169"
  String get fullAddress => [
        street,
        city,
        [state, zip].where((s) => s.isNotEmpty).join(' '),
      ].where((s) => s.trim().isNotEmpty).join(', ');

  static String encodeWeekdays(Map<String, String> m) => jsonEncode(m);

  static Map<String, String> decodeWeekdays(Object? raw) {
    try {
      final d = jsonDecode('${raw ?? '{}'}');
      if (d is Map) {
        return {for (final e in d.entries) '${e.key}': '${e.value ?? ''}'};
      }
    } catch (_) {}
    return {};
  }

  static String encodeAirSamples(Map<String, IceRinkAirSample> m) =>
      jsonEncode({for (final e in m.entries) e.key: e.value.toJson()});

  static Map<String, IceRinkAirSample> decodeAirSamples(Object? raw) {
    try {
      final d = jsonDecode('${raw ?? '{}'}');
      if (d is Map) {
        return {
          for (final e in d.entries)
            if (e.value is Map)
              '${e.key}': IceRinkAirSample.fromJson(
                  Map<String, dynamic>.from(e.value as Map)),
        };
      }
    } catch (_) {}
    return {};
  }

  IceRinkAirSample sampleOf(String key) =>
      airSamples[key] ?? const IceRinkAirSample();

  /// Establishment columns only. server_inspection_id, the air samples, the
  /// signatures and the Final Submit fields are saved by their own calls,
  /// so an Establishment save never clears them.
  Map<String, dynamic> toEstablishmentMap() => {
        'inspection_id': inspectionId,
        'user_id': userId,
        'permit_id': permitId,
        'inspection_date': inspectionDate,
        'inspection_time': inspectionTime,
        'inspector': inspector,
        'inspector_id': inspectorId,
        'permit_number': permitNumber,
        'name_of_rink': nameOfRink,
        'street': street,
        'city': city,
        'state': state,
        'zip': zip,
        'contact': contact,
        'telephone_number': telephoneNumber,
        'fax_number': faxNumber,
        'resurfacing_prior': resurfacingPrior,
        'resurfacing_per_day': resurfacingPerDay,
        'weekdays_json': encodeWeekdays(weekdays),
        'supply': supply,
        'supply_capacity': supplyCapacity,
        'exhaust': exhaust,
        'exhaust_capacity': exhaustCapacity,
        'square_feet': squareFeet,
        'ceiling_height': ceilingHeight,
        'status': status,
        'current_step': currentStep,
      };

  factory IceRinkInspectionModel.fromMap(Map<String, dynamic> m) {
    String s(String k) => m[k]?.toString() ?? '';
    int? i(String k) => m[k] is int ? m[k] as int : int.tryParse(s(k));
    String? path(String k) => s(k).isEmpty ? null : s(k);
    return IceRinkInspectionModel(
      inspectionId: s('inspection_id'),
      userId: i('user_id') ?? 0,
      permitId: i('permit_id'),
      serverInspectionId: i('server_inspection_id'),
      inspectionDate: s('inspection_date'),
      inspectionTime: s('inspection_time'),
      inspector: s('inspector'),
      inspectorId: i('inspector_id'),
      permitNumber: s('permit_number'),
      nameOfRink: s('name_of_rink'),
      street: s('street'),
      city: s('city'),
      state: s('state'),
      zip: s('zip'),
      contact: s('contact'),
      telephoneNumber: s('telephone_number'),
      faxNumber: s('fax_number'),
      resurfacingPrior: s('resurfacing_prior'),
      resurfacingPerDay: s('resurfacing_per_day'),
      weekdays: decodeWeekdays(m['weekdays_json']),
      supply: s('supply'),
      supplyCapacity: s('supply_capacity'),
      exhaust: s('exhaust'),
      exhaustCapacity: s('exhaust_capacity'),
      squareFeet: s('square_feet'),
      ceilingHeight: s('ceiling_height'),
      airSamples: decodeAirSamples(m['air_samples_json']),
      reinspectionDate: s('reinspection_date'),
      finalComment: s('final_comment'),
      inspectorSignPath: path('inspector_sign_path'),
      inspectorSignDate: s('inspector_sign_date'),
      personInChargeName: s('pic_name'),
      personInChargeSignPath: path('pic_sign_path'),
      personInChargeSignDate: s('pic_sign_date'),
      status: s('status').isEmpty ? statusIncomplete : s('status'),
      currentStep: i('current_step') ?? 0,
      createdAt: m['created_at']?.toString(),
      updatedAt: m['updated_at']?.toString(),
    );
  }

  /// Card title: the rink name, else the address.
  String get title => nameOfRink.isNotEmpty
      ? nameOfRink
      : (street.isNotEmpty ? street : 'Unnamed rink');

  bool matches(String lowerQuery) {
    if (lowerQuery.isEmpty) return true;
    return [
      nameOfRink,
      street,
      city,
      contact,
      permitNumber,
      inspector,
    ].any((v) => v.toLowerCase().contains(lowerQuery));
  }
}
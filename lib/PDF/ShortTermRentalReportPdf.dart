import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:quincy/Inspections/ShortTermRental/Model/ShortTermRentalAnswerModel.dart';
import 'package:quincy/Inspections/ShortTermRental/Model/ShortTermRentalChecklistModels.dart';

/// What the inspector entered for one item in one section copy.
class ShortTermRentalReportAnswer {
  final String? status; // 'Y' / 'X' / null
  final String comment;
  final List<Uint8List> photos;

  const ShortTermRentalReportAnswer({
    this.status,
    this.comment = '',
    this.photos = const [],
  });
}

/// Everything printed on the Short Term Rental report.
class ShortTermRentalReportData {
  final String complainant;
  final String address;
  final String phone;
  final String floors;
  final String apartmentNumber;
  final String occupants;
  final String childrenUnderSix; // 'Yes' / 'No' / ''
  final bool leadPerformed;
  final String inspectionDate; // MM-dd-yyyy
  final String toBePerformedDate; // MM-dd-yyyy
  final String propertyOwner;
  final String ownerPhone;
  final String ownerAddress;
  final String habitableRooms;
  final String sleepingRooms;
  final String stories;
  final String dwellingUnits;
  final String roomingUnits;

  /// Label → text, in form order (BUILDING DEPARTMENT, …, OTHER, OTHER).
  final List<MapEntry<String, String>> referrals;
  final List<ShortTermRentalSectionModel> sections;

  /// section_id → number of copies.
  final Map<int, int> loops;

  /// ShortTermRentalAnswerModel.keyOf(itemId, loopingId) → answer.
  final Map<String, ShortTermRentalReportAnswer> answers;
  final String oneOrMoreViolations; // 'Yes' / 'No' / ''
  final String inspectorName;
  final Uint8List? inspectorSignature;
  final String signDate; // MM-dd-yyyy

  const ShortTermRentalReportData({
    this.complainant = '',
    this.address = '',
    this.phone = '',
    this.floors = '',
    this.apartmentNumber = '',
    this.occupants = '',
    this.childrenUnderSix = '',
    this.leadPerformed = false,
    this.inspectionDate = '',
    this.toBePerformedDate = '',
    this.propertyOwner = '',
    this.ownerPhone = '',
    this.ownerAddress = '',
    this.habitableRooms = '',
    this.sleepingRooms = '',
    this.stories = '',
    this.dwellingUnits = '',
    this.roomingUnits = '',
    this.referrals = const [],
    this.sections = const [],
    this.loops = const {},
    this.answers = const {},
    this.oneOrMoreViolations = '',
    this.inspectorName = '',
    this.inspectorSignature,
    this.signDate = '',
  });
}

/// SSC 105 CMR 410.000 report (same layout as the web PDF):
/// header, establishment table, referrals, one checklist table per section
/// copy (YES / NO), violations statement, signature, violation comments.
class ShortTermRentalReportPdf {
  ShortTermRentalReportPdf._();

  /// The city seal. The first asset that exists is used; no logo when none
  /// is found. Put the path your other reports use first.
  static const List<String> logoAssets = [
    'assets/images/newlogo.png',
    'assets/images/newlogo.png',
    'assets/images/newlogo.png',
  ];

  static const _grey = PdfColor.fromInt(0xFFD3D3D3);
  static const _border = PdfColors.black;
  static const _side = pw.BorderSide(color: _border, width: .6);

  /// Tick drawn as a shape (the built-in Times font has no ✓ glyph).
  static const _checkSvg =
      '<svg viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg">'
      '<path d="M3 12 L9 18 L21 5" fill="none" stroke="#000" '
      'stroke-width="3"/></svg>';

  /// DateTime → MM-dd-yyyy ('' for null).
  static String usDate(DateTime? d) => d == null
      ? ''
      : '${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}-${d.year}';

  static Future<pw.MemoryImage?> _logo() async {
    for (final path in logoAssets) {
      try {
        final data = await rootBundle.load(path);
        return pw.MemoryImage(data.buffer.asUint8List());
      } catch (_) {}
    }
    return null;
  }

  static pw.MemoryImage? _image(Uint8List? bytes) {
    if (bytes == null || bytes.isEmpty) return null;
    try {
      return pw.MemoryImage(bytes);
    } catch (_) {
      return null;
    }
  }

  static Future<Uint8List> build(ShortTermRentalReportData d) async {
    final logo = await _logo();
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(
        base: pw.Font.times(),
        bold: pw.Font.timesBold(),
        italic: pw.Font.timesItalic(),
      ),
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(28, 24, 28, 28),
        build: (_) => [
          _header(logo),
          pw.SizedBox(height: 10),
          pw.Text(
            'SSC 105 CMR 410.000: Chapter II, Minimum Standards of Fitness '
            'for Human Habitation',
            style: pw.TextStyle(fontSize: 12.5, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 2),
          ..._establishment(d),
          pw.SizedBox(height: 10),
          pw.Center(
            child: pw.Text(
              'If violations are observed and checked, describe them fully '
              'on Page 3.',
              style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 10),
          ..._checklist(d),
          pw.SizedBox(height: 14),
          _violationsStatement(d),
          pw.SizedBox(height: 10),
          _signature(d),
          pw.SizedBox(height: 6),
          ..._violationComments(d),
        ],
      ),
    );
    return doc.save();
  }

  // ---------------------------------------------------------------- header

  static pw.Widget _header(pw.MemoryImage? logo) {
    const small = pw.TextStyle(fontSize: 9);
    final bold9 = pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold);
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      children: [
        pw.SizedBox(
          width: 150,
          child: pw.Column(children: [
            if (logo != null) pw.Image(logo, width: 64, height: 64),
            pw.SizedBox(height: 4),
            pw.Text('Marli Casli, MPH, MS', style: bold9),
            pw.Text('Commissioner of Public Health', style: bold9),
          ]),
        ),
        pw.Expanded(
          child: pw.Column(children: [
            pw.Text('City of Quincy, Massachusetts',
                style: pw.TextStyle(
                    fontSize: 14, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 6),
            pw.Text('THOMAS P. KOCH, MAYOR', style: bold9),
            pw.SizedBox(height: 6),
            pw.Text('DEPARTMENT OF HEALTH', style: bold9),
            pw.Text('440 East Squantum Street', style: small),
            pw.Text('Quincy, MA 02171', style: small),
          ]),
        ),
        pw.SizedBox(
          width: 130,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('Telephone: (617) 376-1275', style: bold9),
              pw.Text('Fax: (617) 376-1271', style: bold9),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------- helpers

  static const _cellStyle = pw.TextStyle(fontSize: 8.5);
  static final _boldCell =
      pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold);

  static pw.Widget _cell(pw.Widget child) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 3),
        child: child,
      );

  /// "LABEL: value" in bold, like the web PDF.
  static pw.Widget _text(String label, [String value = '']) => _cell(
        pw.Text(value.isEmpty ? label : '$label $value', style: _boldCell),
      );

  /// One table row; [flex] gives the column widths. The first row also
  /// draws the top border.
  static pw.Widget _row(
    List<pw.Widget> cells, {
    List<double>? flex,
    bool top = false,
    bool middle = false,
  }) {
    final widths = <int, pw.TableColumnWidth>{
      for (var i = 0; i < cells.length; i++)
        i: pw.FlexColumnWidth(flex != null && i < flex.length ? flex[i] : 1),
    };
    return pw.Table(
      border: pw.TableBorder(
        top: top ? _side : pw.BorderSide.none,
        left: _side,
        right: _side,
        bottom: _side,
        verticalInside: _side,
      ),
      columnWidths: widths,
      children: [
        pw.TableRow(
          verticalAlignment: middle
              ? pw.TableCellVerticalAlignment.middle
              : pw.TableCellVerticalAlignment.top,
          children: cells,
        ),
      ],
    );
  }

  static pw.Widget _radio(bool selected) => pw.Container(
        width: 9,
        height: 9,
        margin: const pw.EdgeInsets.only(right: 3),
        decoration: pw.BoxDecoration(
          shape: pw.BoxShape.circle,
          border: pw.Border.all(color: _border, width: .6),
        ),
        child: selected
            ? pw.Center(
                child: pw.Container(
                  width: 5,
                  height: 5,
                  decoration: const pw.BoxDecoration(
                      shape: pw.BoxShape.circle, color: PdfColors.black),
                ),
              )
            : null,
      );

  static pw.Widget _checkbox(bool checked) => pw.Container(
        width: 9,
        height: 9,
        margin: const pw.EdgeInsets.only(right: 3),
        decoration: pw.BoxDecoration(
            border: pw.Border.all(color: _border, width: .6)),
        child: checked ? pw.SvgImage(svg: _checkSvg) : null,
      );

  static pw.Widget _option(bool selected, String label) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 2),
        child: pw.Row(children: [
          _radio(selected),
          pw.Text(label, style: const pw.TextStyle(fontSize: 7.5)),
        ]),
      );

  // ---------------------------------------------------------------- tables

  static List<pw.Widget> _establishment(ShortTermRentalReportData d) => [
        _row([
          _text('COMPLAINANT:', d.complainant),
          _text('ADDRESS:', d.address),
        ], flex: const [1, 2.6], top: true),
        _row([
          _text('FLOORS:', d.floors),
          _text('APARTMENT NUMBER', d.apartmentNumber),
        ], flex: const [1, 2.6]),
        _row([
          _text('Phone Number:', d.phone),
          _text('NUMBER OF OCCUPANT(S):', d.occupants),
          _cell(pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('CHILDREN UNDER AGE SIX:', style: _boldCell),
              _option(d.childrenUnderSix == 'Yes', 'Yes'),
              _option(d.childrenUnderSix == 'No', 'No'),
            ],
          )),
          _cell(pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('IF YES, LEAD DETERMINATION:', style: _boldCell),
              pw.SizedBox(height: 3),
              pw.Row(children: [
                _checkbox(d.childrenUnderSix == 'Yes' && d.leadPerformed),
                pw.Text('PERFORMED', style: const pw.TextStyle(fontSize: 7.5)),
              ]),
            ],
          )),
        ], flex: const [1, 1, 1, 1], middle: true),
        _row([
          _text('Inspection Date:', d.inspectionDate),
          _text('TO BE PERFORMED DATE:', d.toBePerformedDate),
        ]),
        _row([
          _text('Property Owner:', d.propertyOwner),
          _text('Phone #:', d.ownerPhone),
          _text('Owner Address:', d.ownerAddress),
        ], flex: const [1, 1, 2]),
        _row([
          _text('NUMBER OF HABITABLE ROOMS:', d.habitableRooms),
          _text('NUMBER OF SLEEPING ROOMS:', d.sleepingRooms),
        ]),
        _row([
          _text('NUMBER OF STORIES:', d.stories),
          _text('NUMBER OF DWELLING UNITS:', d.dwellingUnits),
        ]),
        _row([
          _text('IF A ROOMING HOUSE, NUMBER OF ROOMING UNITS:', d.roomingUnits),
        ]),
        _row([
          _cell(pw.Text('INSPECTION REFERRALS',
              style: pw.TextStyle(
                  fontSize: 15, fontWeight: pw.FontWeight.bold))),
        ]),
        for (final r in d.referrals) _row([_text('${r.key} :', r.value)]),
      ];

  /// One YES / NO table per section copy ("BATHROOM #2"), with its notes.
  static List<pw.Widget> _checklist(ShortTermRentalReportData d) {
    final out = <pw.Widget>[];
    const flex = [1.4, 7.0, .55, .55];
    for (final s in d.sections) {
      final loops = (d.loops[s.id] ?? 1).clamp(1, s.max);
      final notes = [
        if (s.notes.trim().isNotEmpty) s.notes.trim(),
        for (final i in s.items)
          if (i.notes.isNotEmpty) i.notes,
      ];
      for (var l = 1; l <= loops; l++) {
        out.add(_row([
          _cell(pw.Center(
            child: pw.Text('Regulation\n410.000',
                textAlign: pw.TextAlign.center, style: _boldCell),
          )),
          _cell(pw.Center(child: pw.Text(s.labelFor(l), style: _boldCell))),
          _cell(pw.Center(child: pw.Text('YES', style: _boldCell))),
          _cell(pw.Center(child: pw.Text('NO', style: _boldCell))),
        ], flex: flex, top: true, middle: true));
        for (final item in s.items) {
          final a = d.answers[ShortTermRentalAnswerModel.keyOf(item.id, l)];
          pw.Widget mark(String code) => _cell(pw.Center(
                child: a?.status == code
                    ? pw.SizedBox(
                        width: 9, height: 9, child: pw.SvgImage(svg: _checkSvg))
                    : pw.SizedBox(height: 9),
              ));
          out.add(_row([
            _cell(pw.Text(item.code, style: _cellStyle)),
            _cell(pw.Text(item.displayName, style: _cellStyle)),
            mark(ShortTermRentalAnswerModel.yes),
            mark(ShortTermRentalAnswerModel.no),
          ], flex: flex, middle: true));
        }
        out.add(_row([
          _cell(pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('NOTES:', style: const pw.TextStyle(fontSize: 11)),
              for (final n in notes)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 2),
                  child: pw.Text(n, style: const pw.TextStyle(fontSize: 7.5)),
                ),
            ],
          )),
        ]));
        out.add(pw.SizedBox(height: 6));
      }
    }
    return out;
  }

  static pw.Widget _violationsStatement(ShortTermRentalReportData d) {
    const style = pw.TextStyle(fontSize: 8.5);
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'One or more of the violations cited in this report is considered a '
          'condition which may endanger or materially impair the health or '
          'safety and well-being of any person(s) occupying the premises as '
          'determined by 105 CMR 410.750 and/or by the authorized inspector.',
          style: style,
        ),
        pw.SizedBox(height: 6),
        _option(d.oneOrMoreViolations == 'Yes', 'Yes'),
        _option(d.oneOrMoreViolations == 'No', 'No'),
        pw.SizedBox(height: 8),
        pw.Text(
          'This inspection report is signed and certified under the pains and '
          'penalties of perjury.',
          style: style,
        ),
      ],
    );
  }

  static pw.Widget _signature(ShortTermRentalReportData d) {
    final img = _image(d.inspectorSignature);
    final bold = pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold);
    return pw.Container(
      padding: const pw.EdgeInsets.all(4),
      decoration: pw.BoxDecoration(border: pw.Border.all(color: _border, width: .6)),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('Signature :', style: bold),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Expanded(
                flex: 3,
                child: pw.Container(
                  height: 70,
                  alignment: pw.Alignment.centerLeft,
                  padding: const pw.EdgeInsets.only(left: 50),
                  child: img == null
                      ? pw.SizedBox()
                      : pw.Image(img, fit: pw.BoxFit.contain),
                ),
              ),
              pw.Expanded(
                flex: 2,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    if (d.inspectorName.isNotEmpty)
                      pw.Text(d.inspectorName, style: _cellStyle),
                    pw.RichText(
                      text: pw.TextSpan(children: [
                        pw.TextSpan(text: 'Date: ', style: bold),
                        pw.TextSpan(text: d.signDate, style: _cellStyle),
                      ]),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// "Violation comments": every item marked NO, with its comment and
  /// photos, grouped by section copy.
  static List<pw.Widget> _violationComments(ShortTermRentalReportData d) {
    final out = <pw.Widget>[
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.all(3),
        decoration: pw.BoxDecoration(
          color: _grey,
          border: pw.Border.all(color: _border, width: .6),
        ),
        child: pw.Center(
          child: pw.Text('Violation comments',
              style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
        ),
      ),
    ];

    for (final s in d.sections) {
      final loops = (d.loops[s.id] ?? 1).clamp(1, s.max);
      for (var l = 1; l <= loops; l++) {
        for (final item in s.items) {
          final a = d.answers[ShortTermRentalAnswerModel.keyOf(item.id, l)];
          if (a == null || a.status != ShortTermRentalAnswerModel.no) continue;
          out.add(_violationRow(s.labelFor(l), item, a));
        }
      }
    }
    return out;
  }

  static pw.Widget _violationRow(String section, ShortTermRentalItemModel item,
      ShortTermRentalReportAnswer a) {
    final photos = a.photos.map(_image).whereType<pw.MemoryImage>().toList();
    return _row([
      _cell(pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            [section, if (item.code.isNotEmpty) item.code].join('  |  '),
            style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 2),
          pw.Text(item.displayName, style: _cellStyle),
          if (a.comment.isNotEmpty) ...[
            pw.SizedBox(height: 2),
            pw.Text('Comment: ${a.comment}',
                style: pw.TextStyle(
                    fontSize: 8.5, fontStyle: pw.FontStyle.italic)),
          ],
          if (photos.isNotEmpty) ...[
            pw.SizedBox(height: 4),
            pw.Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final p in photos)
                  pw.Image(p, width: 120, height: 90, fit: pw.BoxFit.cover),
              ],
            ),
          ],
        ],
      )),
    ]);
  }
}

import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:quincy/Inspections/Housing/Model/HousingAnswerModel.dart';
import 'package:quincy/Inspections/Housing/Model/HousingChecklistModels.dart';

/// City seal shown top-left. Use the same asset as the other reports; if it
/// cannot be loaded the header is drawn without it.
const String kHousingReportLogoAsset = 'assets/images/quincy_logo.png';

class HousingReportAnswer {
  final String? status; // 'Y' / 'X' / null
  final String comment;
  final List<Uint8List> photos;

  const HousingReportAnswer({
    this.status,
    this.comment = '',
    this.photos = const [],
  });
}

class HousingReportData {
  final String complainant;
  final String address;
  final String phone;
  final String floors;
  final String apartmentNumber;
  final String occupants;
  final String childrenUnderSix; // 'Yes' / 'No' / ''
  final bool leadPerformed;
  final String inspectionDate; // MM-dd-yyyy
  final String toBePerformedDate;
  final String propertyOwner;
  final String ownerPhone;
  final String ownerAddress;
  final String habitableRooms;
  final String sleepingRooms;
  final String stories;
  final String dwellingUnits;
  final String roomingUnits;
  final List<MapEntry<String, String>> referrals;

  final List<HousingSectionModel> sections;
  final Map<int, int> loops; // section_id → copies

  /// Key: HousingAnswerModel.keyOf(itemId, loopingId)
  final Map<String, HousingReportAnswer> answers;

  final String oneOrMoreViolations; // 'Yes' / 'No' / ''
  final String inspectorName;
  final Uint8List? inspectorSignature;
  final String signDate;

  const HousingReportData({
    required this.complainant,
    required this.address,
    required this.phone,
    required this.floors,
    required this.apartmentNumber,
    required this.occupants,
    required this.childrenUnderSix,
    required this.leadPerformed,
    required this.inspectionDate,
    required this.toBePerformedDate,
    required this.propertyOwner,
    required this.ownerPhone,
    required this.ownerAddress,
    required this.habitableRooms,
    required this.sleepingRooms,
    required this.stories,
    required this.dwellingUnits,
    required this.roomingUnits,
    required this.referrals,
    required this.sections,
    required this.loops,
    required this.answers,
    required this.oneOrMoreViolations,
    required this.inspectorName,
    required this.inspectorSignature,
    required this.signDate,
  });
}

/// "SSC 105 CMR 410.000" report, laid out like the web PDF:
/// header + establishment table, inspection referrals, one table per
/// section copy (YES / NO ticks + notes), violation statement, signature,
/// photo grid and violation comments.
class HousingReportPdf {
  HousingReportPdf._();

  static const _border = PdfColors.black;
  static const _headerFill = PdfColor.fromInt(0xFFD9D9D9);
  static const double _bw = 0.6;

  static String usDate(DateTime? d) => d == null
      ? ''
      : '${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}-${d.year}';

  /// The built-in PDF font only has Latin-1 characters.
  static String _t(String s) => s
      .replaceAll('…', '...')
      .replaceAll(RegExp('[‘’]'), "'")
      .replaceAll(RegExp('[“”]'), '"')
      .replaceAll(RegExp('[–—]'), '-')
      .replaceAll('•', '-')
      .replaceAll(RegExp(r'[^\x00-\xFF]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static pw.MemoryImage? _image(Uint8List? bytes) {
    if (bytes == null || bytes.isEmpty) return null;
    try {
      return pw.MemoryImage(bytes);
    } catch (e) {
      debugPrint('⚠️ Report image skipped: $e');
      return null;
    }
  }

  static Future<pw.MemoryImage?> _logo() async {
    try {
      final data = await rootBundle.load(kHousingReportLogoAsset);
      return _image(data.buffer.asUint8List());
    } catch (_) {
      return null;
    }
  }

  // ---------------------------------------------------------------- styles

  static const _small = pw.TextStyle(fontSize: 8);
  static final _smallBold =
      pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold);
  static final _bold9 = pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold);

  // ---------------------------------------------------------------- marks

  static pw.Widget _tick() => pw.CustomPaint(
        size: const PdfPoint(9, 9),
        painter: (PdfGraphics c, PdfPoint s) {
          c
            ..setStrokeColor(PdfColors.black)
            ..setLineWidth(1.4)
            ..moveTo(0.5, s.y * 0.45)
            ..lineTo(s.x * 0.38, s.y * 0.08)
            ..lineTo(s.x - 0.5, s.y - 0.5)
            ..strokePath();
        },
      );

  static pw.Widget _radio(bool selected) => pw.CustomPaint(
        size: const PdfPoint(9, 9),
        painter: (PdfGraphics c, PdfPoint s) {
          c
            ..setStrokeColor(PdfColors.black)
            ..setLineWidth(0.7)
            ..drawEllipse(s.x / 2, s.y / 2, s.x / 2 - 0.4, s.y / 2 - 0.4)
            ..strokePath();
          if (selected) {
            c
              ..setFillColor(PdfColors.black)
              ..drawEllipse(s.x / 2, s.y / 2, s.x / 4, s.y / 4)
              ..fillPath();
          }
        },
      );

  static pw.Widget _checkbox(bool checked) => pw.CustomPaint(
        size: const PdfPoint(9, 9),
        painter: (PdfGraphics c, PdfPoint s) {
          c
            ..setStrokeColor(PdfColors.black)
            ..setLineWidth(0.7)
            ..drawRect(0.4, 0.4, s.x - 0.8, s.y - 0.8)
            ..strokePath();
          if (checked) {
            c
              ..setLineWidth(1.2)
              ..moveTo(1.8, s.y * 0.5)
              ..lineTo(s.x * 0.42, 2)
              ..lineTo(s.x - 1.6, s.y - 1.6)
              ..strokePath();
          }
        },
      );

  static pw.Widget _option(bool selected, String label) => pw.Row(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          _radio(selected),
          pw.SizedBox(width: 3),
          pw.Text(label, style: _small),
        ],
      );

  // ---------------------------------------------------------------- cells

  /// "LABEL: value" with a bold label.
  static pw.Widget _lv(String label, String value) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: pw.RichText(
          text: pw.TextSpan(children: [
            pw.TextSpan(text: '${_t(label)}: ', style: _smallBold),
            pw.TextSpan(text: _t(value), style: _small),
          ]),
        ),
      );

  static pw.Widget _cell(pw.Widget child) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        child: child,
      );

  /// One bordered row with its own column widths (rows of the header
  /// table have different column layouts, like the web report).
  static pw.Widget _row(List<pw.Widget> cells,
      {List<double>? flex, bool top = false}) {
    const side = pw.BorderSide(color: _border, width: _bw);
    return pw.Table(
      border: pw.TableBorder(
        left: side,
        right: side,
        bottom: side,
        top: top ? side : pw.BorderSide.none,
        verticalInside: side,
      ),
      columnWidths: {
        for (var i = 0; i < cells.length; i++)
          i: pw.FlexColumnWidth(flex != null && i < flex.length ? flex[i] : 1),
      },
      defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
      children: [pw.TableRow(children: cells)],
    );
  }

  // ---------------------------------------------------------------- parts

  static pw.Widget _letterhead(pw.MemoryImage? logo) => pw.Column(
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.SizedBox(
                width: 130,
                child: pw.Column(children: [
                  if (logo != null)
                    pw.Image(logo, width: 64, height: 64)
                  else
                    pw.SizedBox(height: 64),
                  pw.SizedBox(height: 2),
                  pw.Text('Marli Casli, MPH, MS',
                      style: _smallBold, textAlign: pw.TextAlign.center),
                  pw.Text('Commissioner of Public Health',
                      style: _smallBold, textAlign: pw.TextAlign.center),
                ]),
              ),
              pw.Expanded(
                child: pw.Column(children: [
                  pw.Text('City of Quincy, Massachusetts',
                      style: pw.TextStyle(
                          fontSize: 15, fontWeight: pw.FontWeight.bold)),
                  pw.SizedBox(height: 4),
                  pw.Text('THOMAS P. KOCH, MAYOR', style: _bold9),
                  pw.SizedBox(height: 6),
                  pw.Text('DEPARTMENT OF HEALTH', style: _bold9),
                  pw.Text('440 East Squantum Street', style: _small),
                  pw.Text('Quincy, MA 02171', style: _small),
                ]),
              ),
              pw.SizedBox(
                width: 130,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text('Telephone: (617) 376-1275', style: _smallBold),
                    pw.Text('Fax: (617) 376-1271', style: _smallBold),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            'SSC 105 CMR 410.000: Chapter II, Minimum Standards of Fitness '
            'for Human Habitation',
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
        ],
      );

  static pw.Widget _establishment(HousingReportData d) {
    final yes = d.childrenUnderSix == 'Yes';
    final no = d.childrenUnderSix == 'No';
    return pw.Column(children: [
      _row([
        _lv('COMPLAINANT', d.complainant),
        _lv('ADDRESS', d.address),
      ], flex: [1, 2], top: true),
      _row([
        _lv('FLOORS', d.floors),
        _lv('APARTMENT NUMBER', d.apartmentNumber),
      ], flex: [1, 2]),
      _row([
        _lv('Phone Number', d.phone),
        _lv('NUMBER OF OCCUPANT(S)', d.occupants),
        _cell(pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('CHILDREN UNDER AGE SIX:', style: _smallBold),
            pw.SizedBox(height: 3),
            _option(yes, 'Yes'),
            pw.SizedBox(height: 2),
            _option(no, 'No'),
          ],
        )),
        _cell(pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('IF YES, LEAD DETERMINATION:', style: _smallBold),
            pw.SizedBox(height: 3),
            pw.Row(children: [
              _checkbox(yes && d.leadPerformed),
              pw.SizedBox(width: 3),
              pw.Text('PERFORMED', style: _smallBold),
            ]),
          ],
        )),
      ], flex: [1, 1, 1, 1]),
      _row([
        _lv('Inspection Date', d.inspectionDate),
        _lv('TO BE PERFORMED DATE', d.toBePerformedDate),
      ]),
      _row([
        _lv('Property Owner', d.propertyOwner),
        _lv('Phone #', d.ownerPhone),
        _lv('Owner Address', d.ownerAddress),
      ], flex: [1, 1, 2]),
      _row([
        _lv('NUMBER OF HABITABLE ROOMS', d.habitableRooms),
        _lv('NUMBER OF SLEEPING ROOMS', d.sleepingRooms),
      ]),
      _row([
        _lv('NUMBER OF STORIES', d.stories),
        _lv('NUMBER OF DWELLING UNITS', d.dwellingUnits),
      ]),
      _row([
        _lv('IF A ROOMING HOUSE, NUMBER OF ROOMING UNITS', d.roomingUnits),
      ]),
      _row([
        _cell(pw.Text('INSPECTION REFERRALS',
            style:
                pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold))),
      ]),
      for (final r in d.referrals) _row([_lv(r.key, r.value)]),
      pw.SizedBox(height: 10),
      pw.Center(
        child: pw.Text(
          'If violations are observed and checked, describe them fully on '
          'Page 3.',
          style: _bold9,
        ),
      ),
      pw.SizedBox(height: 10),
    ]);
  }

  static List<pw.Widget> _sectionTable(
      HousingReportData d, HousingSectionModel s, int loop) {
    const side = pw.BorderSide(color: _border, width: _bw);
    final header = pw.TableRow(
      decoration: const pw.BoxDecoration(color: PdfColors.white),
      verticalAlignment: pw.TableCellVerticalAlignment.middle,
      children: [
        pw.Padding(
          padding: const pw.EdgeInsets.all(3),
          child: pw.Text('Regulation\n410.000',
              style: _smallBold, textAlign: pw.TextAlign.center),
        ),
        pw.Center(child: pw.Text(_t(s.labelFor(loop)), style: _bold9)),
        pw.Center(child: pw.Text('YES', style: _smallBold)),
        pw.Center(child: pw.Text('NO', style: _smallBold)),
      ],
    );

    final rows = <pw.TableRow>[header];
    for (final item in s.items) {
      final a = d.answers[HousingAnswerModel.keyOf(item.id, loop)];
      rows.add(pw.TableRow(
        verticalAlignment: pw.TableCellVerticalAlignment.middle,
        children: [
          _cell(pw.Text(_t(item.code), style: _small)),
          _cell(pw.Text(_t(item.displayName), style: _small)),
          pw.Center(
              child: a?.status == HousingAnswerModel.yes
                  ? _tick()
                  : pw.SizedBox()),
          pw.Center(
              child: a?.status == HousingAnswerModel.no
                  ? _tick()
                  : pw.SizedBox()),
        ],
      ));
    }

    final notes = <String>[
      if (s.notes.trim().isNotEmpty) s.notes.trim(),
      for (final i in s.items)
        if (i.notes.isNotEmpty) i.notes,
    ];

    return [
      pw.Table(
        border: const pw.TableBorder(
          left: side,
          right: side,
          top: side,
          bottom: side,
          horizontalInside: side,
          verticalInside: side,
        ),
        columnWidths: const {
          0: pw.FixedColumnWidth(62),
          1: pw.FlexColumnWidth(),
          2: pw.FixedColumnWidth(24),
          3: pw.FixedColumnWidth(24),
        },
        children: rows,
      ),
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.fromLTRB(6, 4, 6, 6),
        decoration: const pw.BoxDecoration(
          border: pw.Border(left: side, right: side, bottom: side),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('NOTES:', style: const pw.TextStyle(fontSize: 10)),
            for (final n in notes) ...[
              pw.SizedBox(height: 2),
              pw.Text(_t(n), style: _small),
            ],
          ],
        ),
      ),
      pw.SizedBox(height: 10),
    ];
  }

  static pw.Widget _violationStatement(HousingReportData d) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'One or more of the violations cited in this report is considered '
            'a condition which may endanger or materially impair the health or '
            'safety and well-being of any person(s) occupying the premises as '
            'determined by 105 CMR 410.750 and/or by the authorized inspector.',
            style: const pw.TextStyle(fontSize: 9),
          ),
          pw.SizedBox(height: 6),
          _option(d.oneOrMoreViolations == 'Yes', 'Yes'),
          pw.SizedBox(height: 3),
          _option(d.oneOrMoreViolations == 'No', 'No'),
          pw.SizedBox(height: 10),
          pw.Text(
            'This inspection report is signed and certified under the pains '
            'and penalties of perjury.',
            style: pw.TextStyle(fontSize: 9, fontStyle: pw.FontStyle.italic),
          ),
          pw.SizedBox(height: 8),
        ],
      );

  static pw.Widget _signature(HousingReportData d) {
    final sign = _image(d.inspectorSignature);
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(6),
      decoration: pw.BoxDecoration(
          border: pw.Border.all(color: _border, width: _bw)),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.RichText(
            text: pw.TextSpan(children: [
              pw.TextSpan(
                  text: 'Signature: ',
                  style: pw.TextStyle(
                      fontSize: 12, fontWeight: pw.FontWeight.bold)),
              pw.TextSpan(
                  text: _t(d.inspectorName),
                  style: const pw.TextStyle(fontSize: 9)),
            ]),
          ),
          pw.SizedBox(height: 4),
          pw.SizedBox(
            height: 90,
            child: sign == null
                ? pw.SizedBox()
                : pw.Image(sign, height: 90, fit: pw.BoxFit.contain),
          ),
          pw.SizedBox(height: 4),
          pw.RichText(
            text: pw.TextSpan(children: [
              pw.TextSpan(text: 'Date: ', style: _bold9),
              pw.TextSpan(text: d.signDate, style: _small),
            ]),
          ),
        ],
      ),
    );
  }

  /// Two-column grid of bordered cells (photos / comments).
  static pw.Widget _grid(List<pw.Widget> cells) {
    const side = pw.BorderSide(color: _border, width: _bw);
    final rows = <pw.TableRow>[];
    for (var i = 0; i < cells.length; i += 2) {
      rows.add(pw.TableRow(children: [
        cells[i],
        i + 1 < cells.length ? cells[i + 1] : pw.SizedBox(),
      ]));
    }
    return pw.Table(
      border: const pw.TableBorder(
        left: side,
        right: side,
        top: side,
        bottom: side,
        horizontalInside: side,
        verticalInside: side,
      ),
      columnWidths: const {
        0: pw.FlexColumnWidth(),
        1: pw.FlexColumnWidth(),
      },
      children: rows,
    );
  }

  static pw.Widget _gridCell(String label, String question, pw.Widget body) =>
      pw.Padding(
        padding: const pw.EdgeInsets.all(5),
        child: pw.Column(
          children: [
            pw.Text(_t(label), style: _smallBold),
            pw.SizedBox(height: 2),
            pw.Text(_t(question),
                style: _small, textAlign: pw.TextAlign.center),
            pw.SizedBox(height: 6),
            body,
          ],
        ),
      );

  // ---------------------------------------------------------------- build

  static Future<Uint8List> build(HousingReportData d) async {
    final logo = await _logo();
    final doc = pw.Document(title: 'Housing Inspection Report');

    // In checklist order: (section, loop, item, answer)
    final photoCells = <pw.Widget>[];
    final commentCells = <pw.Widget>[];
    final sectionWidgets = <pw.Widget>[];

    for (final s in d.sections) {
      final loops = (d.loops[s.id] ?? 1).clamp(1, s.max);
      for (var loop = 1; loop <= loops; loop++) {
        sectionWidgets.addAll(_sectionTable(d, s, loop));
        for (final item in s.items) {
          final a = d.answers[HousingAnswerModel.keyOf(item.id, loop)];
          if (a == null) continue;
          final label = s.labelFor(loop);
          for (final bytes in a.photos) {
            final img = _image(bytes);
            if (img == null) continue;
            photoCells.add(_gridCell(
              label,
              item.displayName,
              pw.Image(img, height: 110, fit: pw.BoxFit.contain),
            ));
          }
          if (a.comment.isNotEmpty) {
            commentCells.add(_gridCell(
              label,
              item.displayName,
              pw.Text(_t(a.comment), style: const pw.TextStyle(fontSize: 9)),
            ));
          }
        }
      }
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(28, 24, 28, 24),
        build: (ctx) => [
          _letterhead(logo),
          _establishment(d),
          ...sectionWidgets,
          _violationStatement(d),
          _signature(d),
          if (photoCells.isNotEmpty) ...[
            pw.SizedBox(height: 10),
            _grid(photoCells),
          ],
          if (commentCells.isNotEmpty) ...[
            pw.SizedBox(height: 10),
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(3),
              decoration: pw.BoxDecoration(
                color: _headerFill,
                border: pw.Border.all(color: _border, width: _bw),
              ),
              child: pw.Center(
                  child: pw.Text('Violation comments', style: _smallBold)),
            ),
            _grid(commentCells),
          ],
        ],
      ),
    );

    return doc.save();
  }
}

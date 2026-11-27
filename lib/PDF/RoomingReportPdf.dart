import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:quincy/Inspections/Rooming/Model/RoomingAnswerModel.dart';
import 'package:quincy/Inspections/Rooming/Model/RoomingChecklistModels.dart';

/// What the inspector entered for one item in one section copy.
class RoomingReportAnswer {
  final String? status; // 'Y' / 'X' / null
  final String comment;
  final List<Uint8List> photos;

  const RoomingReportAnswer({
    this.status,
    this.comment = '',
    this.photos = const [],
  });
}

/// Everything printed on the Rooming report.
class RoomingReportData {
  final String establishmentName;
  final String address;
  final String phone;
  final String floors;
  final String apartmentNumber;
  final String occupants;
  final String loModIncome; // 'Yes' / 'No' / ''
  final String race;
  final String femaleHeadOfHousehold; // 'Yes' / 'No' / ''
  final String numberOfOccupants;
  final String childrenUnderSix; // 'Yes' / 'No' / ''
  final bool leadPerformed;
  final String inspectionDate; // MM-dd-yyyy
  final String toBePerformedDate; // MM-dd-yyyy
  final String propertyOwner;
  final String ownerAddress;
  final String ownerPhone;
  final String habitableRooms;
  final String sleepingRooms;
  final String stories;
  final String dwellingUnits;
  final String roomingUnits;
  final String buildingDepartment;
  final String plumbingDepartment;
  final String wireInspector;
  final String fireDepartment;
  final String other1;
  final String other2;
  final List<RoomingSectionModel> sections;

  /// section_id → number of copies.
  final Map<int, int> loops;

  /// RoomingAnswerModel.keyOf(itemId, loopingId) → answer.
  final Map<String, RoomingReportAnswer> answers;
  final String oneOrMoreViolations; // 'Yes' / 'No' / ''
  final String inspectorName;
  final Uint8List? inspectorSignature;
  final String signDate; // MM-dd-yyyy
  final String receiverName;
  final Uint8List? receiverSignature;

  const RoomingReportData({
    this.establishmentName = '',
    this.address = '',
    this.phone = '',
    this.floors = '',
    this.apartmentNumber = '',
    this.occupants = '',
    this.loModIncome = '',
    this.race = '',
    this.femaleHeadOfHousehold = '',
    this.numberOfOccupants = '',
    this.childrenUnderSix = '',
    this.leadPerformed = false,
    this.inspectionDate = '',
    this.toBePerformedDate = '',
    this.propertyOwner = '',
    this.ownerAddress = '',
    this.ownerPhone = '',
    this.habitableRooms = '',
    this.sleepingRooms = '',
    this.stories = '',
    this.dwellingUnits = '',
    this.roomingUnits = '',
    this.buildingDepartment = '',
    this.plumbingDepartment = '',
    this.wireInspector = '',
    this.fireDepartment = '',
    this.other1 = '',
    this.other2 = '',
    this.sections = const [],
    this.loops = const {},
    this.answers = const {},
    this.oneOrMoreViolations = '',
    this.inspectorName = '',
    this.inspectorSignature,
    this.signDate = '',
    this.receiverName = '',
    this.receiverSignature,
  });
}

/// SSC 105 CMR 410.000 report (same layout as the web PDF):
/// header, establishment table, property information, inspection
/// referrals, violations statement, signatures, violation comments.
class RoomingReportPdf {
  RoomingReportPdf._();

  /// The city seal used by the other reports. The first asset that exists
  /// is used; no logo when none is found.
  static const List<String> logoAssets = [
    'assets/images/newlogo.png',
    'assets/images/newlogo.png',
    'assets/images/newlogo.png',
  ];

  static const _grey = PdfColor.fromInt(0xFFD3D3D3);
  static const _border = PdfColors.black;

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

  static Future<Uint8List> build(RoomingReportData d) async {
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
          pw.Center(
            child: pw.Text(
              'SSC 105 CMR 410.000: Chapter II, Minimum Standards of Fitness '
              'for Human Habitation',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 10),
          _establishmentTable(d),
          pw.SizedBox(height: 16),
          _violationsStatement(d),
          pw.SizedBox(height: 14),
          pw.Text('Signature:',
              style:
                  pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          _signatures(d),
          pw.SizedBox(height: 4),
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

  static pw.Widget _cell(pw.Widget child) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 3),
        child: child,
      );

  static pw.Widget _text(String label, [String value = '']) => _cell(
        pw.Text(value.isEmpty ? label : '$label $value', style: _cellStyle),
      );

  static const _side = pw.BorderSide(color: _border, width: .6);

  /// Full-width row (left / right / bottom border).
  static pw.Widget _row(pw.Widget child) => pw.Table(
        border: const pw.TableBorder(left: _side, right: _side, bottom: _side),
        columnWidths: const {0: pw.FlexColumnWidth()},
        children: [
          pw.TableRow(children: [child]),
        ],
      );

  /// Two equal columns with a divider; both cells get the taller height.
  static pw.Widget _row2(pw.Widget left, pw.Widget right,
          {bool middle = false}) =>
      pw.Table(
        border: const pw.TableBorder(
          left: _side,
          right: _side,
          bottom: _side,
          verticalInside: _side,
        ),
        columnWidths: const {
          0: pw.FlexColumnWidth(),
          1: pw.FlexColumnWidth(),
        },
        children: [
          pw.TableRow(
            verticalAlignment: middle
                ? pw.TableCellVerticalAlignment.middle
                : pw.TableCellVerticalAlignment.top,
            children: [left, right],
          ),
        ],
      );

  static pw.Widget _radio(bool selected) => pw.Container(
        width: 8,
        height: 8,
        margin: const pw.EdgeInsets.only(right: 3),
        decoration: pw.BoxDecoration(
          shape: pw.BoxShape.circle,
          border: pw.Border.all(color: _border, width: .6),
        ),
        child: selected
            ? pw.Center(
                child: pw.Container(
                  width: 4,
                  height: 4,
                  decoration: const pw.BoxDecoration(
                      shape: pw.BoxShape.circle, color: PdfColors.black),
                ),
              )
            : null,
      );

  static pw.Widget _checkbox(bool checked) => pw.Container(
        width: 8,
        height: 8,
        margin: const pw.EdgeInsets.only(right: 3),
        decoration: pw.BoxDecoration(
            border: pw.Border.all(color: _border, width: .6)),
        child: checked
            ? pw.Center(
                child: pw.Container(width: 4, height: 4, color: PdfColors.black))
            : null,
      );

  /// "LABEL:" with ○ Yes / ○ No under it.
  static pw.Widget _yesNo(String label, String value) => _cell(
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(label, style: _cellStyle),
            pw.SizedBox(height: 2),
            pw.Row(children: [
              _radio(value == 'Yes'),
              pw.Text('Yes', style: _cellStyle),
            ]),
            pw.SizedBox(height: 2),
            pw.Row(children: [
              _radio(value == 'No'),
              pw.Text('No', style: _cellStyle),
            ]),
          ],
        ),
      );

  static pw.Widget _heading(String title) => _row(
        _cell(pw.Text(title, style: const pw.TextStyle(fontSize: 13))),
      );

  // ---------------------------------------------------------------- tables

  static pw.Widget _establishmentTable(RoomingReportData d) {
    return pw.Container(
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _border, width: .6)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          _row(_text('ESTABLISHMENT NAME :', d.establishmentName)),
          _row(_text('ADDRESS :', d.address)),
          _row2(_text('FLOOR:', d.floors),
              _text('APARTMENT NUMBER.:', d.apartmentNumber)),
          _row(_text('OCCUPANT(S) :', d.occupants)),
          _row2(
            _text('PHONE NUMBER:', d.phone),
            _yesNo('LO/MOD INCOME:', d.loModIncome),
            middle: true,
          ),
          _row2(
            _text('RACE :', d.race),
            _yesNo('FEMALE HEAD OF HOUSEHOLD:', d.femaleHeadOfHousehold),
            middle: true,
          ),
          _row(_text('NUMBER OF OCCUPANTS:', d.numberOfOccupants)),
          _row2(
            _yesNo('CHILDREN UNDER AGE SIX:', d.childrenUnderSix),
            _cell(pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('IF YES, LEAD DETERMINATION', style: _cellStyle),
                pw.SizedBox(height: 3),
                pw.Row(children: [
                  _checkbox(d.childrenUnderSix == 'Yes' && d.leadPerformed),
                  pw.Text('PERFORMED', style: _cellStyle),
                ]),
              ],
            )),
          ),
          _row2(_text('Inspection Date:', d.inspectionDate),
              _text('TO BE PERFORMED DATE:', d.toBePerformedDate)),
          _row(_text('PROPERTY OWNER:', d.propertyOwner)),
          _row(_text('ADDRESS:', d.ownerAddress)),
          _row(_text('PHONE NUMBER:', d.ownerPhone)),
          _heading('PROPERTY INFORMATION'),
          _row2(_text('NUMBER OF HABITABLE ROOMS:', d.habitableRooms),
              _text('NUMBER OF SLEEPING ROOMS:', d.sleepingRooms)),
          _row2(_text('NUMBER OF STORIES:', d.stories),
              _text('NUMBER OF DWELLING UNITS:', d.dwellingUnits)),
          _row(_text('IF A ROOMING HOUSE, NUMBER OF ROOMING UNITS:',
              d.roomingUnits)),
          _heading('INSPECTION REFERRALS'),
          _row2(_text('BUILDING DEPARTMENT :', d.buildingDepartment),
              _text('FIRE DEPARTMENT :', d.fireDepartment)),
          _row2(_text('PLUMBING DEPARTMENT :', d.plumbingDepartment),
              _text('OTHER :', d.other1)),
          _row2(_text('WIRE INSPECTOR :', d.wireInspector),
              _text('OTHER :', d.other2)),
        ],
      ),
    );
  }

  static pw.Widget _violationsStatement(RoomingReportData d) {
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
        pw.SizedBox(height: 8),
        pw.Row(children: [
          _radio(d.oneOrMoreViolations == 'Yes'),
          pw.Text('Yes', style: style),
        ]),
        pw.SizedBox(height: 4),
        pw.Row(children: [
          _radio(d.oneOrMoreViolations == 'No'),
          pw.Text('No', style: style),
        ]),
        pw.SizedBox(height: 10),
        pw.Text(
          'This inspection report is signed and certified under the pains and '
          'penalties of perjury.',
          style: pw.TextStyle(fontSize: 8.5, fontStyle: pw.FontStyle.italic),
        ),
      ],
    );
  }

  static pw.Widget _signatures(RoomingReportData d) {
    final bold = pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold);
    pw.Widget box(Uint8List? bytes) {
      final img = _image(bytes);
      return pw.Container(
        height: 110,
        alignment: pw.Alignment.center,
        child: img == null ? pw.SizedBox() : pw.Image(img, fit: pw.BoxFit.contain),
      );
    }

    return pw.Table(
      border: const pw.TableBorder(
        top: _side,
        left: _side,
        right: _side,
        bottom: _side,
        verticalInside: _side,
      ),
      columnWidths: const {
        0: pw.FlexColumnWidth(),
        1: pw.FlexColumnWidth(),
      },
      children: [
        pw.TableRow(
          verticalAlignment: pw.TableCellVerticalAlignment.bottom,
          children: [
            _cell(pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                box(d.inspectorSignature),
                pw.Text(
                  'Inspector Name: ${d.inspectorName}'
                  '${d.signDate.isEmpty ? '' : ', Date: ${d.signDate}'}',
                  style: bold,
                ),
              ],
            )),
            _cell(pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                box(d.receiverSignature),
                pw.Text('Receiver Name: ${d.receiverName}', style: bold),
              ],
            )),
          ],
        ),
      ],
    );
  }

  /// "Violation comments": every item marked X (with its comment and
  /// photos), grouped by section copy.
  static List<pw.Widget> _violationComments(RoomingReportData d) {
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

    var count = 0;
    for (final s in d.sections) {
      final loops = (d.loops[s.id] ?? 1).clamp(1, s.max);
      for (var l = 1; l <= loops; l++) {
        for (final item in s.items) {
          final a = d.answers[RoomingAnswerModel.keyOf(item.id, l)];
          if (a == null || a.status != RoomingAnswerModel.no) continue;
          count++;
          out.add(_violationRow(s.labelFor(l), item, a));
        }
      }
    }

    if (count == 0) {
      out.add(_row(_cell(pw.Center(
        child: pw.Text('No violations cited.', style: _cellStyle),
      ))));
    }
    return out;
  }

  static pw.Widget _violationRow(
      String section, RoomingItemModel item, RoomingReportAnswer a) {
    final photos = a.photos.map(_image).whereType<pw.MemoryImage>().toList();
    return _row(_cell(pw.Column(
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
    )));
  }
}

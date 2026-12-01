import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:quincy/Inspections/IceRink/Model/IceRinkAnswerModel.dart';
import 'package:quincy/Inspections/IceRink/Model/IceRinkChecklistModels.dart';
import 'package:quincy/Inspections/IceRink/Model/IceRinkInspectionModel.dart';


/// Everything printed on the Ice Rink report.
class IceRinkReportData {
  final String inspectionDate; // MM-dd-yyyy
  final String inspectedBy;
  final String nameOfRink;
  final String street;
  final String city;
  final String state;
  final String zip;
  final String contact;
  final String telephoneNumber;
  final String faxNumber;
  final List<IceRinkSectionModel> sections;

  /// item_id → 'Y' / 'X' / typed text.
  final Map<int, String> answers;

  /// item_id → photos of that item (image … image3), already read from
  /// disk.
  final Map<int, List<Uint8List>> photos;

  /// item_id → inspector comment (printed above the item's photos).
  final Map<int, String> comments;
  final String resurfacingPrior;
  final String resurfacingPerDay;
  final Map<String, String> weekdays; // checked days → number
  final String supply;
  final String supplyCapacity;
  final String exhaust;
  final String exhaustCapacity;
  final String squareFeet;
  final String ceilingHeight;

  /// IceRinkAirTest.key → sample (dates yyyy-MM-dd).
  final Map<String, IceRinkAirSample> airSamples;
  final String inspectorName;
  final Uint8List? inspectorSignature;
  final String inspectorSignDate; // MM-dd-yyyy
  final String personInChargeName;
  final Uint8List? personInChargeSignature;
  final String personInChargeSignDate; // MM-dd-yyyy

  const IceRinkReportData({
    this.inspectionDate = '',
    this.inspectedBy = '',
    this.nameOfRink = '',
    this.street = '',
    this.city = '',
    this.state = '',
    this.zip = '',
    this.contact = '',
    this.telephoneNumber = '',
    this.faxNumber = '',
    this.sections = const [],
    this.answers = const {},
    this.photos = const {},
    this.comments = const {},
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
    this.inspectorName = '',
    this.inspectorSignature,
    this.inspectorSignDate = '',
    this.personInChargeName = '',
    this.personInChargeSignature,
    this.personInChargeSignDate = '',
  });
}

/// 105 CMR 675.000 report (same layout as the web PDF): header,
/// establishment table, checklist (section rows + answer column),
/// resurfacer schedule, ventilation, size of rink, indoor air test
/// results, signatures.
class IceRinkReportPdf {
  IceRinkReportPdf._();

  /// The city seal. The first asset that exists is used; no logo when none
  /// is found. Put the path your other reports use first.
  static const List<String> logoAssets = [
    'assets/images/newlogo.png',
    'assets/images/newlogo.png',
    'assets/images/newlogo.png',
  ];

  static const _grey = PdfColor.fromInt(0xFFDDDDDD);
  static const _border = PdfColors.black;
  static const _side = pw.BorderSide(color: _border, width: .6);

  /// DateTime → MM-dd-yyyy ('' for null).
  static String usDate(DateTime? d) => d == null
      ? ''
      : '${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}-${d.year}';

  /// yyyy-MM-dd → MM-dd-yyyy.
  static String _usFromDb(String db) {
    final d = DateTime.tryParse(db);
    return d == null ? db : usDate(d);
  }

  /// "12:57" → "12:57:00" (like the web PDF).
  static String _time(String t) =>
      RegExp(r'^\d{1,2}:\d{2}$').hasMatch(t.trim()) ? '${t.trim()}:00' : t;

  /// 'Y' → Yes, 'X' → No, anything else as typed.
  static String answerText(String? v) {
    if (v == null) return '';
    if (v == IceRinkAnswerModel.yes) return 'Yes';
    if (v == IceRinkAnswerModel.no) return 'No';
    return v;
  }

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

  static Future<Uint8List> build(IceRinkReportData d) async {
    final logo = await _logo();
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(
        base: pw.Font.times(),
        bold: pw.Font.timesBold(),
        italic: pw.Font.timesItalic(),
      ),
    );
    final serifBold = pw.Font.timesBold();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(28, 24, 28, 28),
        build: (_) => [
          _header(logo, serifBold),
          pw.SizedBox(height: 10),
          pw.Text(
            '105 CMR 675.000: Chapter XI, Requirements to Maintain Air '
            'Quality in Indoor Skating Rinks',
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 2),
          ..._establishment(d),
          pw.SizedBox(height: 10),
          ..._checklist(d),
          pw.SizedBox(height: 6),
          ..._resurfacer(d),
          pw.SizedBox(height: 12),
          ..._airTest(d),
          pw.SizedBox(height: 4),
          pw.Text('* ppm = parts per million of air',
              style: const pw.TextStyle(fontSize: 6.5)),
          pw.SizedBox(height: 28),
          _signatures(d),
          ..._photos(d),
        ],
      ),
    );
    return doc.save();
  }

  // ---------------------------------------------------------------- header

  static pw.Widget _header(pw.MemoryImage? logo, pw.Font serif) {
    const small = pw.TextStyle(fontSize: 9);
    final bold9 = pw.TextStyle(font: serif, fontSize: 9);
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
                style: pw.TextStyle(font: serif, fontSize: 14)),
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

  static final _bold = pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold);
  static const _plain = pw.TextStyle(fontSize: 7.5);

  static pw.Widget _cell(pw.Widget child, {double v = 3}) => pw.Padding(
        padding: pw.EdgeInsets.symmetric(horizontal: 3, vertical: v),
        child: child,
      );

  static pw.Widget _labelCell(String label, String value) =>
      _cell(pw.Text('$label $value', style: _bold));

  /// One table row; [flex] gives the column widths.
  static pw.Widget _row(
    List<pw.Widget> cells, {
    List<double>? flex,
    bool top = false,
    PdfColor? color,
  }) {
    return pw.Table(
      border: pw.TableBorder(
        top: top ? _side : pw.BorderSide.none,
        left: _side,
        right: _side,
        bottom: _side,
        verticalInside: _side,
      ),
      columnWidths: {
        for (var i = 0; i < cells.length; i++)
          i: pw.FlexColumnWidth(flex != null && i < flex.length ? flex[i] : 1),
      },
      children: [
        pw.TableRow(
          decoration: color == null ? null : pw.BoxDecoration(color: color),
          verticalAlignment: pw.TableCellVerticalAlignment.middle,
          children: cells,
        ),
      ],
    );
  }

  /// "label  value" with the value on an underline.
  static pw.Widget _blank(String value, {double width = 50, double size = 11}) =>
      pw.Container(
        width: width,
        padding: const pw.EdgeInsets.only(left: 2, bottom: 1),
        decoration: const pw.BoxDecoration(
            border: pw.Border(bottom: pw.BorderSide(width: .6))),
        child: pw.Text(value,
            style: pw.TextStyle(fontSize: size, fontWeight: pw.FontWeight.bold)),
      );

  static pw.Widget _heading(String t) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 6, bottom: 4),
        child: pw.Text(t,
            style: pw.TextStyle(fontSize: 11.5, fontWeight: pw.FontWeight.bold)),
      );

  // ---------------------------------------------------------- establishment

  static List<pw.Widget> _establishment(IceRinkReportData d) => [
        _row([
          _labelCell('Date of Inspection:', d.inspectionDate),
          _labelCell('Inspection Conducted by:', d.inspectedBy),
        ], top: true),
        _row([_labelCell('Name of Rink:', d.nameOfRink)]),
        _row([_labelCell('Street:', d.street)]),
        _row([
          _labelCell('City:', d.city),
          _labelCell('State:', d.state),
        ]),
        _row([
          _labelCell('Zip Code:', d.zip),
          _labelCell('Contact:', d.contact),
        ]),
        _row([
          _labelCell('Telephone Number:', d.telephoneNumber),
          _labelCell('Fax Number:', d.faxNumber),
        ]),
      ];

  // -------------------------------------------------------------- checklist

  static List<pw.Widget> _checklist(IceRinkReportData d) {
    const flex = [6.0, 1.0];
    final out = <pw.Widget>[];
    var n = 0;
    for (var si = 0; si < d.sections.length; si++) {
      final s = d.sections[si];
      out.add(si == 0
          ? _row([
              _cell(pw.Center(child: pw.Text(s.displayName, style: _bold))),
              _cell(pw.Center(child: pw.Text('Answer Type', style: _bold))),
            ], flex: flex, top: true)
          : _row([
              _cell(pw.Center(child: pw.Text(s.displayName, style: _bold))),
            ]));
      for (final item in s.items) {
        n++;
        out.add(_row([
          _cell(pw.Text('$n. ${item.displayName}', style: _plain)),
          _cell(pw.Center(
            child: pw.Text(answerText(d.answers[item.id]),
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(fontSize: 9)),
          )),
        ], flex: flex));
      }
    }
    return out;
  }

  // ------------------------------------------- resurfacer / ventilation / size

  static List<pw.Widget> _resurfacer(IceRinkReportData d) {
    const text11 = pw.TextStyle(fontSize: 11);
    final dayBold = pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold);
    return [
      _heading('Resurfacer Schedule'),
      pw.Row(children: [
        pw.Text('Number of resurfacing prior to inspection, that day?  ',
            style: text11),
        _blank(d.resurfacingPrior, width: 56),
      ]),
      pw.SizedBox(height: 6),
      pw.Row(children: [
        pw.Text('Number of resurfacings per day:  ', style: text11),
        if (d.resurfacingPerDay.isNotEmpty)
          _blank(d.resurfacingPerDay, width: 40),
      ]),
      pw.SizedBox(height: 4),
      pw.Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final day in IceRinkWeekday.all)
            pw.Row(mainAxisSize: pw.MainAxisSize.min, children: [
              pw.Text(day.label, style: dayBold),
              pw.SizedBox(width: 3),
              _blank(d.weekdays[day.key] ?? '', width: 14, size: 8),
            ]),
        ],
      ),
      _heading('Type of Ventilation'),
      for (final v in [
        ['Supply', d.supply, d.supplyCapacity],
        ['Exhaust', d.exhaust, d.exhaustCapacity],
      ])
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 4),
          child: pw.Row(children: [
            pw.SizedBox(
                width: 50,
                child: pw.Text(v[0], style: const pw.TextStyle(fontSize: 9))),
            _blank(v[1], width: 52, size: 9),
            pw.SizedBox(width: 2),
            pw.Text('Capacity (CFM) ', style: text11),
            _blank(v[2], width: 30, size: 9),
          ]),
        ),
      _heading('Size of Rink'),
      pw.Row(children: [
        pw.Text('Square feet: ',
            style: pw.TextStyle(fontSize: 11.5, fontWeight: pw.FontWeight.bold)),
        _blank(d.squareFeet, width: 30),
        pw.SizedBox(width: 6),
        pw.Text('Ceiling height: ',
            style: pw.TextStyle(fontSize: 11.5, fontWeight: pw.FontWeight.bold)),
        _blank(d.ceilingHeight, width: 14),
      ]),
    ];
  }

  // ---------------------------------------------------------------- air test

  static List<pw.Widget> _airTest(IceRinkReportData d) {
    const flex = [1.45, 0.65, 0.8, 1.3, 1.25, 0.95, 0.8];
    final out = <pw.Widget>[
      _row([
        _cell(pw.Center(
          child: pw.Text('Indoor Air Test Results for Skating Rinks',
              style: pw.TextStyle(
                  fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
        )),
      ], top: true),
      _row([
        for (final h in const [
          'Sample',
          'Date',
          'Time',
          'Carbon Monoxide * ppm',
          'Nitrogen Dioxide * ppm',
          'Air Sample Device',
          'Remarks',
        ])
          _cell(pw.Text(h, style: _bold)),
      ], flex: flex),
    ];
    for (final g in IceRinkAirTest.groupKeys) {
      out.add(_row([
        _cell(pw.Center(
            child: pw.Text(IceRinkAirTest.groupLabelOf(g), style: _bold))),
      ], color: _grey));
      for (final t in IceRinkAirTest.ofGroup(g)) {
        final s = d.airSamples[t.key] ?? const IceRinkAirSample();
        out.add(_row([
          _cell(pw.Text(t.label, style: _bold), v: 4),
          _cell(pw.Text(_usFromDb(s.date), style: _bold)),
          _cell(pw.Text(_time(s.time), style: _bold)),
          _cell(pw.Text(s.carbonMonoxide, style: _plain)),
          _cell(pw.Text(s.nitrogenDioxide, style: _plain)),
          _cell(pw.Text(s.airSampleDevice, style: _plain)),
          _cell(pw.Text(s.remarks, style: _plain)),
        ], flex: flex));
      }
    }
    return out;
  }

  // ----------------------------------------------------------------- photos

  /// "Inspection Photos": one box per item that has photos – the item
  /// number and text, its answer and comment, then the pictures
  /// (3 per row). Boxes never split across pages.
  static List<pw.Widget> _photos(IceRinkReportData d) {
    final boxes = <pw.Widget>[];
    var n = 0;
    for (final s in d.sections) {
      for (final item in s.items) {
        n++;
        final imgs = (d.photos[item.id] ?? const <Uint8List>[])
            .map(_image)
            .whereType<pw.MemoryImage>()
            .toList();
        if (imgs.isEmpty) continue;
        final answer = answerText(d.answers[item.id]);
        final comment = (d.comments[item.id] ?? '').trim();
        boxes.add(pw.Container(
          width: double.infinity,
          margin: const pw.EdgeInsets.only(top: 8),
          padding: const pw.EdgeInsets.fromLTRB(8, 6, 8, 10),
          decoration: pw.BoxDecoration(
              border: pw.Border.all(color: _border, width: .6)),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('$n. ${item.displayName}', style: _bold),
              if (answer.isNotEmpty || comment.isNotEmpty) ...[
                pw.SizedBox(height: 3),
                pw.Text(
                  [
                    if (answer.isNotEmpty) 'Answer: $answer',
                    if (comment.isNotEmpty) 'Comment: $comment',
                  ].join('    '),
                  style: _plain,
                ),
              ],
              pw.SizedBox(height: 8),
              pw.Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final img in imgs)
                    pw.Container(
                      width: 165,
                      height: 120,
                      decoration: pw.BoxDecoration(
                          border:
                              pw.Border.all(color: PdfColors.grey400, width: .5)),
                      child: pw.Image(img, fit: pw.BoxFit.contain),
                    ),
                ],
              ),
            ],
          ),
        ));
      }
    }
    if (boxes.isEmpty) return const [];
    return [
      pw.SizedBox(height: 16),
      pw.Text('Inspection Photos',
          style: pw.TextStyle(fontSize: 11.5, fontWeight: pw.FontWeight.bold)),
      ...boxes,
    ];
  }

  // ------------------------------------------------------------- signatures

  static pw.Widget _signatures(IceRinkReportData d) {
    pw.Widget box(String who, String name, Uint8List? sign, String date) {
      final img = _image(sign);
      return pw.Container(
        height: 150,
        padding: const pw.EdgeInsets.all(4),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('$who Name: $name', style: _bold),
            pw.SizedBox(height: 10),
            pw.Text('$who Signature:', style: _bold),
            pw.Expanded(
              child: img == null
                  ? pw.SizedBox()
                  : pw.Align(
                      alignment: pw.Alignment.centerLeft,
                      child: pw.Image(img, height: 70, fit: pw.BoxFit.contain),
                    ),
            ),
            pw.Text('Date: $date', style: _bold),
          ],
        ),
      );
    }

    return pw.Table(
      border: pw.TableBorder.all(color: _border, width: .6),
      children: [
        pw.TableRow(children: [
          box('Inspector', d.inspectorName, d.inspectorSignature,
              d.inspectorSignDate),
          box('Person In Charge', d.personInChargeName,
              d.personInChargeSignature, d.personInChargeSignDate),
        ]),
      ],
    );
  }
}
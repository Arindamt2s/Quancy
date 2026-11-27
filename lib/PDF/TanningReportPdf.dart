import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:quincy/Inspections/Tanning/Model/TanningAnswerModel.dart';
import 'package:quincy/Inspections/Tanning/Model/TanningChecklistModels.dart';
import 'package:quincy/Inspections/Tanning/Model/TanningInspectionModel.dart';

/// What the inspector entered for one item.
class TanningReportAnswer {
  final String? status; // 'Y' / 'X' / null
  final String comment;
  final List<Uint8List> photos;

  const TanningReportAnswer({
    this.status,
    this.comment = '',
    this.photos = const [],
  });
}

/// Everything printed on the Tanning report.
class TanningReportData {
  final String establishmentName;
  final String address;
  final String personInCharge;
  final String phone;
  final String inspectionDate; // MM-dd-yyyy
  final String tanningDevices;
  final String inspectedBy;
  final int? purposeId; // TanningPurpose.id
  final List<TanningItemModel> items;

  /// item_id → answer.
  final Map<int, TanningReportAnswer> answers;
  final String reinspectionDate; // MM-dd-yyyy or ''
  final String signDate; // MM-dd-yyyy
  final Uint8List? inspectorSignature;
  final Uint8List? personInChargeSignature;

  const TanningReportData({
    this.establishmentName = '',
    this.address = '',
    this.personInCharge = '',
    this.phone = '',
    this.inspectionDate = '',
    this.tanningDevices = '',
    this.inspectedBy = '',
    this.purposeId,
    this.items = const [],
    this.answers = const {},
    this.reinspectionDate = '',
    this.signDate = '',
    this.inspectorSignature,
    this.personInChargeSignature,
  });
}

/// 105 CMR 123.000 Tanning Facility / Device Inspection Report (same layout
/// as the web PDF): header, establishment table, reason for inspection,
/// REGULATION PROVISION / YES / NO / COMMENT table, reinspection date, date,
/// the two signatures, then the photos of each item.
class TanningReportPdf {
  TanningReportPdf._();

  /// The city seal. The first asset that exists is used; no logo when none
  /// is found. Put the path your other reports use first.
  static const List<String> logoAssets = [
    'assets/images/newlogo.png',
    'assets/images/newlogo.png',
    'assets/images/newlogo.png',
  ];

  static const _grey = PdfColor.fromInt(0xFFEDEDED);
  static const _border = PdfColors.black;
  static const _side = pw.BorderSide(color: _border, width: .6);

  /// Tick drawn as a shape (the built-in fonts have no ✓ glyph).
  static const _checkSvg =
      '<svg viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg">'
      '<path d="M3 12 L9 18 L21 5" fill="none" stroke="#000" '
      'stroke-width="3.2"/></svg>';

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

  static Future<Uint8List> build(TanningReportData d) async {
    final logo = await _logo();
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(
        base: pw.Font.helvetica(),
        bold: pw.Font.helveticaBold(),
        italic: pw.Font.helveticaOblique(),
      ),
    );
    final serifBold = pw.Font.timesBold();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(28, 24, 28, 28),
        build: (_) => [
          _header(logo, serifBold),
          pw.SizedBox(height: 14),
          pw.Center(
            child: pw.Column(children: [
              for (final t in const [
                'CITY OF QUINCY',
                'STATE SANITARY CODE: TANNING FACILITIES',
                '105 CMR 123.000',
              ])
                pw.Text(t,
                    style: pw.TextStyle(font: serifBold, fontSize: 10.5)),
            ]),
          ),
          pw.SizedBox(height: 4),
          ..._establishment(d),
          pw.SizedBox(height: 10),
          ..._checklist(d),
          pw.SizedBox(height: 12),
          _labelValue('Reinspection date if required:', d.reinspectionDate),
          pw.SizedBox(height: 4),
          _labelValue('Date:', d.signDate),
          pw.SizedBox(height: 8),
          _signatures(d),
          ..._photos(d),
        ],
      ),
    );
    return doc.save();
  }

  // ---------------------------------------------------------------- header

  static pw.Widget _header(pw.MemoryImage? logo, pw.Font serif) {
    final small = pw.TextStyle(font: pw.Font.times(), fontSize: 9);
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

  static const _cellStyle = pw.TextStyle(fontSize: 7.5);
  static final _boldCell =
      pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold);

  static pw.Widget _cell(pw.Widget child, {double v = 3}) => pw.Padding(
        padding: pw.EdgeInsets.symmetric(horizontal: 4, vertical: v),
        child: child,
      );

  static pw.Widget _bold(String t) => _cell(pw.Text(t, style: _boldCell));
  static pw.Widget _plain(String t) =>
      _cell(pw.Text(t, style: const pw.TextStyle(fontSize: 8)));

  /// One table row; [flex] gives the column widths. The first row also
  /// draws the top border.
  static pw.Widget _row(
    List<pw.Widget> cells, {
    List<double>? flex,
    bool top = false,
    bool middle = true,
    PdfColor? color,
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
          decoration: color == null ? null : pw.BoxDecoration(color: color),
          verticalAlignment: middle
              ? pw.TableCellVerticalAlignment.middle
              : pw.TableCellVerticalAlignment.top,
          children: cells,
        ),
      ],
    );
  }

  static pw.Widget _radio(bool selected) => pw.Container(
        width: 10,
        height: 10,
        margin: const pw.EdgeInsets.only(right: 4),
        decoration: pw.BoxDecoration(
          shape: pw.BoxShape.circle,
          border: pw.Border.all(color: _border, width: .7),
        ),
        child: selected
            ? pw.Center(
                child: pw.Container(
                  width: 5.5,
                  height: 5.5,
                  decoration: const pw.BoxDecoration(
                      shape: pw.BoxShape.circle, color: PdfColors.black),
                ),
              )
            : null,
      );

  static pw.Widget _labelValue(String label, String value) => pw.Row(
        children: [
          pw.Text(label,
              style:
                  pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(width: 4),
          pw.Text(value, style: const pw.TextStyle(fontSize: 8.5)),
        ],
      );

  // ---------------------------------------------------------------- tables

  static const _estFlex = [1.0, 1.6, 0.9, 1.6];

  static List<pw.Widget> _establishment(TanningReportData d) => [
        _row([
          _cell(
            pw.Center(
              child: pw.Text('TANNING FACILITY/DEVICE INSPECTION REPORT',
                  style: pw.TextStyle(
                      fontSize: 13, fontWeight: pw.FontWeight.bold)),
            ),
            v: 4,
          ),
        ], top: true),
        _row([
          _bold('NAME OF\nESTABLISHMENT'),
          _plain(d.establishmentName),
          _bold('ADDRESS'),
          _plain(d.address),
        ], flex: _estFlex),
        _row([
          _bold('PERSON IN\nCHARGE'),
          _plain(d.personInCharge),
          _bold('PHONE'),
          _plain(d.phone),
        ], flex: _estFlex),
        _row([
          _bold('DATE OF\nINSPECTION'),
          _plain(d.inspectionDate),
          _bold('# TANNING\nDEVICES'),
          _plain(d.tanningDevices),
          _bold('INSPECTED BY'),
          _plain(d.inspectedBy),
        ], flex: const [1.0, 0.9, 0.7, 1.15, 0.85, 0.5]),
        _row([
          _cell(
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('REASON FOR INSPECTION:', style: _boldCell),
                pw.SizedBox(height: 6),
                pw.Row(
                  children: [
                    for (final p in TanningPurpose.all)
                      pw.Expanded(
                        child: pw.Row(children: [
                          _radio(d.purposeId == p.id),
                          pw.Text(p.label,
                              style: const pw.TextStyle(fontSize: 8.5)),
                        ]),
                      ),
                  ],
                ),
                pw.SizedBox(height: 2),
              ],
            ),
            v: 4,
          ),
        ]),
      ];

  /// REGULATION PROVISION | YES | NO | COMMENT
  static List<pw.Widget> _checklist(TanningReportData d) {
    const flex = [6.2, .5, .5, 3.0];
    pw.Widget mark(bool on) => _cell(pw.Center(
          child: on
              ? pw.SizedBox(
                  width: 10, height: 10, child: pw.SvgImage(svg: _checkSvg))
              : pw.SizedBox(width: 10, height: 10),
        ));

    return [
      _row([
        _cell(pw.Center(child: pw.Text('REGULATION PROVISION', style: _boldCell))),
        _cell(pw.Center(child: pw.Text('YES', style: _boldCell))),
        _cell(pw.Center(child: pw.Text('NO', style: _boldCell))),
        _cell(pw.Center(child: pw.Text('COMMENT', style: _boldCell))),
      ], flex: flex, top: true, color: _grey),
      for (final item in d.items)
        _row([
          _cell(pw.Text(item.displayName, style: _cellStyle)),
          mark(d.answers[item.id]?.status == TanningAnswerModel.yes),
          mark(d.answers[item.id]?.status == TanningAnswerModel.no),
          _cell(pw.Text(d.answers[item.id]?.comment ?? '', style: _cellStyle)),
        ], flex: flex),
    ];
  }

  // ---------------------------------------------------------- signatures

  static pw.Widget _signatures(TanningReportData d) {
    pw.Widget box(String title, Uint8List? bytes) {
      final img = _image(bytes);
      return pw.Container(
        height: 175,
        padding: const pw.EdgeInsets.all(4),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(title, style: _boldCell),
            pw.SizedBox(height: 4),
            pw.Expanded(
              child: img == null
                  ? pw.SizedBox()
                  : pw.Center(child: pw.Image(img, fit: pw.BoxFit.contain)),
            ),
          ],
        ),
      );
    }

    return pw.Table(
      border: pw.TableBorder.all(color: _border, width: .6),
      children: [
        pw.TableRow(children: [
          box('Inspector:', d.inspectorSignature),
          box('Person in charge:', d.personInChargeSignature),
        ]),
      ],
    );
  }

  // ---------------------------------------------------------------- photos

  /// One box per item that has photos: the item text, then its photos.
  static List<pw.Widget> _photos(TanningReportData d) {
    final out = <pw.Widget>[];
    for (final item in d.items) {
      final imgs = (d.answers[item.id]?.photos ?? const <Uint8List>[])
          .map(_image)
          .whereType<pw.MemoryImage>()
          .toList();
      if (imgs.isEmpty) continue;
      out.add(pw.Container(
        width: double.infinity,
        margin: const pw.EdgeInsets.only(top: 6),
        padding: const pw.EdgeInsets.fromLTRB(8, 6, 8, 14),
        decoration: pw.BoxDecoration(
            border: pw.Border.all(color: _border, width: .6)),
        child: pw.Column(
          children: [
            pw.Text(item.displayName,
                textAlign: pw.TextAlign.center, style: _cellStyle),
            pw.SizedBox(height: 14),
            pw.Wrap(
              alignment: pw.WrapAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final img in imgs)
                  pw.Image(img, width: 110, height: 75, fit: pw.BoxFit.cover),
              ],
            ),
          ],
        ),
      ));
    }
    return out;
  }
}

import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:quincy/Inspections/Rodent/Model/RodentModels.dart';

/// ✓ / ✗ and comment of one item, for the report.
class RodentReportAnswer {
  final String? status; // 'Y', 'X' or null
  final String comment;
  const RodentReportAnswer({this.status, this.comment = ''});
}

/// Everything printed on the Rodent Inspection Report.
class RodentReportData {
  final String establishmentType;
  final String address;
  final String dateOfComplaint; // MM/dd/yyyy
  final String natureOfComplaint;
  final String dateOfInspection; // MM/dd/yyyy
  final String complainantName;
  final String phone;
  final String inspectorName;
  final List<RodentSectionModel> sections;

  /// item id → answer.
  final Map<int, RodentReportAnswer> answers;

  final String totalArsScore;
  final String notes;
  final String lat;
  final String long;
  final String baiting;

  /// City seal shown top-left (optional), e.g. from rootBundle.
  final Uint8List? logo;

  const RodentReportData({
    required this.establishmentType,
    required this.address,
    required this.dateOfComplaint,
    required this.natureOfComplaint,
    required this.dateOfInspection,
    required this.complainantName,
    required this.phone,
    required this.inspectorName,
    required this.sections,
    required this.answers,
    required this.totalArsScore,
    required this.notes,
    required this.lat,
    required this.long,
    required this.baiting,
    this.logo,
  });
}

/// RODENT INSPECTION REPORT (same layout as the web PDF).
class RodentReportPdf {
  RodentReportPdf._();

  static const _border = PdfColors.black;
  static const double _fs = 7.5; // table text
  static const double _labelFs = 8;

  /// DateTime → "11/23/2026" ('' when null).
  static String usDate(DateTime? d) => d == null
      ? ''
      : '${d.month.toString().padLeft(2, '0')}/'
          '${d.day.toString().padLeft(2, '0')}/${d.year}';

  static const _checkSvg =
      '<svg viewBox="0 0 12 12" xmlns="http://www.w3.org/2000/svg">'
      '<path d="M1.5 6.5 L4.5 9.5 L10.5 2.5" stroke="black" '
      'stroke-width="1.8" fill="none"/></svg>';

  static Future<Uint8List> build(RodentReportData d) async {
    final doc = pw.Document(title: 'Rodent Inspection Report');
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.fromLTRB(40, 30, 40, 30),
        build: (_) => [
          _header(d),
          pw.SizedBox(height: 12),
          _titleBox(),
          pw.SizedBox(height: 10),
          _establishment(d),
          pw.SizedBox(height: 8),
          _legend(),
          pw.SizedBox(height: 6),
          for (final s in d.sections) _section(s, d.answers),
          pw.SizedBox(height: 60),
          _footer(d),
        ],
      ),
    );
    return doc.save();
  }

  // ---------------------------------------------------------------- header

  static pw.Widget _header(RodentReportData d) {
    const small = pw.TextStyle(fontSize: 8);
    final bold = pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold);
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      children: [
        pw.SizedBox(
          width: 150,
          child: pw.Column(children: [
            if (d.logo != null)
              pw.Image(pw.MemoryImage(d.logo!), width: 60, height: 60),
            pw.SizedBox(height: 4),
            pw.Text('Marli Casli, MPH, MS', style: bold),
            pw.Text('Commissioner of Public Health', style: bold),
          ]),
        ),
        pw.Expanded(
          child: pw.Column(children: [
            pw.Text('City of Quincy, Massachusetts',
                style: pw.TextStyle(
                    fontSize: 13, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 6),
            pw.Text('THOMAS P. KOCH, MAYOR', style: bold),
            pw.SizedBox(height: 6),
            pw.Text('DEPARTMENT OF HEALTH', style: bold),
            pw.Text('440 East Squantum Street', style: small),
            pw.Text('Quincy, MA 02171', style: small),
          ]),
        ),
        pw.SizedBox(
          width: 130,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('Telephone: (617) 376-1275', style: bold),
              pw.Text('Fax: (617) 376-1271', style: bold),
            ],
          ),
        ),
      ],
    );
  }

  static pw.Widget _titleBox() => pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(vertical: 4),
        decoration: pw.BoxDecoration(border: pw.Border.all(color: _border)),
        alignment: pw.Alignment.center,
        child: pw.Text('RODENT INSPECTION REPORT',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
      );

  // ---------------------------------------------------------- table helpers

  /// One cell of a row: [flex] sets its width.
  static _C _cell(
    String text, {
    int flex = 1,
    bool bold = false,
    double? fontSize,
    pw.Alignment align = pw.Alignment.centerLeft,
    double minHeight = 16,
  }) =>
      _C(
        flex,
        pw.Container(
          constraints: pw.BoxConstraints(minHeight: minHeight),
          padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 2),
          alignment: align,
          child: pw.Text(text,
              style: pw.TextStyle(
                fontSize: fontSize ?? (bold ? _labelFs : _fs),
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              )),
        ),
      );

  /// One bordered row (a one-row table, so every cell gets the row height).
  /// Only the first row of a block draws its top line.
  static pw.Widget _row(List<_C> cells, {bool first = false}) {
    const side = pw.BorderSide(color: _border, width: 0.6);
    return pw.Table(
      border: pw.TableBorder(
        top: first ? side : pw.BorderSide.none,
        left: side,
        right: side,
        bottom: side,
        verticalInside: side,
      ),
      columnWidths: {
        for (var i = 0; i < cells.length; i++)
          i: pw.FlexColumnWidth(cells[i].flex.toDouble()),
      },
      children: [
        pw.TableRow(
          verticalAlignment: pw.TableCellVerticalAlignment.middle,
          children: [for (final c in cells) c.child],
        ),
      ],
    );
  }

  // ------------------------------------------------------- establishment

  /// Label / value columns: 1.3 | 1.6 | 1.0 | 1.0 | 1.0 | 1.0 (×10).
  static pw.Widget _establishment(RodentReportData d) => pw.Column(children: [
        _row(first: true, [
          _cell('Establishment\nType', flex: 13, bold: true, minHeight: 22),
          _cell(d.establishmentType, flex: 26),
          _cell('Address', flex: 10, bold: true),
          _cell(d.address, flex: 20),
        ]),
        _row([
          _cell('Date of Complaint', flex: 13, bold: true, minHeight: 22),
          _cell(d.dateOfComplaint, flex: 16),
          _cell('Nature of\nComplaint', flex: 10, bold: true),
          _cell(d.natureOfComplaint, flex: 10),
          _cell('Date of\nInspection', flex: 10, bold: true),
          _cell(d.dateOfInspection, flex: 10),
        ]),
        _row([
          _cell('Name of\nComplainant', flex: 13, bold: true, minHeight: 22),
          _cell(d.complainantName, flex: 16),
          _cell('Phone', flex: 10, bold: true),
          _cell(d.phone, flex: 10),
          _cell('Inspected By', flex: 10, bold: true),
          _cell(d.inspectorName, flex: 10),
        ]),
      ]);

  static pw.Widget _legend() {
    final style = pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold);
    return pw.RichText(
      text: pw.TextSpan(style: style, children: [
        const pw.TextSpan(
            text: 'Regulation 105 CMR 435.000. The items marked below with an '
                '"X" indicate the violated provisions of 105 CMR 435.000 '
                'Items marked with a "'),
        pw.WidgetSpan(
            child: pw.SvgImage(svg: _checkSvg, width: 7, height: 7)),
        const pw.TextSpan(text: '" are satisfactory.'),
      ]),
    );
  }

  // ------------------------------------------------------------- sections

  static const int _nameFlex = 46;
  static const int _markFlex = 9;
  static const int _commentFlex = 45;

  static _C _mark(String? status) {
    pw.Widget child;
    if (status == RodentAnswerModel.no) {
      child = pw.Text('X',
          style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold));
    } else if (status == RodentAnswerModel.yes) {
      child = pw.SvgImage(svg: _checkSvg, width: 8, height: 8);
    } else {
      child = pw.SizedBox();
    }
    return _C(
      _markFlex,
      pw.Container(
        constraints: const pw.BoxConstraints(minHeight: 12),
        alignment: pw.Alignment.center,
        child: child,
      ),
    );
  }

  static pw.Widget _section(
      RodentSectionModel s, Map<int, RodentReportAnswer> answers) {
    return pw.Column(children: [
      _row(first: true, [
        _cell(s.name.toUpperCase(),
            flex: _nameFlex, bold: true, align: pw.Alignment.center),
        _cell('X / Y', flex: _markFlex, bold: true, align: pw.Alignment.center),
        _cell('VIOLATIONS / COMMENTS',
            flex: _commentFlex, bold: true, align: pw.Alignment.center),
      ]),
      for (final item in s.items)
        _row([
          _cell(item.displayName,
              flex: _nameFlex, bold: true, fontSize: 6.5, minHeight: 12),
          _mark(answers[item.id]?.status),
          _cell(answers[item.id]?.comment ?? '',
              flex: _commentFlex, fontSize: 6.5, minHeight: 12),
        ]),
    ]);
  }

  // --------------------------------------------------------------- footer

  static pw.Widget _footer(RodentReportData d) => pw.Column(children: [
        _row(first: true, [
          _cell('TOTAL ARS\nSCORE FOR\nPROPERTY',
              flex: 13, bold: true, minHeight: 30),
          _cell(d.totalArsScore, flex: 13),
          _cell('OTHER NOTES\nOF INSPECTOR', flex: 13, bold: true),
          _cell(d.notes, flex: 13),
          _cell('Lat', flex: 13, bold: true),
          _cell(d.lat, flex: 10),
        ]),
        _row([
          _cell('Long', flex: 13, bold: true),
          _cell(d.long, flex: 26),
          _cell('Baiting', flex: 13, bold: true),
          _cell(d.baiting, flex: 23),
        ]),
      ]);
}

/// A cell and its width share.
class _C {
  final int flex;
  final pw.Widget child;
  const _C(this.flex, this.child);
}

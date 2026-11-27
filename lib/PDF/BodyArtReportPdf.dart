import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// One checklist row of the report.
class BodyArtReportItem {
  final String name;
  final bool hasYesNo;
  final String? status; // 'Y' → ✓, 'N' → X
  final String comment;
  final List<Uint8List> photos;

  const BodyArtReportItem({
    required this.name,
    required this.hasYesNo,
    this.status,
    this.comment = '',
    this.photos = const [],
  });
}

/// Everything the "Body Art Nursing Inspection Form" PDF shows.
class BodyArtReportData {
  final String facilityName;
  final String address;
  final String personInCharge;
  final bool bodyPiercing;
  final bool tattooing;
  final String? inspectionType;
  final String inspectionDate; // MM-dd-yyyy
  final String inspectorName;
  final List<BodyArtReportItem> items;
  final Uint8List? operatorSignature;
  final String operatorSignDate;
  final Uint8List? healthSignature;
  final String healthSignDate;

  const BodyArtReportData({
    required this.facilityName,
    required this.address,
    required this.personInCharge,
    required this.bodyPiercing,
    required this.tattooing,
    required this.inspectionType,
    required this.inspectionDate,
    required this.inspectorName,
    required this.items,
    this.operatorSignature,
    this.operatorSignDate = '',
    this.healthSignature,
    this.healthSignDate = '',
  });
}

/// Builds the City of Quincy "Body Art Nursing Inspection Form" PDF
/// (same layout as the web report).
class BodyArtReportPdf {
  /// City seal shown top-left. Use the same asset as the other reports;
  /// if it is missing the header is drawn without it.
  static const logoAsset = 'assets/images/quincy_logo.png';

  static const _inspectionTypes = [
    'Routine',
    'Follow-up',
    'Complaint',
    'Licensure',
    'Other',
  ];

  static const _border = PdfColors.black;
  static const _line = 0.6;

  static Future<Uint8List> build(BodyArtReportData d) async {
    pw.MemoryImage? logo;
    try {
      final bytes = await rootBundle.load(logoAsset);
      logo = pw.MemoryImage(bytes.buffer.asUint8List());
    } catch (_) {
      logo = null;
    }

    final times = pw.Font.times();
    final timesBold = pw.Font.timesBold();
    final helv = pw.Font.helvetica();
    final helvBold = pw.Font.helveticaBold();

    final doc = pw.Document(
      title: 'Body Art Nursing Inspection Form',
      author: 'City of Quincy Health Department',
    );

    final base = pw.TextStyle(font: helv, fontSize: 8);
    final bold = pw.TextStyle(font: helvBold, fontSize: 8);

    final photoItems = d.items.where((i) => i.photos.isNotEmpty).toList();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.fromLTRB(36, 28, 36, 28),
        theme: pw.ThemeData.withFont(base: helv, bold: helvBold),
        build: (context) => [
          _letterhead(logo, times, timesBold),
          pw.SizedBox(height: 12),
          pw.Center(
            child: pw.Text('City of Quincy Health Department',
                style: pw.TextStyle(font: timesBold, fontSize: 13)),
          ),
          pw.Center(
            child: pw.Text('Body Art Nursing Inspection Form',
                style: pw.TextStyle(font: timesBold, fontSize: 13)),
          ),
          pw.SizedBox(height: 6),
          _infoBox(d, base),
          pw.SizedBox(height: 8),
          _legend(bold),
          pw.SizedBox(height: 8),
          _itemsTable(d, base, bold),
          pw.SizedBox(height: 14),
          _signatures(d, bold),
          if (photoItems.isNotEmpty) ...[
            pw.SizedBox(height: 16),
            pw.Text('PHOTOS', style: bold.copyWith(fontSize: 9)),
            pw.SizedBox(height: 6),
            for (final item in photoItems) _photoBlock(item, base, bold),
          ],
        ],
      ),
    );

    return doc.save();
  }

  // ---------------- Letterhead ----------------

  static pw.Widget _letterhead(
      pw.MemoryImage? logo, pw.Font times, pw.Font timesBold) {
    final small = pw.TextStyle(font: times, fontSize: 9.5);
    final smallBold = pw.TextStyle(font: timesBold, fontSize: 9.5);

    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(
          width: 150,
          child: pw.Column(
            children: [
              if (logo != null)
                pw.Image(logo, width: 72, height: 72)
              else
                pw.SizedBox(height: 72),
              pw.SizedBox(height: 4),
              pw.Text('Marli Casili, MPH, MS', style: smallBold),
              pw.Text('Commissioner of Public Health', style: smallBold),
            ],
          ),
        ),
        pw.Expanded(
          child: pw.Column(
            children: [
              pw.Text('City of Quincy, Massachusetts',
                  style: pw.TextStyle(font: timesBold, fontSize: 14)),
              pw.SizedBox(height: 6),
              pw.Text('THOMAS P. KOCH, MAYOR',
                  style: pw.TextStyle(font: timesBold, fontSize: 10.5)),
              pw.SizedBox(height: 6),
              pw.Text('DEPARTMENT OF HEALTH',
                  style: pw.TextStyle(font: timesBold, fontSize: 10.5)),
              pw.Text('440 East Squantum Street', style: small),
              pw.Text('Quincy, MA 02171', style: small),
            ],
          ),
        ),
        pw.SizedBox(
          width: 140,
          child: pw.Padding(
            padding: const pw.EdgeInsets.only(top: 70),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('Telephone:  (617) 376-1275', style: smallBold),
                pw.Text('Fax:  (617) 376-1271', style: smallBold),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ---------------- Facility box ----------------

  static pw.Widget _infoBox(BodyArtReportData d, pw.TextStyle base) {
    pw.Widget row(pw.Widget child) => pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
          decoration: const pw.BoxDecoration(
            border: pw.Border(bottom: pw.BorderSide(color: _border, width: _line)),
          ),
          child: child,
        );

    final both = d.bodyPiercing && d.tattooing;
    final type = (d.inspectionType ?? '').toLowerCase();

    return pw.Container(
      decoration: pw.BoxDecoration(
          border: pw.Border.all(color: _border, width: _line)),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          row(pw.Text('Name of Facility: ${d.facilityName}', style: base)),
          row(pw.Text('Address: ${d.address}', style: base)),
          row(pw.Text('Person in Charge: ${d.personInCharge}', style: base)),
          row(pw.Row(children: [
            pw.SizedBox(
                width: 130,
                child: pw.Text('Type of Body Art Performed:', style: base)),
            pw.Expanded(
                child: _radio('Body Piercing', d.bodyPiercing && !both, base)),
            pw.Expanded(child: _radio('Tattooing', d.tattooing && !both, base)),
            pw.Expanded(child: _radio('Both', both, base)),
          ])),
          row(pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('Inspection Type:', style: base),
              pw.SizedBox(height: 5),
              pw.Row(children: [
                for (final t in _inspectionTypes)
                  pw.Expanded(
                      child: _radio(t, type == t.toLowerCase(), base)),
              ]),
              pw.SizedBox(height: 2),
            ],
          )),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            child: pw.Row(children: [
              pw.Expanded(
                  child: pw.Text('Inspection Date: ${d.inspectionDate}',
                      style: base)),
              pw.Expanded(
                  child: pw.Text('Inspector Name: ${d.inspectorName}',
                      style: base)),
            ]),
          ),
        ],
      ),
    );
  }

  static pw.Widget _radio(String label, bool selected, pw.TextStyle style) {
    return pw.Row(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Container(
          width: 10,
          height: 10,
          alignment: pw.Alignment.center,
          decoration: pw.BoxDecoration(
            shape: pw.BoxShape.circle,
            border: pw.Border.all(color: _border, width: 0.7),
          ),
          child: selected
              ? pw.Container(
                  width: 5.5,
                  height: 5.5,
                  decoration: const pw.BoxDecoration(
                    shape: pw.BoxShape.circle,
                    color: PdfColors.black,
                  ),
                )
              : null,
        ),
        pw.SizedBox(width: 5),
        pw.Text(label, style: style),
      ],
    );
  }

  // ---------------- Legend + table ----------------

  /// Hand-drawn ✓ (the built-in PDF fonts have no check mark glyph).
  static pw.Widget _check({double size = 9}) => pw.SizedBox(
        width: size,
        height: size,
        child: pw.CustomPaint(
          size: PdfPoint(size, size),
          painter: (canvas, s) {
            canvas
              ..setStrokeColor(PdfColors.black)
              ..setLineWidth(size * 0.17)
              ..setLineCap(PdfLineCap.round)
              ..setLineJoin(PdfLineJoin.round)
              ..moveTo(s.x * 0.08, s.y * 0.5)
              ..lineTo(s.x * 0.38, s.y * 0.12)
              ..lineTo(s.x * 0.95, s.y * 0.92)
              ..strokePath();
          },
        ),
      );

  static pw.Widget _legend(pw.TextStyle bold) {
    return pw.RichText(
      text: pw.TextSpan(
        style: bold,
        children: [
          const pw.TextSpan(
            text: 'Ordinance Chapter 8.36.000. The items marked below with an '
                '" X " indicate the violated provisions of 8.36.000.00. '
                'Items marked with a "',
          ),
          pw.WidgetSpan(child: _check(size: 7.5), baseline: -1),
          const pw.TextSpan(text: '" are satisfactory'),
        ],
      ),
    );
  }

  static pw.Widget _itemsTable(
      BodyArtReportData d, pw.TextStyle base, pw.TextStyle bold) {
    pw.Widget cell(pw.Widget child, {bool center = false}) => pw.Container(
          constraints: const pw.BoxConstraints(minHeight: 15),
          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
          alignment: center ? pw.Alignment.center : pw.Alignment.centerLeft,
          child: child,
        );

    pw.Widget mark(BodyArtReportItem i) {
      if (!i.hasYesNo) return pw.SizedBox();
      switch ((i.status ?? '').toUpperCase()) {
        case 'Y':
          return _check(size: 10);
        case 'N':
          return pw.Text('X', style: bold.copyWith(fontSize: 11));
        default:
          return pw.SizedBox();
      }
    }

    return pw.Table(
      border: pw.TableBorder.all(color: _border, width: _line),
      columnWidths: const {
        0: pw.FixedColumnWidth(26),
        1: pw.FlexColumnWidth(5.4),
        2: pw.FixedColumnWidth(40),
        3: pw.FlexColumnWidth(2.6),
      },
      children: [
        pw.TableRow(children: [
          cell(pw.SizedBox()),
          cell(pw.Text('REGULATION', style: bold), center: true),
          cell(pw.Text('X / Y', style: bold), center: true),
          cell(pw.Text('VIOLATIONS / COMMENTS', style: bold), center: true),
        ]),
        for (final i in d.items)
          pw.TableRow(
            verticalAlignment: pw.TableCellVerticalAlignment.middle,
            children: [
              cell(pw.SizedBox()),
              cell(pw.Text(i.name, style: base)),
              cell(mark(i), center: true),
              cell(pw.Text(i.comment, style: base)),
            ],
          ),
      ],
    );
  }

  // ---------------- Signatures ----------------

  /// Fixed sizes: MultiPage gives its children an UNBOUNDED height, so
  /// nothing here may use Expanded / stretch vertically (that caused the
  /// "Flex.layout" error when the Email tab built the PDF).
  static const double _signBoxHeight = 96;
  static const double _signImageHeight = 58;

  static pw.Widget _signatures(BodyArtReportData d, pw.TextStyle bold) {
    pw.Widget box(String title, Uint8List? sign, String date) => pw.Expanded(
          child: pw.Container(
            height: _signBoxHeight,
            padding: const pw.EdgeInsets.all(4),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(title, style: bold),
                pw.SizedBox(
                  height: _signImageHeight,
                  width: double.infinity,
                  child: sign == null
                      ? pw.SizedBox()
                      : pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(
                              horizontal: 20, vertical: 2),
                          child: pw.Image(pw.MemoryImage(sign),
                              fit: pw.BoxFit.contain,
                              alignment: pw.Alignment.centerLeft),
                        ),
                ),
                pw.Text('Date: $date', style: bold),
              ],
            ),
          ),
        );

    return pw.Container(
      height: _signBoxHeight,
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(color: _border, width: _line),
          left: pw.BorderSide(color: _border, width: _line),
          right: pw.BorderSide(color: _border, width: _line),
          bottom: pw.BorderSide(color: _border, width: 1.4),
        ),
      ),
      child: pw.Row(
        children: [
          box('OPERATOR SIGN:', d.operatorSignature, d.operatorSignDate),
          pw.Container(width: _line, height: _signBoxHeight, color: _border),
          box('QUINCY HEALTH DEPARTMENT INSPECTOR SIGN:', d.healthSignature,
              d.healthSignDate),
        ],
      ),
    );
  }

  // ---------------- Photos ----------------

  static pw.Widget _photoBlock(
      BodyArtReportItem item, pw.TextStyle base, pw.TextStyle bold) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 10),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(item.name, style: bold),
          pw.SizedBox(height: 4),
          pw.Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in item.photos)
                pw.Container(
                  width: 120,
                  height: 120,
                  decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: PdfColors.grey500, width: 0.5)),
                  child: pw.Image(pw.MemoryImage(p), fit: pw.BoxFit.cover),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
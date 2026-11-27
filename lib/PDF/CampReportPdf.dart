import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:quincy/Inspections/Camp/Model/CampAnswerModel.dart';
import 'package:quincy/Inspections/Camp/Model/CampChecklistModel.dart';

/// One item's answer for the report.
class CampReportAnswer {
  final String? result; // YES / NO / NA
  final String comment;

  /// Item photos (file bytes), printed on the last page(s)
  final List<Uint8List> photos;

  const CampReportAnswer({
    this.result,
    this.comment = '',
    this.photos = const [],
  });
}

/// Everything the Camp report needs.
class CampReportData {
  final String campName;
  final String address;
  final String ownerOperator;
  final String offSeasonAddress;
  final String campDirector;
  final String phone;
  final String inspectionDate; // MM-dd-yyyy
  final String campType;
  final String waterSource;
  final String camperCapacity;
  final String inspectedBy;
  final List<CampChecklistSectionNode> checklist;
  final Map<int, CampReportAnswer> answers;
  final Uint8List? signature;
  final Uint8List? logo;

  const CampReportData({
    required this.campName,
    required this.address,
    required this.ownerOperator,
    required this.offSeasonAddress,
    required this.campDirector,
    required this.phone,
    required this.inspectionDate,
    required this.campType,
    required this.waterSource,
    required this.camperCapacity,
    required this.inspectedBy,
    required this.checklist,
    required this.answers,
    this.signature,
    this.logo,
  });
}

/// "RECREATIONAL CAMP FOR CHILDREN INSPECTION FORM" (105 CMR 430.000),
/// same layout as the web PDF.
class CampReportPdf {
  CampReportPdf._();

  static const _green = PdfColor.fromInt(0xFF00B050);
  static const _lightGreen = PdfColor.fromInt(0xFF92D050);
  static const _border = PdfColors.black;

  // Item table column widths (A4 portrait, 30pt margins → 535pt)
  static const _wReg = 62.0;
  static const _wText = 275.0;
  static const _wBox = 34.0;
  static const _wComment = 535.0 - _wReg - _wText - _wBox * 3;

  // Photo pages: 3 photos per row, 535pt wide page
  static const _photosPerRow = 3;
  static const _photoGap = 10.0;
  static const _photoSize =
      (535.0 - _photoGap * (_photosPerRow - 1)) / _photosPerRow;

  /// The built-in PDF fonts only have basic Latin characters: curly
  /// quotes, dashes and the like from the API text are made plain.
  static String _t(String s) => s
      .replaceAll(RegExp('[\u2018\u2019\u201A\u2032]'), "'")
      .replaceAll(RegExp('[\u201C\u201D\u201E\u2033]'), '"')
      .replaceAll(RegExp('[\u2013\u2014\u2212]'), '-')
      .replaceAll('\u2026', '...')
      .replaceAll('\u00A0', ' ')
      .replaceAll('\u2022', '-')
      .replaceAll(RegExp('[^\x00-\xFF]'), '');

  static Future<Uint8List> build(CampReportData d) async {
    final doc = pw.Document(title: 'Recreational Camp Inspection');

    final base = pw.Font.helvetica();
    final bold = pw.Font.helveticaBold();
    final times = pw.Font.times();
    final timesBold = pw.Font.timesBold();
    final check = pw.Font.zapfDingbats(); // '4' = ✔

    final theme = pw.ThemeData.withFont(base: base, bold: bold);

    doc.addPage(
      pw.MultiPage(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(30, 28, 30, 28),
        build: (context) => [
          _letterhead(d.logo, times, timesBold),
          pw.SizedBox(height: 14),
          pw.Text(
            'Department of Public Health - Community Sanitation Program '
            '105 CMR 430.000: MINIMUM STANDARDS FOR RECREATIONAL CAMPS FOR '
            'CHILDREN STATE SANITARY CODE, CHAPTER IV',
            style: pw.TextStyle(font: timesBold, fontSize: 12.5),
          ),
          pw.SizedBox(height: 6),
          _titleBar(bold),
          _infoTable(d, bold),
          pw.SizedBox(height: 10),
          _legend(check),
          pw.SizedBox(height: 10),
          _itemHeader(bold),
          for (final s in d.checklist) ...[
            _sectionRow(s.section.name, bold),
            for (var i = 0; i < s.items.length; i++) ...[
              if (s.startsGroup(i))
                _subHeadingRow(s.items[i].itemGroupName, bold),
              _itemRow(s.items[i], d.answers[s.items[i].id], check),
            ],
          ],
          pw.SizedBox(height: 26),
          _signature(d.signature, bold),
        ],
      ),
    );

    // ---- Last page(s): inspection photos ----
    final photoWidgets = _photoSection(d, bold);
    if (photoWidgets.isNotEmpty) {
      doc.addPage(
        pw.MultiPage(
          theme: theme,
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.fromLTRB(30, 28, 30, 28),
          build: (context) => photoWidgets,
        ),
      );
    }
    return doc.save();
  }

  // ---------------------------------------------------------------- header

  static pw.Widget _letterhead(
      Uint8List? logo, pw.Font times, pw.Font timesBold) {
    pw.TextStyle t(double size, {bool b = false}) =>
        pw.TextStyle(font: b ? timesBold : times, fontSize: size);

    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      children: [
        pw.SizedBox(
          width: 150,
          child: pw.Column(children: [
            if (logo != null)
              pw.Image(pw.MemoryImage(logo), width: 70, height: 70)
            else
              pw.SizedBox(height: 70),
            pw.SizedBox(height: 4),
            pw.Text('Marli Casili, MPH, MS', style: t(9, b: true)),
            pw.Text('Commissioner of Public Health', style: t(9, b: true)),
          ]),
        ),
        pw.Expanded(
          child: pw.Column(children: [
            pw.Text('City of Quincy, Massachusetts', style: t(15, b: true)),
            pw.SizedBox(height: 6),
            pw.Text('THOMAS P. KOCH, MAYOR', style: t(9.5, b: true)),
            pw.SizedBox(height: 6),
            pw.Text('DEPARTMENT OF HEALTH', style: t(10.5, b: true)),
            pw.Text('440 East Squantum Street', style: t(9)),
            pw.Text('Quincy, MA 02171', style: t(9)),
          ]),
        ),
        pw.SizedBox(
          width: 120,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('Telephone:  (617) 376-1275', style: t(8.5, b: true)),
              pw.Text('Fax:  (617) 376-1271', style: t(8.5, b: true)),
            ],
          ),
        ),
      ],
    );
  }

  static pw.Widget _titleBar(pw.Font bold) => pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(vertical: 6),
        decoration: pw.BoxDecoration(
          color: _green,
          border: pw.Border.all(color: _border, width: 0.6),
        ),
        alignment: pw.Alignment.center,
        child: pw.Text(
          'RECREATIONAL CAMP FOR CHILDREN INSPECTION FORM',
          style: pw.TextStyle(font: bold, fontSize: 12),
        ),
      );

  static pw.Widget _cell(String label, String value, pw.Font bold) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 4),
        child: pw.Text(_t('$label: $value'),
            style: pw.TextStyle(font: bold, fontSize: 7.5)),
      );

  static pw.Widget _infoTable(CampReportData d, pw.Font bold) {
    const left = pw.FlexColumnWidth(65);
    const right = pw.FlexColumnWidth(35);
    final border = pw.TableBorder.all(color: _border, width: 0.6);

    pw.Widget stacked(List<pw.Widget> children) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) pw.Container(height: 0.6, color: _border),
              children[i],
            ],
          ],
        );

    return pw.Column(children: [
      pw.Table(
        border: border,
        columnWidths: const {0: left, 1: right},
        children: [
          pw.TableRow(children: [
            _cell('NAME OF CAMP', d.campName, bold),
            _cell('ADDRESS', d.address, bold),
          ]),
          pw.TableRow(children: [
            _cell('OWNER/OPERATOR', d.ownerOperator, bold),
            _cell('OFF SEASON ADDRESS', d.offSeasonAddress, bold),
          ]),
          pw.TableRow(
            verticalAlignment: pw.TableCellVerticalAlignment.middle,
            children: [
              stacked([
                _cell('CAMP DIRECTOR', d.campDirector, bold),
                _cell('PHONE #', d.phone, bold),
              ]),
              _cell('DATE/TIME OF INSPECTION', d.inspectionDate, bold),
            ],
          ),
        ],
      ),
      pw.Table(
        border: border,
        columnWidths: const {
          0: pw.FlexColumnWidth(34),
          1: pw.FlexColumnWidth(31),
          2: right,
        },
        children: [
          pw.TableRow(
            verticalAlignment: pw.TableCellVerticalAlignment.middle,
            children: [
              _cell('TYPE OF CAMP ', d.campType, bold),
              stacked([
                _cell('WATER SOURCE ', d.waterSource, bold),
                _cell('CAMPER CAPACITY ', d.camperCapacity, bold),
              ]),
              _cell('INSPECTED BY', d.inspectedBy, bold),
            ],
          ),
        ],
      ),
    ]);
  }

  static pw.Widget _legend(pw.Font check) {
    pw.Widget line(String col, String text) => pw.RichText(
          textAlign: pw.TextAlign.center,
          text: pw.TextSpan(
            style: const pw.TextStyle(fontSize: 7.5),
            children: [
              pw.TextSpan(text: '"$col" column = '),
              pw.TextSpan(text: '4', style: pw.TextStyle(font: check)),
              pw.TextSpan(text: ' marked below $text'),
            ],
          ),
        );
    return pw.Center(
      child: pw.Column(children: [
        line('No', 'indicates a violation of 430.000.'),
        line('Yes', 'indicates compliance with provision of 430.000.'),
        line('N/A',
            'indicates that the provision of 430.000 is not applicable to this camp.'),
      ]),
    );
  }

  // ---------------------------------------------------------------- items

  static const _itemWidths = {
    0: pw.FixedColumnWidth(_wReg),
    1: pw.FixedColumnWidth(_wText),
    2: pw.FixedColumnWidth(_wBox),
    3: pw.FixedColumnWidth(_wBox),
    4: pw.FixedColumnWidth(_wBox),
    5: pw.FixedColumnWidth(_wComment),
  };

  static pw.TableBorder get _tableBorder =>
      pw.TableBorder.all(color: _border, width: 0.5);

  static pw.Widget _itemHeader(pw.Font bold) {
    pw.Widget h(String t) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 4),
          child: pw.Text(t,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(font: bold, fontSize: 7.5)),
        );
    return pw.Table(
      border: _tableBorder,
      columnWidths: const {
        0: pw.FixedColumnWidth(_wReg + _wText),
        1: pw.FixedColumnWidth(_wBox),
        2: pw.FixedColumnWidth(_wBox),
        3: pw.FixedColumnWidth(_wBox),
        4: pw.FixedColumnWidth(_wComment),
      },
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: _green),
          children: [
            h('Regulation - 105 CMR 430'),
            h('Yes'),
            h('NO'),
            h('N/A'),
            h('Comments'),
          ],
        ),
      ],
    );
  }

  /// Full-width green row: "PERMITS", "CAMP POLICIES - WRITTEN" …
  static pw.Widget _sectionRow(String name, pw.Font bold) => pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(vertical: 3),
        decoration: pw.BoxDecoration(
          color: _lightGreen,
          border: pw.Border(
            left: const pw.BorderSide(color: _border, width: 0.5),
            right: const pw.BorderSide(color: _border, width: 0.5),
            bottom: const pw.BorderSide(color: _border, width: 0.5),
          ),
        ),
        alignment: pw.Alignment.center,
        child: pw.Text(_t(name.toUpperCase()),
            style: pw.TextStyle(font: bold, fontSize: 7.5)),
      );

  /// item_group_name row inside a section ("Camp Director:")
  static pw.Widget _subHeadingRow(String name, pw.Font bold) =>
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(vertical: 3),
        decoration: pw.BoxDecoration(
          border: pw.Border(
            left: const pw.BorderSide(color: _border, width: 0.5),
            right: const pw.BorderSide(color: _border, width: 0.5),
            bottom: const pw.BorderSide(color: _border, width: 0.5),
          ),
        ),
        alignment: pw.Alignment.center,
        child: pw.Text(_t(name.trim()),
            style: pw.TextStyle(font: bold, fontSize: 7.5)),
      );

  static pw.Widget _itemRow(
      CampItemModel item, CampReportAnswer? a, pw.Font check) {
    pw.Widget box(String code) => pw.Container(
          alignment: pw.Alignment.center,
          padding: const pw.EdgeInsets.symmetric(vertical: 3),
          child: a?.result == code
              ? pw.Text('4',
                  style: pw.TextStyle(font: check, fontSize: 11))
              : pw.SizedBox(),
        );
    const small = pw.TextStyle(fontSize: 7);

    return pw.Table(
      border: _tableBorder,
      columnWidths: _itemWidths,
      children: [
        pw.TableRow(
          verticalAlignment: pw.TableCellVerticalAlignment.middle,
          children: [
            pw.Padding(
              padding: const pw.EdgeInsets.all(3),
              child: pw.Text(_t(item.code),
                  textAlign: pw.TextAlign.center, style: small),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.all(3),
              child: pw.Text(_t(item.name), style: small),
            ),
            box(CampAnswerModel.yes),
            box(CampAnswerModel.no),
            box(CampAnswerModel.na),
            pw.Padding(
              padding: const pw.EdgeInsets.all(3),
              child: pw.Text(_t(a?.comment ?? ''), style: small),
            ),
          ],
        ),
      ],
    );
  }

  // ---------------------------------------------------------------- photos

  /// Title bar + for every item with photos: a heading row
  /// (".451  Current Certificate(s)… – Yes") and its photos, 3 per row.
  /// Each row is its own widget, so the pages break between rows.
  static List<pw.Widget> _photoSection(CampReportData d, pw.Font bold) {
    final out = <pw.Widget>[];

    for (final s in d.checklist) {
      for (final item in s.items) {
        final a = d.answers[item.id];
        final photos = a?.photos ?? const <Uint8List>[];
        if (photos.isEmpty) continue;

        if (out.isEmpty) {
          out.add(_photoTitleBar(bold));
          out.add(pw.SizedBox(height: 12));
        }

        final result = switch (a?.result) {
          CampAnswerModel.yes => 'Yes',
          CampAnswerModel.no => 'No',
          CampAnswerModel.na => 'N/A',
          _ => '',
        };

        // Heading row: section, item code + text, answer
        out.add(
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: pw.BoxDecoration(
              color: _lightGreen,
              border: pw.Border.all(color: _border, width: 0.5),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(_t(s.section.name.toUpperCase()),
                    style: pw.TextStyle(font: bold, fontSize: 7)),
                pw.SizedBox(height: 2),
                pw.Text(
                  _t([
                    if (item.code.isNotEmpty) item.code,
                    item.name,
                    if (result.isNotEmpty) '- $result',
                  ].join('  ')),
                  style: pw.TextStyle(font: bold, fontSize: 8),
                ),
              ],
            ),
          ),
        );
        if ((a?.comment ?? '').isNotEmpty) {
          out.add(pw.Padding(
            padding: const pw.EdgeInsets.fromLTRB(6, 4, 6, 0),
            child: pw.Text(_t('Comment: ${a!.comment}'),
                style: const pw.TextStyle(fontSize: 7.5)),
          ));
        }
        out.add(pw.SizedBox(height: 6));

        // Photos, 3 per row
        for (var i = 0; i < photos.length; i += _photosPerRow) {
          final row = photos.skip(i).take(_photosPerRow).toList();
          out.add(
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: _photoGap),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  for (var j = 0; j < row.length; j++) ...[
                    if (j > 0) pw.SizedBox(width: _photoGap),
                    _photo(row[j]),
                  ],
                ],
              ),
            ),
          );
        }
        out.add(pw.SizedBox(height: 8));
      }
    }
    return out;
  }

  static pw.Widget _photoTitleBar(pw.Font bold) => pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(vertical: 6),
        decoration: pw.BoxDecoration(
          color: _green,
          border: pw.Border.all(color: _border, width: 0.6),
        ),
        alignment: pw.Alignment.center,
        child: pw.Text(
          'INSPECTION PHOTOS',
          style: pw.TextStyle(font: bold, fontSize: 12),
        ),
      );

  /// One photo in a square box; a broken image becomes an empty box.
  static pw.Widget _photo(Uint8List bytes) {
    pw.Widget child;
    try {
      child = pw.Image(pw.MemoryImage(bytes), fit: pw.BoxFit.contain);
    } catch (_) {
      child = pw.Center(
        child: pw.Text('Image not available',
            style: const pw.TextStyle(fontSize: 7)),
      );
    }
    return pw.Container(
      width: _photoSize,
      height: _photoSize,
      padding: const pw.EdgeInsets.all(3),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey600, width: 0.5),
      ),
      alignment: pw.Alignment.center,
      child: child,
    );
  }

  // ---------------------------------------------------------------- signature

  static pw.Widget _signature(Uint8List? sign, pw.Font bold) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.SizedBox(
                width: 110,
                child: pw.Text('Signature:',
                    style: pw.TextStyle(font: bold, fontSize: 16)),
              ),
              pw.Expanded(
                child: pw.Container(
                  height: 90,
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: _border, width: 0.6),
                  ),
                  alignment: pw.Alignment.center,
                  child: sign == null
                      ? pw.SizedBox()
                      : pw.Image(pw.MemoryImage(sign),
                          height: 80, fit: pw.BoxFit.contain),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 10),
          pw.Container(height: 1.5, color: _border),
        ],
      );
}
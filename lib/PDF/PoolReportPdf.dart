import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:quincy/Inspections/Pool/Model/PoolInspectionAnswerModel.dart';
import 'package:quincy/Inspections/Pool/Model/PoolItemModel.dart';

class PoolReportAnswer {
  final String? result;
  final String comment;
  final String reading;
  final List<Uint8List> photos;

  const PoolReportAnswer({
    this.result,
    this.comment = '',
    this.reading = '',
    this.photos = const [],
  });
}

class PoolReportData {
  final String poolName;
  final String address;
  final String ownerName;
  final String poolType;
  final String inspectionDate;
  final String poolCapacity;
  final String inspector;
  final String treatmentMethod;
  final String batherLoad;
  final String lifeguards;
  final String waterSource;
  final List<PoolItemModel> checklist;
  final Map<int, PoolReportAnswer> answers;
  final Uint8List? operatorSignature;
  final String operatorName;
  final Uint8List? inspectorSignature;
  final String inspectorName;
  final String finalComment;

  const PoolReportData({
    required this.poolName,
    required this.address,
    required this.ownerName,
    required this.poolType,
    required this.inspectionDate,
    required this.poolCapacity,
    required this.inspector,
    required this.treatmentMethod,
    required this.batherLoad,
    required this.lifeguards,
    required this.waterSource,
    required this.checklist,
    required this.answers,
    required this.operatorSignature,
    required this.operatorName,
    required this.inspectorSignature,
    required this.inspectorName,
    required this.finalComment,
  });
}

/// Swimming Pool Inspection Report.
class PoolReportPdf {
  static const String _kLogoAsset = 'assets/images/newlogo.png';
  static const String _kCommissioner = 'Marli Casili, MPH, MS';
  static const String _kDepartmentAddress = '440 East Squantum Street';
  static const String _kDepartmentCity = 'Quincy, MA 02171';
  static const String _kTelephone = '(617) 376-1275';
  static const String _kFax = '(617) 376-1271';

  /// The built-in PDF fonts only support Latin characters.
  static String _s(String? value) {
    final text = (value ?? '')
        .replaceAll(RegExp(r'[–—]'), '-')
        .replaceAll(RegExp(r'[‘’]'), "'")
        .replaceAll(RegExp(r'[“”]'), '"')
        .replaceAll('≤', '<=')
        .replaceAll('≥', '>=')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return String.fromCharCodes(
      text.runes.where((r) => r <= 0xFF),
    );
  }

  static const _border = pw.BorderSide(width: 0.7, color: PdfColors.black);

  static pw.Widget _text(
    String? value, {
    double size = 8,
    bool bold = false,
    pw.TextAlign? align,
  }) =>
      pw.Text(
        _s(value),
        textAlign: align,
        style: pw.TextStyle(
          fontSize: size,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      );

  static pw.Widget _cell(
    String? value, {
    bool bold = false,
    pw.TextAlign? align,
  }) =>
      pw.Padding(
        padding: const pw.EdgeInsets.all(3),
        child: _text(value, bold: bold, align: align),
      );

  static pw.Widget _mark(String? result, pw.Font symbols) {
    if (result == null) return pw.SizedBox();
    final tick = result == PoolInspectionAnswerModel.resultYes;
    return pw.Center(
      child: pw.Padding(
        padding: const pw.EdgeInsets.all(2),
        child: pw.Text(
          tick ? '4' : '8',
          style: pw.TextStyle(font: symbols, fontSize: 10),
        ),
      ),
    );
  }

  static pw.Widget _checkbox(String label, bool checked, pw.Font symbols) =>
      pw.Row(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          _text(label, size: 10, bold: true),
          pw.SizedBox(width: 8),
          pw.Container(
            width: 12,
            height: 12,
            alignment: pw.Alignment.center,
            decoration: pw.BoxDecoration(border: pw.Border.all(width: 1)),
            child: checked
                ? pw.Text('4',
                    style: pw.TextStyle(font: symbols, fontSize: 9))
                : null,
          ),
        ],
      );

  static pw.Widget _header(pw.ImageProvider logo) => pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          // Logo + commissioner
          pw.Expanded(
            flex: 3,
            child: pw.Column(
              children: [
                pw.Image(logo, width: 68, height: 68),
                pw.SizedBox(height: 4),
                _text(_kCommissioner,
                    size: 9, bold: true, align: pw.TextAlign.center),
                _text('Commissioner of Public Health',
                    size: 9, bold: true, align: pw.TextAlign.center),
              ],
            ),
          ),

          // City and department, centred
          pw.Expanded(
            flex: 4,
            child: pw.Column(
              children: [
                _text('City of Quincy, Massachusetts',
                    size: 13, bold: true, align: pw.TextAlign.center),
                pw.SizedBox(height: 8),
                _text('THOMAS P. KOCH, MAYOR',
                    size: 10, bold: true, align: pw.TextAlign.center),
                pw.SizedBox(height: 8),
                _text('DEPARTMENT OF HEALTH',
                    size: 10, bold: true, align: pw.TextAlign.center),
                _text(_kDepartmentAddress,
                    size: 9, align: pw.TextAlign.center),
                _text(_kDepartmentCity, size: 9, align: pw.TextAlign.center),
              ],
            ),
          ),

          // Telephone and fax
          pw.Expanded(
            flex: 3,
            child: pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Column(
                mainAxisSize: pw.MainAxisSize.min,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  _text('Telephone: $_kTelephone', size: 9, bold: true),
                  _text('Fax: $_kFax', size: 9, bold: true),
                ],
              ),
            ),
          ),
        ],
      );

  static pw.Widget _title() => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.SizedBox(height: 10),
          _text('CITY OF QUINCY',
              size: 10, bold: true, align: pw.TextAlign.center),
          _text('Health Department',
              size: 10, bold: true, align: pw.TextAlign.center),
          _text(
            'STATE SANITARY CODE: CHAPTER V, MINIMUM STANDARDS FOR SWIMMING '
            'POOLS, 105CMR 435.000',
            size: 10,
            bold: true,
            align: pw.TextAlign.center,
          ),
          pw.SizedBox(height: 4),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(4),
            alignment: pw.Alignment.center,
            decoration: pw.BoxDecoration(border: pw.Border.all(width: 1)),
            child: _text('SWIMMING POOL INSPECTION REPORT', size: 9, bold: true),
          ),
        ],
      );

  static pw.Widget _poolType(String type, pw.Font symbols) {
    final t = type.toLowerCase();
    final semi = t.contains('semi');
    final special = t.contains('special');
    final public = !semi && !special && t.contains('public');
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 8),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          _text('Type of Pool:', size: 10, bold: true),
          _checkbox('Public', public, symbols),
          _checkbox('Semi-Public', semi, symbols),
          _checkbox('Special Purpose Pool', special, symbols),
        ],
      ),
    );
  }

  static pw.Widget _details(PoolReportData d) => pw.Column(
        children: [
          pw.Table(
            border: pw.TableBorder.all(width: 0.7),
            columnWidths: const {
              0: pw.FlexColumnWidth(1.2),
              1: pw.FlexColumnWidth(3),
              2: pw.FlexColumnWidth(1),
              3: pw.FlexColumnWidth(3),
            },
            children: [
              pw.TableRow(children: [
                _cell('NAME Of Pool', bold: true),
                _cell(d.poolName),
                _cell('Address', bold: true),
                _cell(d.address),
              ]),
            ],
          ),
          pw.Table(
            border: const pw.TableBorder(
              left: _border,
              right: _border,
              bottom: _border,
              verticalInside: _border,
            ),
            columnWidths: const {
              0: pw.FlexColumnWidth(1.2),
              1: pw.FlexColumnWidth(7),
            },
            children: [
              pw.TableRow(children: [
                _cell('Owner', bold: true),
                _cell(d.ownerName),
              ]),
            ],
          ),
          pw.Table(
            border: const pw.TableBorder(
              left: _border,
              right: _border,
              bottom: _border,
              verticalInside: _border,
              horizontalInside: _border,
            ),
            children: [
              pw.TableRow(children: [
                _cell('Date of Inspection', bold: true),
                _cell(d.inspectionDate),
                _cell('Pool Capacity # of Gallons', bold: true),
                _cell(d.poolCapacity),
                _cell('Inspected By', bold: true),
                _cell(d.inspector),
              ]),
              pw.TableRow(children: [
                _cell('Method of water treatment', bold: true),
                _cell(d.treatmentMethod),
                _cell('Bather Load', bold: true),
                _cell(d.batherLoad),
                _cell('# lifeguards', bold: true),
                _cell('${d.lifeguards}  Water Source: ${d.waterSource}'),
              ]),
            ],
          ),
          pw.SizedBox(height: 6),
          _text(
            'Regulation 105 CMR 435.000: The items marked below with an "X" '
            'indicate the violated provisions of 105 CMR 435.000. Items marked '
            'with a check are satisfactory.',
            size: 8,
            bold: true,
          ),
          pw.SizedBox(height: 6),
        ],
      );

  static pw.Widget _regulationCell(PoolItemModel item, PoolReportData d) {
    if (item.children.isEmpty) return _cell(item.displayName);
    return pw.Padding(
      padding: const pw.EdgeInsets.all(3),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _text(item.displayName),
          pw.SizedBox(height: 3),
          pw.Wrap(
            spacing: 10,
            runSpacing: 3,
            children: [
              for (final c in item.children)
                pw.SizedBox(
                  width: 150,
                  child: _text(
                    '${c.displayName}: ${d.answers[c.id]?.reading ?? ''}',
                    size: 7.5,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _checklist(PoolReportData d, pw.Font symbols) => pw.Table(
        border: pw.TableBorder.all(width: 0.7),
        columnWidths: const {
          0: pw.FixedColumnWidth(38),
          1: pw.FlexColumnWidth(5),
          2: pw.FixedColumnWidth(24),
          3: pw.FlexColumnWidth(2.5),
        },
        children: [
          pw.TableRow(
            repeat: true,
            children: [
              _cell(''),
              _cell('REGULATION', bold: true, align: pw.TextAlign.center),
              _cell('S / U', bold: true, align: pw.TextAlign.center),
              _cell('VIOLATIONS / COMMENTS',
                  bold: true, align: pw.TextAlign.center),
            ],
          ),
          for (final item in d.checklist)
            pw.TableRow(children: [
              _cell(item.code, align: pw.TextAlign.center),
              _regulationCell(item, d),
              _mark(d.answers[item.id]?.result, symbols),
              _cell(d.answers[item.id]?.comment),
            ]),
        ],
      );

  static List<pw.Widget> _photos(PoolReportData d) {
    final widgets = <pw.Widget>[];
    for (final item in d.checklist) {
      final photos = d.answers[item.id]?.photos ?? const <Uint8List>[];
      if (photos.isEmpty) continue;
      widgets.add(pw.SizedBox(height: 10));
      widgets.add(pw.Center(child: _text(item.displayName, bold: true)));
      widgets.add(pw.SizedBox(height: 4));
      widgets.add(pw.Wrap(
        spacing: 6,
        runSpacing: 6,
        alignment: pw.WrapAlignment.center,
        children: [
          for (final bytes in photos)
            pw.Image(
              pw.MemoryImage(bytes),
              width: 125,
              height: 95,
              fit: pw.BoxFit.cover,
            ),
        ],
      ));
    }
    return widgets;
  }

  static pw.Widget _signature(String title, Uint8List? image, String name,
          String nameLabel) =>
      pw.Expanded(
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _text(title, size: 8, bold: true),
            pw.SizedBox(height: 4),
            pw.SizedBox(
              height: 60,
              child: image == null
                  ? pw.SizedBox()
                  : pw.Image(pw.MemoryImage(image),
                      fit: pw.BoxFit.contain,
                      alignment: pw.Alignment.centerLeft),
            ),
            pw.Container(height: 0.7, color: PdfColors.black),
            pw.SizedBox(height: 3),
            _text('$nameLabel: $name', size: 8),
          ],
        ),
      );

  static Future<Uint8List> build(PoolReportData d) async {
    final symbols = pw.Font.zapfDingbats();
    final logoData = await rootBundle.load(_kLogoAsset);
    final logo = pw.MemoryImage(logoData.buffer.asUint8List());
    final doc = pw.Document();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(36),
        build: (_) => [
          _header(logo),
          _title(),
          _poolType(d.poolType, symbols),
          _details(d),
          _checklist(d, symbols),
          ..._photos(d),
          if (d.finalComment.trim().isNotEmpty) ...[
            pw.SizedBox(height: 12),
            _text('Final Comment:', size: 9, bold: true),
            pw.SizedBox(height: 3),
            _text(d.finalComment, size: 9),
          ],
          pw.SizedBox(height: 16),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _signature('OPERATOR SIGN', d.operatorSignature, d.operatorName,
                  'Operator Name'),
              pw.SizedBox(width: 24),
              _signature('QUINCY HEALTH DEPARTMENT INSPECTOR SIGN',
                  d.inspectorSignature, d.inspectorName, 'Quincy Health Inspector'),
            ],
          ),
        ],
      ),
    );

    return doc.save();
  }
}
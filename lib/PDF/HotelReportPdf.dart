import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

// =============================================================================
// Hotel inspection report (Email tab). Same layout as the City of Quincy
// Body Art Facility Inspection Form: letterhead, info table, checklist table
// (Y / X + comments) per room and section, signatures, photo pages.
// =============================================================================

class HotelReportReferral {
  final String label;
  final bool checked;
  final String text;
  const HotelReportReferral({required this.label, required this.checked, this.text = ''});
}

class HotelReportItem {
  final String? code;
  final String name;
  final bool hasYesNo;
  final String? status; // 'Y' / 'N'
  final String comment;
  final List<Uint8List> photos;

  const HotelReportItem({
    required this.name,
    required this.hasYesNo,
    this.code,
    this.status,
    this.comment = '',
    this.photos = const [],
  });
}

class HotelReportSection {
  final String name;
  final List<HotelReportItem> items;
  const HotelReportSection({required this.name, required this.items});
}

class HotelReportRoom {
  final String roomNo;
  final String label;
  final List<HotelReportSection> sections;
  const HotelReportRoom({required this.roomNo, required this.label, required this.sections});

  bool get hasAnswers => sections.any((s) => s.items.any(
      (i) => (i.status ?? '').isNotEmpty || i.comment.isNotEmpty || i.photos.isNotEmpty));
}

class HotelReportData {
  final String establishmentName;
  final String permitNumber;
  final String inspectionDate; // MM-dd-yyyy
  final String address;
  final String floors;
  final String numberOfRooms;
  final String propertyOwner;
  final String ownerAddress;
  final String phone;
  final List<HotelReportReferral> referrals;
  final List<HotelReportRoom> rooms;
  final String? violations; // 'Yes' / 'No'
  final String inspectorName;
  final Uint8List? inspectorSignature;
  final String inspectorSignDate;
  final String representativeName;
  final Uint8List? representativeSignature;
  final String representativeSignDate;

  const HotelReportData({
    required this.establishmentName,
    required this.permitNumber,
    required this.inspectionDate,
    required this.address,
    required this.floors,
    required this.numberOfRooms,
    required this.propertyOwner,
    required this.ownerAddress,
    required this.phone,
    required this.referrals,
    required this.rooms,
    required this.violations,
    required this.inspectorName,
    required this.inspectorSignature,
    required this.inspectorSignDate,
    required this.representativeName,
    required this.representativeSignature,
    required this.representativeSignDate,
  });
}

class HotelReportPdf {
  /// Letterhead text (same as the City of Quincy forms). Change here if needed.
  static const city = 'City of Quincy, Massachusetts';
  static const mayor = 'THOMAS P. KOCH, MAYOR';
  static const department = 'DEPARTMENT OF HEALTH';
  static const street = '440 East Squantum Street';
  static const cityZip = 'Quincy, MA 02171';
  static const commissioner = 'Marli Casili, MPH, MS';
  static const commissionerTitle = 'Commissioner of Public Health';
  static const telephone = 'Telephone: (617) 376-1275';
  static const fax = 'Fax: (617) 376-1271';
  static const formTitle1 = 'City of Quincy Health Department';
  static const formTitle2 = 'Hotel / Motel Inspection Form';

  /// City seal shown left of "City of Quincy" (same asset as the Mobile Food
  /// report). Must be listed in pubspec.yaml under flutter → assets.
  static const String logoAsset = 'assets/images/newlogo.png';
  static const double _logoSize = 62;

  static const violationsText =
      'One or more of the violations cited in this report is considered a '
      'condition which may endanger or materially impair the health or safety '
      'and well-being of any person(s) occupying the premises as determined by '
      '105 CMR 410.750 and/or by the authorized inspector.';
  static const certifyText =
      'This inspection report is signed and certified under the pains and '
      'penalties of perjury.';

  static final _border = pw.TableBorder.all(color: PdfColors.grey700, width: 0.6);
  static const _small = pw.TextStyle(fontSize: 8);
  static final _smallBold = pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold);
  static final _shade = PdfColor.fromHex('#E6E6E6');

  /// [logo]: optional PNG/JPG bytes for the seal; by default [logoAsset].
  static Future<Uint8List> build(HotelReportData d, {Uint8List? logo}) async {
    final doc = pw.Document(title: 'Hotel Inspection - ${d.establishmentName}');

    var logoBytes = logo;
    if (logoBytes == null) {
      try {
        final data = await rootBundle.load(logoAsset);
        logoBytes = data.buffer.asUint8List();
      } catch (_) {
        logoBytes = null; // asset missing → letterhead without logo
      }
    }
    final logoImage = logoBytes == null ? null : pw.MemoryImage(logoBytes);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(32, 28, 32, 28),
        footer: (ctx) => pw.Container(
          alignment: pw.Alignment.centerRight,
          margin: const pw.EdgeInsets.only(top: 6),
          child: pw.Text('Page ${ctx.pageNumber} of ${ctx.pagesCount}',
              style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700)),
        ),
        build: (ctx) => [
          _letterhead(logoImage),
          pw.SizedBox(height: 10),
          pw.Center(
            child: pw.Column(children: [
              pw.Text(formTitle1,
                  style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
              pw.Text(formTitle2,
                  style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
            ]),
          ),
          pw.SizedBox(height: 8),
          _infoTable(d),
          pw.SizedBox(height: 6),
          _referrals(d),
          pw.SizedBox(height: 8),
          pw.Text(
            'The items marked below with an "X" indicate violations. '
            'Items marked with a "Y" are satisfactory.',
            style: _smallBold,
          ),
          pw.SizedBox(height: 6),
          for (final room in d.rooms) ..._room(room),
          pw.SizedBox(height: 10),
          _violations(d),
          pw.SizedBox(height: 4),
          pw.Text(certifyText,
              style: pw.TextStyle(fontSize: 8, fontStyle: pw.FontStyle.italic)),
          pw.SizedBox(height: 10),
          _signatures(d),
        ],
      ),
    );

    // ---- Photos ----
    final photoRows = <pw.Widget>[];
    for (final room in d.rooms) {
      for (final s in room.sections) {
        for (final i in s.items) {
          if (i.photos.isEmpty) continue;
          photoRows.add(pw.Container(
            margin: const pw.EdgeInsets.only(bottom: 10),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  '${room.label} - ${s.name} - '
                  '${(i.code ?? '').isEmpty ? '' : '${i.code} > '}${i.name}',
                  style: _smallBold,
                ),
                pw.SizedBox(height: 4),
                pw.Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final p in i.photos)
                      pw.Container(
                        width: 160,
                        height: 120,
                        decoration: pw.BoxDecoration(
                            border: pw.Border.all(color: PdfColors.grey500, width: 0.5)),
                        child: pw.Image(pw.MemoryImage(p), fit: pw.BoxFit.cover),
                      ),
                  ],
                ),
              ],
            ),
          ));
        }
      }
    }
    if (photoRows.isNotEmpty) {
      doc.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(32, 28, 32, 28),
        build: (ctx) => [
          pw.Text('Photos',
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          ...photoRows,
        ],
      ));
    }

    return doc.save();
  }

  // ---------------- Parts ----------------

  /// Same letterhead as the Mobile Food report: seal on the left, heading
  /// centred (an equal-width spacer on the right keeps it centred), then
  /// commissioner on the left and telephone / fax on the right.
  static pw.Widget _letterhead(pw.ImageProvider? logo) {
    final times = pw.Font.timesBold();
    final timesRegular = pw.Font.times();

    final heading = pw.Column(children: [
      pw.Text(city, style: pw.TextStyle(font: times, fontSize: 15)),
      pw.SizedBox(height: 6),
      pw.Text(mayor, style: pw.TextStyle(font: times, fontSize: 10)),
      pw.SizedBox(height: 6),
      pw.Text(department, style: pw.TextStyle(font: times, fontSize: 10)),
      pw.Text(street, style: pw.TextStyle(font: timesRegular, fontSize: 9)),
      pw.Text(cityZip, style: pw.TextStyle(font: timesRegular, fontSize: 9)),
    ]);

    return pw.Column(children: [
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.SizedBox(
            width: _logoSize,
            height: _logoSize,
            child: logo == null ? null : pw.Image(logo, fit: pw.BoxFit.contain),
          ),
          pw.Expanded(child: heading),
          pw.SizedBox(width: _logoSize),
        ],
      ),
      pw.SizedBox(height: 4),
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(commissioner, style: pw.TextStyle(font: times, fontSize: 9)),
              pw.Text(commissionerTitle, style: pw.TextStyle(font: times, fontSize: 9)),
            ],
          ),
          pw.Text('$telephone   $fax', style: pw.TextStyle(font: times, fontSize: 9)),
        ],
      ),
    ]);
  }

  static pw.Widget _cell(String label, String value, {int flex = 1}) => pw.Expanded(
        flex: flex,
        child: pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
          decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey700, width: 0.6)),
          child: pw.RichText(
            text: pw.TextSpan(children: [
              pw.TextSpan(text: '$label ', style: _smallBold),
              pw.TextSpan(text: value, style: _small),
            ]),
          ),
        ),
      );

  static pw.Widget _infoTable(HotelReportData d) => pw.Column(children: [
        pw.Row(children: [
          _cell('Name of Establishment:', d.establishmentName, flex: 3),
          _cell('Permit Number:', d.permitNumber, flex: 2),
          _cell('Date of Inspection:', d.inspectionDate, flex: 2),
        ]),
        pw.Row(children: [_cell('Address:', d.address)]),
        pw.Row(children: [
          _cell('Number of Floors:', d.floors),
          _cell('Number of Rooms:', d.numberOfRooms),
          _cell('Property Owner:', d.propertyOwner, flex: 2),
        ]),
        pw.Row(children: [
          _cell('Owner Address:', d.ownerAddress, flex: 2),
          _cell('Phone Number:', d.phone),
        ]),
      ]);

  static pw.Widget _box(bool checked) => pw.Container(
        width: 9,
        height: 9,
        alignment: pw.Alignment.center,
        decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.8)),
        child: checked
            ? pw.Text('X', style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold))
            : null,
      );

  static pw.Widget _referrals(HotelReportData d) => pw.Container(
        padding: const pw.EdgeInsets.all(4),
        decoration:
            pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey700, width: 0.6)),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('INSPECTION REFERRALS (check those which apply, if any):',
                style: _smallBold),
            pw.SizedBox(height: 4),
            pw.Wrap(
              spacing: 14,
              runSpacing: 4,
              children: [
                for (final r in d.referrals)
                  pw.Row(mainAxisSize: pw.MainAxisSize.min, children: [
                    _box(r.checked),
                    pw.SizedBox(width: 4),
                    pw.Text(
                      r.text.isEmpty || r.text.toUpperCase() == r.label
                          ? r.label
                          : '${r.label}: ${r.text}',
                      style: _small,
                    ),
                  ]),
              ],
            ),
          ],
        ),
      );

  static List<pw.Widget> _room(HotelReportRoom room) {
    final widgets = <pw.Widget>[
      // Full-width teal bar: "ROOM NO: 101"
      pw.Row(children: [
        pw.Expanded(
          child: pw.Container(
            margin: const pw.EdgeInsets.only(top: 8, bottom: 3),
            padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            color: PdfColor.fromHex('#0097B2'),
            child: pw.Text(
              room.roomNo.isEmpty ? room.label.toUpperCase() : 'ROOM NO: ${room.roomNo}',
              style: pw.TextStyle(
                  fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
            ),
          ),
        ),
      ]),
    ];
    for (final s in room.sections) {
      widgets.add(pw.Table(
        border: _border,
        columnWidths: const {
          0: pw.FixedColumnWidth(42),
          1: pw.FlexColumnWidth(5),
          2: pw.FixedColumnWidth(32),
          3: pw.FlexColumnWidth(3),
        },
        children: [
          pw.TableRow(
            decoration: pw.BoxDecoration(color: _shade),
            children: [
              _th('#'),
              _th(s.name.toUpperCase(), left: true),
              _th('X / Y'),
              _th('VIOLATIONS / COMMENTS'),
            ],
          ),
          for (var i = 0; i < s.items.length; i++)
            pw.TableRow(children: [
              _td((s.items[i].code ?? '').isEmpty ? '${i + 1}' : s.items[i].code!,
                  center: true),
              _td(s.items[i].name),
              _td(
                !s.items[i].hasYesNo
                    ? ''
                    : (s.items[i].status == 'N'
                        ? 'X'
                        : (s.items[i].status == 'Y' ? 'Y' : '')),
                center: true,
                bold: true,
              ),
              _td(s.items[i].comment),
            ]),
        ],
      ));
      widgets.add(pw.SizedBox(height: 4));
    }
    return widgets;
  }

  static pw.Widget _th(String t, {bool left = false}) => pw.Padding(
        padding: const pw.EdgeInsets.all(3),
        child: pw.Text(t,
            style: _smallBold, textAlign: left ? pw.TextAlign.left : pw.TextAlign.center),
      );

  static pw.Widget _td(String t, {bool center = false, bool bold = false}) => pw.Padding(
        padding: const pw.EdgeInsets.all(3),
        child: pw.Text(t,
            style: bold ? _smallBold : _small,
            textAlign: center ? pw.TextAlign.center : pw.TextAlign.left),
      );

  static pw.Widget _violations(HotelReportData d) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(violationsText, style: _small),
          pw.SizedBox(height: 4),
          pw.Row(children: [
            _box(d.violations == 'Yes'),
            pw.SizedBox(width: 4),
            pw.Text('Yes', style: _smallBold),
            pw.SizedBox(width: 16),
            _box(d.violations == 'No'),
            pw.SizedBox(width: 4),
            pw.Text('No', style: _smallBold),
          ]),
        ],
      );

  static pw.Widget _signBlock(
          String title, Uint8List? sign, String name, String date) =>
      pw.Expanded(
        child: pw.Container(
          padding: const pw.EdgeInsets.all(6),
          decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey700, width: 0.6)),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(title, style: _smallBold),
              pw.SizedBox(height: 4),
              pw.Container(
                height: 60,
                alignment: pw.Alignment.centerLeft,
                child: sign == null
                    ? null
                    : pw.Image(pw.MemoryImage(sign), height: 56, fit: pw.BoxFit.contain),
              ),
              pw.Divider(thickness: 0.5),
              pw.Text('Name: $name', style: _small),
              pw.SizedBox(height: 2),
              pw.Text('Date: $date', style: _small),
            ],
          ),
        ),
      );

  static pw.Widget _signatures(HotelReportData d) => pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _signBlock('INSPECTOR SIGNATURE:', d.inspectorSignature, d.inspectorName,
              d.inspectorSignDate),
          pw.SizedBox(width: 12),
          _signBlock('REPRESENTATIVE SIGNATURE:', d.representativeSignature,
              d.representativeName, d.representativeSignDate),
        ],
      );
}
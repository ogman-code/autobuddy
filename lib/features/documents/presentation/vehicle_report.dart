import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/database/app_database.dart';
import '../../../core/format/formatters.dart';
import '../../../l10n/app_localizations.dart';
import '../../expenses/domain/expense_stats.dart';
import '../../expenses/presentation/expense_labels.dart';
import '../../garage/data/vehicle_repository.dart';
import '../../garage/presentation/garage_screens.dart'
    show fuelLabel, kwToPs, sourceLabel;
import '../../maintenance/domain/maintenance_schedule.dart';
import '../../maintenance/presentation/maintenance_labels.dart';
import '../../mileage/domain/odometer_calculator.dart';
import 'document_labels.dart';
import '../data/document_repository.dart';

/// Was in die Verkaufsmappe kommt. Kennzeichen, FIN, Beträge und freie Notizen
/// nur auf Wunsch.
class ReportOptions {
  const ReportOptions({
    this.photo = true,
    this.ids = false,
    this.costs = false,
    this.notes = false,
  });
  final bool photo;
  final bool ids;
  final bool costs;
  final bool notes;

  ReportOptions copyWith({bool? photo, bool? ids, bool? costs, bool? notes}) =>
      ReportOptions(
        photo: photo ?? this.photo,
        ids: ids ?? this.ids,
        costs: costs ?? this.costs,
        notes: notes ?? this.notes,
      );
}

/// Dokument mit Inhalt. [image] fehlt bei PDF-Dateien, die danach als eigene
/// Seiten folgen.
typedef ReportAttachment = ({Document document, Uint8List? image});

/// Letzte Ablesung je Monat, älteste zuerst. Wer jede Tankfüllung erfasst,
/// füllt sonst Seiten mit Zahlen.
List<MileageRecord> monthlyReadings(List<MileageRecord> readings) {
  final byMonth = <(int, int), MileageRecord>{};
  for (final r in [
    ...readings,
  ]..sort((a, b) => a.recordedAt.compareTo(b.recordedAt))) {
    final at = r.recordedAt.toLocal();
    byMonth[(at.year, at.month)] = r;
  }
  return byMonth.values.toList();
}

class VehicleReport {
  const VehicleReport({
    required this.l,
    required this.fmt,
    required this.fonts,
    required this.now,
    required this.options,
    required this.vehicle,
    this.photo,
    this.odometer,
    this.inspectionDue,
    this.readings = const [],
    this.records = const [],
    this.expenses = const [],
    this.attachments = const [],
  });

  final AppLocalizations l;
  final Formatters fmt;
  final ({ByteData regular, ByteData bold}) fonts;
  final DateTime now;
  final ReportOptions options;
  final Vehicle vehicle;
  final Uint8List? photo;
  final OdometerEstimate? odometer;
  final DateTime? inspectionDue;
  final List<MileageRecord> readings;
  final List<MaintenanceRecord> records;
  final List<Expense> expenses;
  final List<ReportAttachment> attachments;

  static const _ink = PdfColor.fromInt(0xFF101828);
  static const _muted = PdfColor.fromInt(0xFF5B6474);
  static const _accent = PdfColor.fromInt(0xFF1769E0);
  static const _line = PdfColor.fromInt(0xFFDDE2EA);

  Future<Uint8List> build() {
    final doc = pw.Document(
      title: '${vehicle.displayName} · ${l.report}',
      creator: 'AutoBuddy',
      theme:
          pw.ThemeData.withFont(
            base: pw.Font.ttf(fonts.regular),
            bold: pw.Font.ttf(fonts.bold),
          ).copyWith(
            defaultTextStyle: pw.TextStyle(
              font: pw.Font.ttf(fonts.regular),
              fontBold: pw.Font.ttf(fonts.bold),
              fontSize: 10.5,
              color: _ink,
            ),
          ),
    );
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(48),
        maxPages: 200,
        footer: (c) => pw.Padding(
          padding: const pw.EdgeInsets.only(top: 12),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Text(
                  l.reportDisclaimer(fmt.date(now)),
                  style: const pw.TextStyle(fontSize: 8, color: _muted),
                ),
              ),
              pw.SizedBox(width: 24),
              pw.Text(
                '${c.pageNumber}',
                style: const pw.TextStyle(fontSize: 8, color: _muted),
              ),
            ],
          ),
        ),
        build: (_) => [
          ..._head(),
          ..._facts(),
          ..._mileage(),
          ..._maintenance(),
          if (options.costs) ..._workshop(),
          ..._index(),
        ],
      ),
    );
    for (final a in attachments) {
      if (a.image case final bytes?) doc.addPage(_image(a.document, bytes));
    }
    return doc.save();
  }

  List<pw.Widget> _head() => [
    pw.Text(
      vehicle.displayName,
      style: pw.TextStyle(fontSize: 28, fontWeight: pw.FontWeight.bold),
    ),
    pw.SizedBox(height: 2),
    pw.Text(
      [
        fuelLabel(l, vehicle.fuel),
        if (vehicle.modelYear != null) '${vehicle.modelYear}',
        if (odometer case final o?) fmt.odometer(o.estimatedM),
      ].join(' · '),
      style: const pw.TextStyle(fontSize: 13, color: _muted),
    ),
    if (options.photo && photo != null) ...[
      pw.SizedBox(height: 16),
      pw.ClipRRect(
        horizontalRadius: 12,
        verticalRadius: 12,
        child: pw.Image(
          pw.MemoryImage(photo!),
          width: PdfPageFormat.a4.width - 96,
          height: 220,
          fit: pw.BoxFit.cover,
        ),
      ),
    ],
  ];

  List<pw.Widget> _facts() {
    final rows = [
      if (odometer case final o?)
        (
          l.odometer,
          '${fmt.odometer(o.estimatedM)} '
              '(${o.isEstimated ? l.odometerEstimated : l.odometerConfirmed})',
        ),
      if (vehicle.firstRegistration case final d?)
        (l.firstRegistration, fmt.date(d)),
      if (vehicle.engine case final e?) (l.engine, e),
      if (vehicle.powerKw case final kw?)
        (l.power, '$kw kW (${kwToPs(kw)} PS)'),
      if (vehicle.color case final c?) (l.vehicleColor, c),
      if (inspectionDue case final d?) (l.nextTuv, fmt.monthYear(d)),
      if (options.ids) ...[
        if (vehicle.plate case final p?) (l.plate, p),
        if (vehicle.vin case final v?) (l.vin, v),
      ],
    ];
    if (rows.isEmpty) return const [];
    return [
      _section(l.sectionBasics),
      for (final (label, value) in rows)
        _row([(2, _text(label, muted: true)), (3, _text(value))]),
    ];
  }

  List<pw.Widget> _mileage() {
    final list = monthlyReadings(readings);
    if (list.isEmpty) return const [];
    return [
      _section(l.reportMileage),
      for (final r in list)
        _row([
          (2, _text(fmt.date(r.recordedAt), muted: true)),
          (2, _text(fmt.odometer(r.readingM))),
          (
            2,
            _text(
              sourceLabel(l, MileageSource.parse(r.source)),
              muted: true,
              end: true,
            ),
          ),
        ]),
    ];
  }

  List<pw.Widget> _maintenance() {
    if (records.isEmpty) return const [];
    return [
      _section(l.serviceHistory),
      for (final r in records)
        _row([
          (2, _text(fmt.date(r.doneAt), muted: true)),
          (
            4,
            _noted(
              r.title ?? maintenanceLabel(l, MaintenanceType.parse(r.type)),
              r.note,
            ),
          ),
          (
            2,
            _text(
              r.odometerM == null ? '' : fmt.odometer(r.odometerM!),
              end: true,
            ),
          ),
        ]),
    ];
  }

  List<pw.Widget> _workshop() {
    final list = [
      for (final e in expenses)
        if (ExpenseCategory.parse(e.category).group == ExpenseGroup.workshop) e,
    ];
    if (list.isEmpty) return const [];
    return [
      _section(l.groupWorkshop),
      for (final e in list)
        _row([
          (2, _text(fmt.date(e.occurredAt), muted: true)),
          (
            4,
            _noted(expenseLabel(l, ExpenseCategory.parse(e.category)), e.note),
          ),
          (2, _text(fmt.money(e.amountMinor, code: e.currency), end: true)),
        ]),
    ];
  }

  List<pw.Widget> _index() {
    if (attachments.isEmpty) return const [];
    return [
      _section(l.reportAttachments),
      for (final a in attachments)
        _row([
          (
            2,
            _text(
              a.document.issuedAt == null ? '' : fmt.date(a.document.issuedAt!),
              muted: true,
            ),
          ),
          (4, _text(a.document.title)),
          (2, _text(documentLabel(l, a.document.kind), muted: true, end: true)),
        ]),
    ];
  }

  pw.Page _image(Document document, Uint8List bytes) => pw.Page(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(32),
    build: (_) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        _text(document.title, muted: true),
        pw.SizedBox(height: 10),
        pw.Expanded(
          child: pw.Center(
            child: pw.Image(pw.MemoryImage(bytes), fit: pw.BoxFit.contain),
          ),
        ),
      ],
    ),
  );

  pw.Widget _section(String title) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 24, bottom: 6),
    child: pw.Text(
      title,
      style: pw.TextStyle(
        fontSize: 15,
        fontWeight: pw.FontWeight.bold,
        color: _accent,
      ),
    ),
  );

  pw.Widget _row(List<(int, pw.Widget)> cells) => pw.Container(
    padding: const pw.EdgeInsets.symmetric(vertical: 5),
    decoration: const pw.BoxDecoration(
      border: pw.Border(bottom: pw.BorderSide(color: _line, width: .6)),
    ),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        for (final (i, (flex, cell)) in cells.indexed) ...[
          if (i > 0) pw.SizedBox(width: 12),
          pw.Expanded(flex: flex, child: cell),
        ],
      ],
    ),
  );

  pw.Widget _text(String text, {bool muted = false, bool end = false}) =>
      pw.Text(
        text,
        textAlign: end ? pw.TextAlign.right : pw.TextAlign.left,
        style: muted ? const pw.TextStyle(color: _muted) : null,
      );

  pw.Widget _noted(String text, String? note) => options.notes && note != null
      ? pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [_text(text), _text(note, muted: true)],
        )
      : _text(text);
}

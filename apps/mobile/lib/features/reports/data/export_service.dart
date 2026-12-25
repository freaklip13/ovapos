import 'dart:io';

import 'package:excel/excel.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'report_service.dart';

class ExportContext {
  const ExportContext({
    required this.namaToko,
    required this.dicetakOleh,
    required this.dicetakAt,
    this.logoPath,
    this.alamat = '',
    this.telepon = '',
    this.email,
    this.npwp,
    this.filterInfo,
  });

  final String namaToko;
  final String? logoPath;
  final String alamat;
  final String telepon;
  final String? email;
  final String? npwp;
  final String dicetakOleh;
  final DateTime dicetakAt;
  final String? filterInfo;
}

class ExportSheet {
  const ExportSheet({required this.title, required this.headers, this.rows = const []});

  final String title;
  final List<String> headers;
  final List<List<Object?>> rows;
}

class ExportSection {
  const ExportSection({required this.title, required this.headers, this.rows = const []});

  final String title;
  final List<String> headers;
  final List<List<Object?>> rows;
}

class ExportService {
  ExportService({Future<Directory> Function()? outputDirectory})
      : _outputDirectory = outputDirectory ?? getTemporaryDirectory;

  final Future<Directory> Function() _outputDirectory;

  String _date(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)}/${dt.year}';
  }

  String _dateTime(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${_date(dt)} ${two(dt.hour)}:${two(dt.minute)}';
  }

  String _fileName(String ext, DateTime from, DateTime to) {
    String compact(DateTime dt) =>
        '${dt.year}${dt.month.toString().padLeft(2, '0')}${dt.day.toString().padLeft(2, '0')}';
    return 'laporan-penjualan-${compact(from)}-${compact(to)}.$ext';
  }

  Future<File> exportSalesXlsx(SalesReport report, ExportContext ctx) async {
    final excel = Excel.createExcel();
    final ringkasan = excel['Ringkasan'];

    ringkasan.appendRow([TextCellValue(ctx.namaToko)]);
    if (ctx.alamat.isNotEmpty) {
      ringkasan.appendRow([TextCellValue(ctx.alamat)]);
    }
    if (ctx.telepon.isNotEmpty) {
      ringkasan.appendRow([TextCellValue('Telp ${ctx.telepon}')]);
    }
    ringkasan.appendRow([]);
    ringkasan.appendRow([TextCellValue('LAPORAN PENJUALAN')]);
    ringkasan.appendRow([TextCellValue('Periode: ${_date(report.from)} - ${_date(report.to)}')]);
    if (ctx.filterInfo != null && ctx.filterInfo!.isNotEmpty) {
      ringkasan.appendRow([TextCellValue('Filter: ${ctx.filterInfo}')]);
    }
    ringkasan.appendRow([
      TextCellValue('Dicetak oleh: ${ctx.dicetakOleh} - ${_dateTime(ctx.dicetakAt)}'),
    ]);
    ringkasan.appendRow([]);
    ringkasan.appendRow([TextCellValue('Metrik'), TextCellValue('Nilai')]);
    ringkasan.appendRow([TextCellValue('Omzet'), IntCellValue(report.omzetTotal)]);
    ringkasan.appendRow([TextCellValue('Total Diterima'), IntCellValue(report.totalDiterima)]);
    ringkasan.appendRow([TextCellValue('Transaksi'), IntCellValue(report.transaksiCount)]);
    ringkasan.appendRow([TextCellValue('Item Terjual'), IntCellValue(report.itemTerjual)]);
    ringkasan.appendRow([TextCellValue('Diskon'), IntCellValue(report.diskonTotal)]);
    ringkasan.appendRow([TextCellValue('Pajak'), IntCellValue(report.pajakTotal)]);
    ringkasan.appendRow([TextCellValue('Refund'), IntCellValue(report.refundTotal)]);
    ringkasan.appendRow([TextCellValue('Void'), IntCellValue(report.voidCount)]);

    final detail = excel['Detail Harian'];
    detail.appendRow([
      TextCellValue('Periode'),
      TextCellValue('Transaksi'),
      TextCellValue('Omzet'),
      TextCellValue('Total Diterima'),
      TextCellValue('Diskon'),
      TextCellValue('Pajak'),
      TextCellValue('Refund'),
      TextCellValue('Void'),
    ]);
    for (final row in report.rows) {
      detail.appendRow([
        TextCellValue(_date(row.periode)),
        IntCellValue(row.transaksiCount),
        IntCellValue(row.omzet),
        IntCellValue(row.totalDiterima),
        IntCellValue(row.diskon),
        IntCellValue(row.pajak),
        IntCellValue(row.refund),
        IntCellValue(row.voidCount),
      ]);
    }

    excel.delete('Sheet1');
    final bytes = excel.encode();
    if (bytes == null) {
      throw StateError('Gagal membuat file XLSX.');
    }

    final dir = await _outputDirectory();
    final file = File(p.join(dir.path, _fileName('xlsx', report.from, report.to)));
    await file.writeAsBytes(bytes);
    return file;
  }

  Future<File> exportSalesPdf(SalesReport report, ExportContext ctx) async {
    final doc = pw.Document();

    pw.MemoryImage? logo;
    if (ctx.logoPath != null) {
      final logoFile = File(ctx.logoPath!);
      if (await logoFile.exists()) {
        logo = pw.MemoryImage(await logoFile.readAsBytes());
      }
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                if (logo != null) ...[
                  pw.Image(logo, width: 40, height: 40),
                  pw.SizedBox(width: 8),
                ],
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(ctx.namaToko, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14)),
                      if (ctx.alamat.isNotEmpty) pw.Text(ctx.alamat, style: const pw.TextStyle(fontSize: 9)),
                      if (ctx.telepon.isNotEmpty) pw.Text('Telp ${ctx.telepon}', style: const pw.TextStyle(fontSize: 9)),
                    ],
                  ),
                ),
                pw.Text(_dateTime(ctx.dicetakAt), style: const pw.TextStyle(fontSize: 9)),
              ],
            ),
            pw.SizedBox(height: 6),
            pw.Container(height: 1, color: PdfColors.grey400),
          ],
        ),
        footer: (context) => pw.Column(
          children: [
            pw.Container(height: 1, color: PdfColors.grey400),
            pw.SizedBox(height: 4),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('Dicetak oleh ${ctx.dicetakOleh}', style: const pw.TextStyle(fontSize: 8)),
                pw.Text(
                  'Halaman ${context.pageNumber} / ${context.pagesCount}',
                  style: const pw.TextStyle(fontSize: 8),
                ),
              ],
            ),
          ],
        ),
        build: (context) => [
          pw.SizedBox(height: 8),
          pw.Center(
            child: pw.Text(
              'LAPORAN PENJUALAN',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 16),
            ),
          ),
          pw.Center(
            child: pw.Text(
              '${_date(report.from)} - ${_date(report.to)}',
              style: pw.TextStyle(fontStyle: pw.FontStyle.italic, fontSize: 10),
            ),
          ),
          if (ctx.filterInfo != null && ctx.filterInfo!.isNotEmpty)
            pw.Center(child: pw.Text(ctx.filterInfo!, style: const pw.TextStyle(fontSize: 9))),
          pw.SizedBox(height: 12),
          pw.Text('Ringkasan', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
          pw.SizedBox(height: 4),
          pw.TableHelper.fromTextArray(
            headers: const ['Metrik', 'Nilai'],
            data: [
              ['Omzet', report.omzetTotal.toString()],
              ['Total Diterima', report.totalDiterima.toString()],
              ['Transaksi', report.transaksiCount.toString()],
              ['Item Terjual', report.itemTerjual.toString()],
              ['Diskon', report.diskonTotal.toString()],
              ['Pajak', report.pajakTotal.toString()],
              ['Refund', report.refundTotal.toString()],
              ['Void', report.voidCount.toString()],
            ],
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
            cellStyle: const pw.TextStyle(fontSize: 9),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
            cellHeight: 18,
          ),
          pw.SizedBox(height: 16),
          pw.Text('Detail', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
          pw.SizedBox(height: 4),
          pw.TableHelper.fromTextArray(
            headers: const [
              'Periode',
              'Transaksi',
              'Omzet',
              'Total',
              'Diskon',
              'Pajak',
              'Refund',
              'Void',
            ],
            data: [
              for (final row in report.rows)
                [
                  _date(row.periode),
                  row.transaksiCount.toString(),
                  row.omzet.toString(),
                  row.totalDiterima.toString(),
                  row.diskon.toString(),
                  row.pajak.toString(),
                  row.refund.toString(),
                  row.voidCount.toString(),
                ],
            ],
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8),
            cellStyle: const pw.TextStyle(fontSize: 8),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
            cellHeight: 16,
            oddRowDecoration: const pw.BoxDecoration(color: PdfColors.grey100),
          ),
          pw.SizedBox(height: 24),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Text('Mengetahui,', style: const pw.TextStyle(fontSize: 9)),
                pw.Text('Manager', style: const pw.TextStyle(fontSize: 9)),
                pw.SizedBox(height: 36),
                pw.Container(width: 150, height: 1, color: PdfColors.black),
                pw.SizedBox(height: 2),
                pw.Text('(____________________)', style: const pw.TextStyle(fontSize: 9)),
              ],
            ),
          ),
        ],
      ),
    );

    final bytes = await doc.save();
    final dir = await _outputDirectory();
    final file = File(p.join(dir.path, _fileName('pdf', report.from, report.to)));
    await file.writeAsBytes(bytes);
    return file;
  }

  Future<File> exportDashboardXlsx(
    DashboardToday data,
    List<DailyStat> stats,
    ExportContext ctx,
  ) async {
    final excel = Excel.createExcel();
    final sheet = excel['Ringkasan'];
    sheet.appendRow([TextCellValue(ctx.namaToko)]);
    sheet.appendRow([TextCellValue('DASHBOARD - ${_date(ctx.dicetakAt)}')]);
    sheet.appendRow([TextCellValue('Dicetak oleh: ${ctx.dicetakOleh}')]);
    sheet.appendRow([]);
    sheet.appendRow([TextCellValue('Metrik'), TextCellValue('Nilai')]);
    sheet.appendRow([TextCellValue('Omzet'), IntCellValue(data.omzet)]);
    sheet.appendRow([TextCellValue('Total Diterima'), IntCellValue(data.totalDiterima)]);
    sheet.appendRow([TextCellValue('Transaksi'), IntCellValue(data.transaksiCount)]);
    sheet.appendRow([TextCellValue('Item Terjual'), IntCellValue(data.itemTerjual)]);
    sheet.appendRow([TextCellValue('Laba Kotor'), IntCellValue(data.labaKotor)]);
    sheet.appendRow([TextCellValue('Void'), IntCellValue(data.voidCount)]);
    sheet.appendRow([TextCellValue('Refund'), IntCellValue(data.refundCount)]);

    final detail = excel['Harian'];
    detail.appendRow([TextCellValue('Tanggal'), TextCellValue('Omzet'), TextCellValue('Transaksi')]);
    for (final stat in stats) {
      detail.appendRow([
        TextCellValue(_date(stat.date)),
        IntCellValue(stat.omzet),
        IntCellValue(stat.transaksiCount),
      ]);
    }

    excel.delete('Sheet1');
    final bytes = excel.encode();
    if (bytes == null) {
      throw StateError('Gagal membuat file XLSX.');
    }
    final dir = await _outputDirectory();
    final file = File(p.join(dir.path, 'dashboard-${ctx.dicetakAt.millisecondsSinceEpoch}.xlsx'));
    await file.writeAsBytes(bytes);
    return file;
  }

  String _fileStamp(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${dt.year}${two(dt.month)}${two(dt.day)}-${two(dt.hour)}${two(dt.minute)}';
  }

  CellValue _cell(Object? value) {
    if (value is int) return IntCellValue(value);
    if (value is double) return DoubleCellValue(value);
    if (value is bool) return TextCellValue(value ? 'ya' : 'tidak');
    return TextCellValue('${value ?? ''}');
  }

  Future<File> _write(String fileName, List<int> bytes) async {
    final dir = await _outputDirectory();
    final file = File(p.join(dir.path, fileName));
    await file.writeAsBytes(bytes);
    return file;
  }

  Future<File> _exportWorkbook({
    required String fileName,
    required String reportTitle,
    required List<ExportSheet> sheets,
    required ExportContext ctx,
  }) async {
    final excel = Excel.createExcel();
    for (var index = 0; index < sheets.length; index++) {
      final data = sheets[index];
      final sheet = excel[data.title];
      if (index == 0) {
        sheet.appendRow([TextCellValue(ctx.namaToko)]);
        if (ctx.alamat.isNotEmpty) sheet.appendRow([TextCellValue(ctx.alamat)]);
        if (ctx.telepon.isNotEmpty) sheet.appendRow([TextCellValue('Telp ${ctx.telepon}')]);
        sheet.appendRow([]);
        sheet.appendRow([TextCellValue(reportTitle)]);
        if (ctx.filterInfo != null && ctx.filterInfo!.isNotEmpty) {
          sheet.appendRow([TextCellValue('Filter: ${ctx.filterInfo}')]);
        }
        sheet.appendRow([TextCellValue('Dicetak oleh: ${ctx.dicetakOleh} - ${_dateTime(ctx.dicetakAt)}')]);
        sheet.appendRow([]);
      }
      sheet.appendRow([TextCellValue(data.title)]);
      sheet.appendRow(data.headers.map((h) => TextCellValue(h)).toList());
      for (final row in data.rows) {
        sheet.appendRow(row.map(_cell).toList());
      }
      sheet.appendRow([]);
    }
    excel.delete('Sheet1');
    final bytes = excel.encode();
    if (bytes == null) {
      throw StateError('Gagal membuat file XLSX.');
    }
    return _write(fileName, bytes);
  }

  Future<pw.MemoryImage?> _logo(ExportContext ctx) async {
    if (ctx.logoPath == null) return null;
    final file = File(ctx.logoPath!);
    if (!await file.exists()) return null;
    return pw.MemoryImage(await file.readAsBytes());
  }

  pw.Widget _pdfHeader(ExportContext ctx, pw.MemoryImage? logo) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            if (logo != null) ...[pw.Image(logo, width: 40, height: 40), pw.SizedBox(width: 8)],
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(ctx.namaToko, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14)),
                  if (ctx.alamat.isNotEmpty) pw.Text(ctx.alamat, style: const pw.TextStyle(fontSize: 9)),
                  if (ctx.telepon.isNotEmpty) pw.Text('Telp ${ctx.telepon}', style: const pw.TextStyle(fontSize: 9)),
                ],
              ),
            ),
            pw.Text(_dateTime(ctx.dicetakAt), style: const pw.TextStyle(fontSize: 9)),
          ],
        ),
        pw.SizedBox(height: 6),
        pw.Container(height: 1, color: PdfColors.grey400),
      ],
    );
  }

  pw.Widget _pdfFooter(ExportContext ctx, int page, int total) {
    return pw.Column(
      children: [
        pw.Container(height: 1, color: PdfColors.grey400),
        pw.SizedBox(height: 4),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('Dicetak oleh ${ctx.dicetakOleh}', style: const pw.TextStyle(fontSize: 8)),
            pw.Text('Halaman $page / $total', style: const pw.TextStyle(fontSize: 8)),
          ],
        ),
      ],
    );
  }

  Future<File> _exportDocument({
    required String fileName,
    required String reportTitle,
    required List<ExportSection> sections,
    required ExportContext ctx,
  }) async {
    final doc = pw.Document();
    final logo = await _logo(ctx);
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => _pdfHeader(ctx, logo),
        footer: (context) => _pdfFooter(ctx, context.pageNumber, context.pagesCount),
        build: (context) => [
          pw.SizedBox(height: 8),
          pw.Center(
            child: pw.Text(
              reportTitle,
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 16),
            ),
          ),
          if (ctx.filterInfo != null && ctx.filterInfo!.isNotEmpty)
            pw.Center(child: pw.Text(ctx.filterInfo!, style: const pw.TextStyle(fontSize: 9))),
          pw.SizedBox(height: 12),
          for (final section in sections) ...[
            pw.Text(section.title, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
            pw.SizedBox(height: 4),
            pw.TableHelper.fromTextArray(
              headers: section.headers,
              data: [
                for (final row in section.rows) [for (final cell in row) '${cell ?? ''}'],
              ],
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8),
              cellStyle: const pw.TextStyle(fontSize: 8),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
              cellHeight: 16,
              oddRowDecoration: const pw.BoxDecoration(color: PdfColors.grey100),
            ),
            pw.SizedBox(height: 16),
          ],
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Column(
              children: [
                pw.Text('Mengetahui,', style: const pw.TextStyle(fontSize: 9)),
                pw.Text('Manager', style: const pw.TextStyle(fontSize: 9)),
                pw.SizedBox(height: 30),
                pw.Container(width: 140, height: 1, color: PdfColors.black),
                pw.Text('(____________________)', style: const pw.TextStyle(fontSize: 9)),
              ],
            ),
          ),
        ],
      ),
    );
    return _write(fileName, await doc.save());
  }

  Future<File> exportProfitXlsx(ProfitReport report, ExportContext ctx) {
    return _exportWorkbook(
      fileName: 'laporan-laba-${_fileStamp(ctx.dicetakAt)}.xlsx',
      reportTitle: 'LAPORAN LABA KOTOR',
      ctx: ctx,
      sheets: [
        ExportSheet(
          title: 'Ringkasan',
          headers: const ['Metrik', 'Nilai'],
          rows: [
            ['Omzet', report.omzet],
            ['HPP', report.hpp],
            ['Laba Kotor', report.labaKotor],
            ['Margin %', report.margin.toStringAsFixed(2)],
          ],
        ),
        ExportSheet(
          title: 'Detail',
          headers: const ['Periode', 'Omzet', 'HPP', 'Laba', 'Margin %'],
          rows: [
            for (final row in report.rows)
              [_date(row.periode), row.omzet, row.hpp, row.laba, row.margin.toStringAsFixed(2)],
          ],
        ),
      ],
    );
  }

  Future<File> exportProfitPdf(ProfitReport report, ExportContext ctx) {
    return _exportDocument(
      fileName: 'laporan-laba-${_fileStamp(ctx.dicetakAt)}.pdf',
      reportTitle: 'LAPORAN LABA KOTOR',
      ctx: ctx,
      sections: [
        ExportSection(
          title: 'Ringkasan',
          headers: const ['Metrik', 'Nilai'],
          rows: [
            ['Omzet', report.omzet],
            ['HPP', report.hpp],
            ['Laba Kotor', report.labaKotor],
            ['Margin %', report.margin.toStringAsFixed(2)],
          ],
        ),
        ExportSection(
          title: 'Detail',
          headers: const ['Periode', 'Omzet', 'HPP', 'Laba', 'Margin %'],
          rows: [
            for (final row in report.rows)
              [_date(row.periode), row.omzet, row.hpp, row.laba, row.margin.toStringAsFixed(2)],
          ],
        ),
      ],
    );
  }

  Future<File> exportStockXlsx(StockReport report, ExportContext ctx) {
    return _exportWorkbook(
      fileName: 'laporan-stok-${_fileStamp(ctx.dicetakAt)}.xlsx',
      reportTitle: 'LAPORAN STOK',
      ctx: ctx,
      sheets: [
        ExportSheet(
          title: 'Valuasi Stok',
          headers: const ['Nama', 'Stok', 'Satuan', 'HPP', 'Nilai Stok', 'Kritis'],
          rows: [
            for (final row in report.products)
              [row.nama, row.stok, row.satuan, row.hargaModal, row.nilaiStok, row.isCritical ? 'ya' : 'tidak'],
            ['TOTAL', '', '', '', report.nilaiStokTotal, ''],
          ],
        ),
        ExportSheet(
          title: 'Mutasi Stok',
          headers: const ['Tanggal', 'Produk', 'Tipe', 'Qty', 'Stok Setelah', 'Referensi'],
          rows: [
            for (final row in report.movements)
              [
                _dateTime(row.tanggal),
                row.productNama,
                row.tipe,
                row.qty,
                row.qtySesudah,
                row.referensi ?? '',
              ],
          ],
        ),
      ],
    );
  }

  Future<File> exportStockPdf(StockReport report, ExportContext ctx) {
    return _exportDocument(
      fileName: 'laporan-stok-${_fileStamp(ctx.dicetakAt)}.pdf',
      reportTitle: 'LAPORAN STOK',
      ctx: ctx,
      sections: [
        ExportSection(
          title: 'Valuasi Stok (total ${report.nilaiStokTotal})',
          headers: const ['Nama', 'Stok', 'Satuan', 'HPP', 'Nilai Stok', 'Kritis'],
          rows: [
            for (final row in report.products)
              [row.nama, row.stok, row.satuan, row.hargaModal, row.nilaiStok, row.isCritical ? 'ya' : 'tidak'],
          ],
        ),
        ExportSection(
          title: 'Mutasi Stok',
          headers: const ['Tanggal', 'Produk', 'Tipe', 'Qty', 'Stok Setelah', 'Referensi'],
          rows: [
            for (final row in report.movements)
              [
                _dateTime(row.tanggal),
                row.productNama,
                row.tipe,
                row.qty,
                row.qtySesudah,
                row.referensi ?? '',
              ],
          ],
        ),
      ],
    );
  }

  List<List<Object?>> _cashRows(CashReport report) => [
        for (final row in report.shifts)
          [
            row.kasirNama,
            _date(row.dibukaAt),
            row.isOpen ? '-' : _date(row.ditutupAt),
            row.kasAwal,
            row.totalTunai,
            row.totalNonTunai,
            row.kasSistem,
            row.kasAkhir,
            row.selisih,
            row.isOpen ? 'OPEN' : 'CLOSED',
          ],
      ];

  Future<File> exportCashXlsx(CashReport report, ExportContext ctx) {
    return _exportWorkbook(
      fileName: 'laporan-kas-${_fileStamp(ctx.dicetakAt)}.xlsx',
      reportTitle: 'LAPORAN KAS / SHIFT',
      ctx: ctx,
      sheets: [
        ExportSheet(
          title: 'Rekap Shift',
          headers: const [
            'Kasir', 'Dibuka', 'Ditutup', 'Kas Awal', 'Tunai', 'Non-Tunai',
            'Kas Sistem', 'Kas Fisik', 'Selisih', 'Status',
          ],
          rows: [
            ..._cashRows(report),
            ['TOTAL SELISIH', '', '', '', '', '', '', '', report.totalSelisih, ''],
          ],
        ),
      ],
    );
  }

  Future<File> exportCashPdf(CashReport report, ExportContext ctx) {
    return _exportDocument(
      fileName: 'laporan-kas-${_fileStamp(ctx.dicetakAt)}.pdf',
      reportTitle: 'LAPORAN KAS / SHIFT',
      ctx: ctx,
      sections: [
        ExportSection(
          title: 'Rekap Shift (total selisih ${report.totalSelisih})',
          headers: const [
            'Kasir', 'Dibuka', 'Ditutup', 'Kas Awal', 'Tunai', 'Kas Sistem', 'Kas Fisik', 'Selisih',
          ],
          rows: [
            for (final row in report.shifts)
              [
                row.kasirNama,
                _date(row.dibukaAt),
                row.isOpen ? '-' : _date(row.ditutupAt),
                row.kasAwal,
                row.totalTunai,
                row.kasSistem,
                row.kasAkhir,
                row.selisih,
              ],
          ],
        ),
      ],
    );
  }

  Future<File> exportByCashierXlsx(List<CashierStat> rows, ExportContext ctx) {
    return _exportWorkbook(
      fileName: 'laporan-kasir-${_fileStamp(ctx.dicetakAt)}.xlsx',
      reportTitle: 'LAPORAN PER KASIR',
      ctx: ctx,
      sheets: [
        ExportSheet(
          title: 'Per Kasir',
          headers: const ['Kasir', 'Transaksi', 'Omzet', 'Total Diterima', 'Void', 'Refund'],
          rows: [
            for (final row in rows)
              [row.nama, row.transaksi, row.omzet, row.totalDiterima, row.voidCount, row.refund],
          ],
        ),
      ],
    );
  }

  Future<File> exportByCashierPdf(List<CashierStat> rows, ExportContext ctx) {
    return _exportDocument(
      fileName: 'laporan-kasir-${_fileStamp(ctx.dicetakAt)}.pdf',
      reportTitle: 'LAPORAN PER KASIR',
      ctx: ctx,
      sections: [
        ExportSection(
          title: 'Per Kasir',
          headers: const ['Kasir', 'Transaksi', 'Omzet', 'Total Diterima', 'Void', 'Refund'],
          rows: [
            for (final row in rows)
              [row.nama, row.transaksi, row.omzet, row.totalDiterima, row.voidCount, row.refund],
          ],
        ),
      ],
    );
  }

  List<List<Object?>> _paymentRows(List<PaymentMethodStat> rows) {
    final total = rows.fold<int>(0, (sum, row) => sum + row.total);
    return [
      for (final row in rows)
        [
          row.metode,
          row.transaksi,
          row.total,
          total == 0 ? '0%' : '${(row.total * 100 / total).toStringAsFixed(1)}%',
        ],
    ];
  }

  Future<File> exportByPaymentXlsx(List<PaymentMethodStat> rows, ExportContext ctx) {
    return _exportWorkbook(
      fileName: 'laporan-metode-${_fileStamp(ctx.dicetakAt)}.xlsx',
      reportTitle: 'LAPORAN PER METODE BAYAR',
      ctx: ctx,
      sheets: [
        ExportSheet(
          title: 'Per Metode',
          headers: const ['Metode', 'Transaksi', 'Total', '%'],
          rows: _paymentRows(rows),
        ),
      ],
    );
  }

  Future<File> exportByPaymentPdf(List<PaymentMethodStat> rows, ExportContext ctx) {
    return _exportDocument(
      fileName: 'laporan-metode-${_fileStamp(ctx.dicetakAt)}.pdf',
      reportTitle: 'LAPORAN PER METODE BAYAR',
      ctx: ctx,
      sections: [
        ExportSection(
          title: 'Per Metode',
          headers: const ['Metode', 'Transaksi', 'Total', '%'],
          rows: _paymentRows(rows),
        ),
      ],
    );
  }

  List<List<Object?>> _categoryRows(List<CategoryStat> rows) => [
        for (final row in rows)
          [
            row.nama,
            row.qty,
            row.omzet,
            row.hpp,
            row.laba,
            row.omzet == 0 ? '0%' : '${(row.laba * 100 / row.omzet).toStringAsFixed(1)}%',
          ],
      ];

  Future<File> exportByCategoryXlsx(List<CategoryStat> rows, ExportContext ctx) {
    return _exportWorkbook(
      fileName: 'laporan-kategori-${_fileStamp(ctx.dicetakAt)}.xlsx',
      reportTitle: 'LAPORAN PER KATEGORI',
      ctx: ctx,
      sheets: [
        ExportSheet(
          title: 'Per Kategori',
          headers: const ['Kategori', 'Qty', 'Omzet', 'HPP', 'Laba', 'Margin %'],
          rows: _categoryRows(rows),
        ),
      ],
    );
  }

  Future<File> exportByCategoryPdf(List<CategoryStat> rows, ExportContext ctx) {
    return _exportDocument(
      fileName: 'laporan-kategori-${_fileStamp(ctx.dicetakAt)}.pdf',
      reportTitle: 'LAPORAN PER KATEGORI',
      ctx: ctx,
      sections: [
        ExportSection(
          title: 'Per Kategori',
          headers: const ['Kategori', 'Qty', 'Omzet', 'HPP', 'Laba', 'Margin %'],
          rows: _categoryRows(rows),
        ),
      ],
    );
  }

  List<List<Object?>> _hourRows(List<HourStat> rows) => [
        for (final row in rows)
          ['${row.jam.toString().padLeft(2, '0')}:00', row.transaksi, row.omzet, row.item],
      ];

  List<List<Object?>> _daypartRows(List<HourStat> rows) {
    List<int> sum(bool Function(int) test) {
      var trx = 0;
      var omzet = 0;
      var item = 0;
      for (final row in rows.where((r) => test(r.jam))) {
        trx += row.transaksi;
        omzet += row.omzet;
        item += row.item;
      }
      return [trx, omzet, item];
    }

    final breakfast = sum((h) => h < 10);
    final lunch = sum((h) => h >= 10 && h < 15);
    final dinner = sum((h) => h >= 15 && h < 21);
    final late = sum((h) => h >= 21);
    return [
      ['Breakfast (<10)', ...breakfast],
      ['Lunch (10-15)', ...lunch],
      ['Dinner (15-21)', ...dinner],
      ['Late (21-24)', ...late],
    ];
  }

  Future<File> exportByHourXlsx(List<HourStat> rows, ExportContext ctx) {
    return _exportWorkbook(
      fileName: 'laporan-jam-${_fileStamp(ctx.dicetakAt)}.xlsx',
      reportTitle: 'LAPORAN PER JAM',
      ctx: ctx,
      sheets: [
        ExportSheet(
          title: 'Per Jam',
          headers: const ['Jam', 'Transaksi', 'Omzet', 'Item'],
          rows: _hourRows(rows),
        ),
        ExportSheet(
          title: 'Daypart',
          headers: const ['Daypart', 'Transaksi', 'Omzet', 'Item'],
          rows: _daypartRows(rows),
        ),
      ],
    );
  }

  Future<File> exportByHourPdf(List<HourStat> rows, ExportContext ctx) {
    return _exportDocument(
      fileName: 'laporan-jam-${_fileStamp(ctx.dicetakAt)}.pdf',
      reportTitle: 'LAPORAN PER JAM',
      ctx: ctx,
      sections: [
        ExportSection(
          title: 'Per Jam',
          headers: const ['Jam', 'Transaksi', 'Omzet', 'Item'],
          rows: _hourRows(rows),
        ),
        ExportSection(
          title: 'Daypart',
          headers: const ['Daypart', 'Transaksi', 'Omzet', 'Item'],
          rows: _daypartRows(rows),
        ),
      ],
    );
  }

  Future<File> exportTaxXlsx(TaxReport report, ExportContext ctx) {
    return _exportWorkbook(
      fileName: 'laporan-pajak-${_fileStamp(ctx.dicetakAt)}.xlsx',
      reportTitle: 'LAPORAN PAJAK',
      ctx: ctx,
      sheets: [
        ExportSheet(
          title: 'Ringkasan',
          headers: const ['Metrik', 'Nilai'],
          rows: [
            ['DPP Total', report.dppTotal],
            ['Pajak Total', report.pajakTotal],
            ['Transaksi', report.transaksiCount],
            ['Effective Rate (%)', report.effectiveRate.toStringAsFixed(2)],
          ],
        ),
        ExportSheet(
          title: 'Rekap PPN',
          headers: const ['Periode', 'Transaksi', 'DPP', 'Pajak', 'Rate (%)'],
          rows: [
            for (final row in report.rows)
              [
                _date(row.periode),
                row.transaksi,
                row.dpp,
                row.pajak,
                row.rate.toStringAsFixed(2),
              ],
          ],
        ),
      ],
    );
  }

  Future<File> exportTaxPdf(TaxReport report, ExportContext ctx) {
    return _exportDocument(
      fileName: 'laporan-pajak-${_fileStamp(ctx.dicetakAt)}.pdf',
      reportTitle: 'LAPORAN PAJAK',
      ctx: ctx,
      sections: [
        ExportSection(
          title: 'Ringkasan',
          headers: const ['Metrik', 'Nilai'],
          rows: [
            ['DPP Total', report.dppTotal],
            ['Pajak Total', report.pajakTotal],
            ['Transaksi', report.transaksiCount],
            ['Effective Rate (%)', report.effectiveRate.toStringAsFixed(2)],
          ],
        ),
        ExportSection(
          title: 'Rekap PPN',
          headers: const ['Periode', 'Transaksi', 'DPP', 'Pajak', 'Rate (%)'],
          rows: [
            for (final row in report.rows)
              [
                _date(row.periode),
                row.transaksi,
                row.dpp,
                row.pajak,
                row.rate.toStringAsFixed(2),
              ],
          ],
        ),
      ],
    );
  }

  String _margin(ProductStat row) =>
      row.omzet == 0 ? '0.00' : (row.laba * 100 / row.omzet).toStringAsFixed(2);

  Future<File> exportProductXlsx(ProductReport report, ExportContext ctx) {
    return _exportWorkbook(
      fileName: 'laporan-produk-${_fileStamp(ctx.dicetakAt)}.xlsx',
      reportTitle: 'LAPORAN PRODUK',
      ctx: ctx,
      sheets: [
        ExportSheet(
          title: 'Terlaris',
          headers: const ['Produk', 'Qty', 'Omzet', 'Laba', 'Margin (%)'],
          rows: [
            for (final row in report.topProducts)
              [row.nama, row.qty, row.omzet, row.laba, _margin(row)],
          ],
        ),
        ExportSheet(
          title: 'Dead Stock',
          headers: const ['Produk', 'SKU', 'Stok', 'Harga Modal', 'Nilai Stok'],
          rows: [
            for (final row in report.deadStock)
              [row.nama, row.sku, row.stok, row.hargaModal, row.nilaiStok],
          ],
        ),
      ],
    );
  }

  Future<File> exportProductPdf(ProductReport report, ExportContext ctx) {
    return _exportDocument(
      fileName: 'laporan-produk-${_fileStamp(ctx.dicetakAt)}.pdf',
      reportTitle: 'LAPORAN PRODUK',
      ctx: ctx,
      sections: [
        ExportSection(
          title: 'Produk Terlaris',
          headers: const ['Produk', 'Qty', 'Omzet', 'Laba', 'Margin (%)'],
          rows: [
            for (final row in report.topProducts)
              [row.nama, row.qty, row.omzet, row.laba, _margin(row)],
          ],
        ),
        ExportSection(
          title: 'Tidak Terjual (Dead Stock)',
          headers: const ['Produk', 'SKU', 'Stok', 'Harga Modal', 'Nilai Stok'],
          rows: [
            for (final row in report.deadStock)
              [row.nama, row.sku, row.stok, row.hargaModal, row.nilaiStok],
          ],
        ),
      ],
    );
  }
}

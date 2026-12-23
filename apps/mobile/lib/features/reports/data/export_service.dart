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
}

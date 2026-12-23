import 'dart:io';

import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/features/reports/data/export_service.dart';
import 'package:ovapos/features/reports/data/report_service.dart';

void main() {
  late Directory dir;
  late ExportService service;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('ovapos_export_');
    service = ExportService(outputDirectory: () async => dir);
  });

  tearDown(() async {
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  });

  final report = SalesReport(
    from: DateTime(2026, 12, 20),
    to: DateTime(2026, 12, 23),
    omzetTotal: 50000,
    totalDiterima: 55000,
    transaksiCount: 3,
    itemTerjual: 5,
    diskonTotal: 1000,
    pajakTotal: 5000,
    refundTotal: 0,
    voidCount: 1,
    rows: [
      SalesReportRow(
        periode: DateTime(2026, 12, 20),
        transaksiCount: 3,
        omzet: 50000,
        totalDiterima: 55000,
        diskon: 1000,
        pajak: 5000,
        refund: 0,
        voidCount: 1,
      ),
    ],
  );

  final ctx = ExportContext(
    namaToko: 'Toko Ova',
    alamat: 'Jl. Merdeka No. 10',
    telepon: '0812-3456-7890',
    dicetakOleh: 'Budi',
    dicetakAt: DateTime(2026, 12, 23, 10, 15),
  );

  test('exportSalesXlsx menghasilkan file XLSX valid', () async {
    final file = await service.exportSalesXlsx(report, ctx);
    expect(await file.exists(), isTrue);
    final bytes = await file.readAsBytes();
    expect(bytes.length, greaterThan(0));
    expect(bytes.sublist(0, 4), [0x50, 0x4B, 0x03, 0x04]);
  });

  test('XLSX memiliki sheet Ringkasan dan Detail Harian', () async {
    final file = await service.exportSalesXlsx(report, ctx);
    final excel = Excel.decodeBytes(await file.readAsBytes());

    expect(excel.tables.keys, containsAll(['Ringkasan', 'Detail Harian']));
    final ringkasan = excel.tables['Ringkasan']!;
    final text = ringkasan.rows
        .expand((row) => row)
        .whereType<Data>()
        .map((cell) => cell.value.toString())
        .join(' ');
    expect(text, contains('Omzet'));
    expect(text, contains('50000'));
  });

  test('nama file XLSX sesuai format', () async {
    final file = await service.exportSalesXlsx(report, ctx);
    expect(file.path, endsWith('laporan-penjualan-20261220-20261223.xlsx'));
  });

  test('sheet Detail Harian memuat header + baris data', () async {
    final file = await service.exportSalesXlsx(report, ctx);
    final excel = Excel.decodeBytes(await file.readAsBytes());
    final sheet = excel.tables['Detail Harian']!;
    expect(sheet.rows.length, greaterThanOrEqualTo(2));
  });

  test('exportSalesPdf menghasilkan PDF valid > 5KB', () async {
    final file = await service.exportSalesPdf(report, ctx);
    final bytes = await file.readAsBytes();

    expect(String.fromCharCodes(bytes.sublist(0, 4)), '%PDF');
    expect(bytes.length, greaterThan(5000));
  });

  test('nama file PDF sesuai format', () async {
    final file = await service.exportSalesPdf(report, ctx);
    expect(file.path, endsWith('laporan-penjualan-20261220-20261223.pdf'));
  });

  test('logoPath null tidak membuat export gagal', () async {
    expect(await (await service.exportSalesPdf(report, ctx)).exists(), isTrue);
    expect(await (await service.exportSalesXlsx(report, ctx)).exists(), isTrue);
  });

  test('exportDashboardXlsx menghasilkan 2 sheet', () async {
    final file = await service.exportDashboardXlsx(
      const DashboardToday(omzet: 1000, transaksiCount: 1),
      [DailyStat(date: DateTime(2026, 12, 23), omzet: 1000, transaksiCount: 1, itemTerjual: 1)],
      ctx,
    );
    final excel = Excel.decodeBytes(await file.readAsBytes());
    expect(excel.tables.keys, containsAll(['Ringkasan', 'Harian']));
  });
}

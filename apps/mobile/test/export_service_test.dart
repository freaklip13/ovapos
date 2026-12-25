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

  {
    final profit = ProfitReport(
      omzet: 10000,
      hpp: 4000,
      labaKotor: 6000,
      margin: 60,
      rows: [ProfitRow(periode: DateTime(2026, 12, 23), omzet: 10000, hpp: 4000)],
    );
    final stock = StockReport(
      nilaiStokTotal: 10000,
      products: const [
        StockProductRow(
          productId: 'p1',
          nama: 'Kopi',
          satuan: 'pcs',
          stok: 10,
          hargaModal: 1000,
          isCritical: false,
        ),
      ],
      movements: [StockMovementRow(tanggal: DateTime(2026, 12, 23), productNama: 'Kopi', tipe: 'pembelian', qty: 10, qtySesudah: 10)],
    );
    final cash = CashReport(
      shifts: [
        CashShiftRow(
          shiftId: 's1',
          kasirNama: 'Budi',
          dibukaAt: DateTime(2026, 12, 23),
          ditutupAt: DateTime(2026, 12, 23),
          kasAwal: 50000,
          kasSistem: 60000,
          kasAkhir: 59000,
          selisih: -1000,
          totalTunai: 10000,
          totalNonTunai: 5000,
          isOpen: false,
        ),
      ],
      totalSelisih: -1000,
    );
    const cashier = [
      CashierStat(kasirId: 'u1', nama: 'Budi', transaksi: 2, omzet: 10000, totalDiterima: 11000, voidCount: 0, refund: 0),
    ];
    const payment = [PaymentMethodStat(metode: 'tunai', transaksi: 1, total: 5000, jumlah: 1)];
    const category = [CategoryStat(categoryId: 'c1', nama: 'Minuman', qty: 2, omzet: 10000, hpp: 4000)];
    final hour = [
      for (var h = 0; h < 24; h++)
        h == 10
            ? const HourStat(jam: 10, transaksi: 1, omzet: 5000, item: 2)
            : HourStat(jam: h, transaksi: 0, omzet: 0, item: 0),
    ];

    final cases = <(String, Future<File> Function())>[
      ('profit xlsx', () => service.exportProfitXlsx(profit, ctx)),
      ('profit pdf', () => service.exportProfitPdf(profit, ctx)),
      ('stock xlsx', () => service.exportStockXlsx(stock, ctx)),
      ('stock pdf', () => service.exportStockPdf(stock, ctx)),
      ('cash xlsx', () => service.exportCashXlsx(cash, ctx)),
      ('cash pdf', () => service.exportCashPdf(cash, ctx)),
      ('cashier xlsx', () => service.exportByCashierXlsx(cashier, ctx)),
      ('cashier pdf', () => service.exportByCashierPdf(cashier, ctx)),
      ('payment xlsx', () => service.exportByPaymentXlsx(payment, ctx)),
      ('payment pdf', () => service.exportByPaymentPdf(payment, ctx)),
      ('category xlsx', () => service.exportByCategoryXlsx(category, ctx)),
      ('category pdf', () => service.exportByCategoryPdf(category, ctx)),
      ('hour xlsx', () => service.exportByHourXlsx(hour, ctx)),
      ('hour pdf', () => service.exportByHourPdf(hour, ctx)),
    ];

    for (final entry in cases) {
      test('export ${entry.$1}', () async {
        final file = await entry.$2();
        final bytes = await file.readAsBytes();
        expect(bytes, isNotEmpty, reason: entry.$1);
        if (file.path.endsWith('.pdf')) {
          expect(String.fromCharCodes(bytes.sublist(0, 4)), '%PDF', reason: entry.$1);
        } else {
          expect(bytes.sublist(0, 4), [0x50, 0x4B, 0x03, 0x04], reason: entry.$1);
        }
      });
    }
  }

  final taxReport = TaxReport(
    dppTotal: 90000,
    pajakTotal: 9900,
    transaksiCount: 1,
    effectiveRate: 11.0,
    rows: [
      TaxRow(periode: DateTime(2026, 12, 23), transaksi: 1, dpp: 90000, pajak: 9900),
    ],
    from: DateTime(2026, 12, 23),
    to: DateTime(2026, 12, 23),
  );
  final productReport = ProductReport(
    topProducts: const [
      ProductStat(productId: 'p1', nama: 'Kopi', qty: 2, omzet: 40000, laba: 20000),
    ],
    deadStock: const [
      DeadStockProduct(
        productId: 'p3',
        nama: 'Roti',
        sku: 'R-1',
        satuan: 'pcs',
        stok: 5,
        hargaModal: 3000,
        nilaiStok: 15000,
      ),
    ],
    productTerjualCount: 1,
    deadStockCount: 1,
    deadStockValue: 15000,
    from: DateTime(2026, 12, 23),
    to: DateTime(2026, 12, 23),
  );

  test('exportTaxXlsx menghasilkan XLSX valid', () async {
    final file = await service.exportTaxXlsx(taxReport, ctx);
    final bytes = await file.readAsBytes();
    expect(await file.exists(), isTrue);
    expect(bytes.sublist(0, 4), [0x50, 0x4B, 0x03, 0x04]);
    final excel = Excel.decodeBytes(bytes);
    expect(excel.tables.keys, containsAll(['Ringkasan', 'Rekap PPN']));
    final text = excel.tables['Ringkasan']!.rows
        .expand((row) => row)
        .whereType<Data>()
        .map((cell) => cell.value.toString())
        .join(' ');
    expect(text, contains('DPP'));
    expect(text, contains('90000'));
  });

  test('exportTaxPdf menghasilkan PDF valid', () async {
    final file = await service.exportTaxPdf(taxReport, ctx);
    final bytes = await file.readAsBytes();
    expect(String.fromCharCodes(bytes.sublist(0, 4)), '%PDF');
    expect(bytes.length, greaterThan(1000));
  });

  test('exportProductXlsx menghasilkan 2 sheet Terlaris dan Dead Stock', () async {
    final file = await service.exportProductXlsx(productReport, ctx);
    final bytes = await file.readAsBytes();
    expect(bytes.sublist(0, 4), [0x50, 0x4B, 0x03, 0x04]);
    final excel = Excel.decodeBytes(bytes);
    expect(excel.tables.keys.length, 2);
    expect(excel.tables.keys, containsAll(['Terlaris', 'Dead Stock']));
    final deadText = excel.tables['Dead Stock']!.rows
        .expand((row) => row)
        .whereType<Data>()
        .map((cell) => cell.value.toString())
        .join(' ');
    expect(deadText, contains('Roti'));
    expect(deadText, contains('15000'));
  });

  test('exportProductPdf menghasilkan PDF valid', () async {
    final file = await service.exportProductPdf(productReport, ctx);
    final bytes = await file.readAsBytes();
    expect(String.fromCharCodes(bytes.sublist(0, 4)), '%PDF');
    expect(bytes.length, greaterThan(1000));
  });
}

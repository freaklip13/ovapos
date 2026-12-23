import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/features/reports/data/report_service.dart';

import 'helpers/db_helper.dart';

void main() {
  late AppDatabase db;
  late ReportService service;

  final today = DateTime.utc(2026, 12, 23, 5); // 12:00 WIB


  tearDown(() => db.close());

  Future<void> addTx(
    String id,
    String kasir,
    String status,
    DateTime at, {
    int subtotal = 0,
    int diskon = 0,
    int pajak = 0,
    int pembulatan = 0,
    int total = 0,
    String metode = 'tunai',
    String sumber = 'pos',
  }) {
    return db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            id: Value(id),
            nomor: 'TRX-$id',
            kasirId: kasir,
            status: Value(status),
            subtotal: Value(subtotal),
            diskonTransaksi: Value(diskon),
            pajak: Value(pajak),
            pembulatan: Value(pembulatan),
            total: Value(total),
            dibayar: Value(total),
            metodeBayar: Value(metode),
            sumberOrder: Value(sumber),
            createdAt: Value(at.toIso8601String()),
          ),
        );
  }

  Future<void> addItem(
    String txId,
    String id,
    String productId, {
    required int qty,
    required int harga,
    required int modal,
    required int subtotal,
  }) {
    return db.into(db.transactionItems).insert(
          TransactionItemsCompanion.insert(
            id: Value(id),
            transactionId: txId,
            productId: productId,
            namaSnapshot: productId,
            qty: Value(qty),
            hargaJual: harga,
            hargaModal: modal,
            subtotal: subtotal,
          ),
        );
  }

  setUp(() async {
    db = createInMemoryDb();
    service = ReportService(db);

    await db.into(db.roles).insert(RolesCompanion.insert(nama: 'kasir'));
    final role = await db.select(db.roles).getSingle();
    for (final username in ['u1', 'u2']) {
      await db.into(db.users).insert(
            UsersCompanion.insert(
              id: Value(username),
              nama: username,
              username: username,
              pinHash: 'hash',
              roleId: role.id,
            ),
          );
    }

    for (final entry in {'p1': 'Kopi', 'p2': 'Croissant'}.entries) {
      await db.into(db.products).insert(
            ProductsCompanion.insert(
              id: Value(entry.key),
              nama: entry.value,
              sku: 'SKU-${entry.key}',
              hargaModal: const Value(10000),
            ),
          );
    }

    await addTx('t1', 'u1', 'paid', DateTime.utc(2026, 12, 20, 3),
        subtotal: 45045, pajak: 4955, total: 50000, metode: 'tunai');
    await addItem('t1', 'i1', 'p1', qty: 2, harga: 20000, modal: 10000, subtotal: 40000);
    await addItem('t1', 'i2', 'p2', qty: 1, harga: 5045, modal: 2000, subtotal: 5045);

    await addTx('t2', 'u1', 'paid', DateTime.utc(2026, 12, 21, 3),
        subtotal: 30000, total: 30000, metode: 'qris');
    await addItem('t2', 'i3', 'p1', qty: 1, harga: 30000, modal: 10000, subtotal: 30000);

    await addTx('t3', 'u1', 'void', DateTime.utc(2026, 12, 21, 4),
        subtotal: 40000, total: 40000);
    await addItem('t3', 'i4', 'p1', qty: 1, harga: 40000, modal: 10000, subtotal: 40000);

    await addTx('t4', 'u1', 'partial_refund', DateTime.utc(2026, 12, 22, 3),
        subtotal: 58000, diskon: 5800, pajak: 5742, pembulatan: 58, total: 58000);
    await addItem('t4', 'i5', 'p1', qty: 2, harga: 18000, modal: 7000, subtotal: 36000);
    await addItem('t4', 'i6', 'p2', qty: 1, harga: 22000, modal: 9000, subtotal: 22000);
    await db.into(db.refunds).insert(
          RefundsCompanion.insert(
            id: const Value('r1'),
            transactionId: 't4',
            nomor: 'TRX-t4-R1',
            totalRefund: 21978,
            metode: 'qris',
            terimaBarang: const Value(true),
            detail: jsonEncode([
              {'transaction_item_id': 'i6', 'qty': 1, 'harga_modal': 9000},
            ]),
            alasan: 'Pelanggan mengembalikan croissant',
            userId: 'u1',
          ),
        );

    await addTx('t5', 'u1', 'paid', DateTime.utc(2026, 12, 23, 1),
        subtotal: 10000, total: 10000, sumber: 'gofood');
    await addItem('t5', 'i7', 'p1', qty: 1, harga: 10000, modal: 10000, subtotal: 10000);

    // 23:30 WIB tanggal 22
    await addTx('t6', 'u2', 'paid', DateTime.utc(2026, 12, 22, 16, 30),
        subtotal: 30000, total: 30000);
    await addItem('t6', 'i8', 'p2', qty: 1, harga: 30000, modal: 5000, subtotal: 30000);

    // 00:30 WIB tanggal 23
    await addTx('t7', 'u1', 'paid', DateTime.utc(2026, 12, 22, 17, 30),
        subtotal: 20000, total: 20000);
    await addItem('t7', 'i9', 'p2', qty: 1, harga: 20000, modal: 5000, subtotal: 20000);
  });

  test('todaySummary: omzet sesudah diskon, sebelum pajak, void dikecualikan', () async {
    final summary = await service.todaySummary(now: today);
    expect(summary.omzet, 30000);
    expect(summary.totalDiterima, 30000);
    expect(summary.transaksiCount, 2);
    expect(summary.itemTerjual, 2);
    expect(summary.voidCount, 0);
  });

  test('todaySummary: laba memakai HPP snapshot, bukan harga modal terkini', () async {
    final before = await service.todaySummary(now: today);
    expect(before.labaKotor, 15000);

    await (db.update(db.products)..where((t) => t.id.equals('p1'))).write(
      const ProductsCompanion(hargaModal: Value(99999)),
    );

    final after = await service.todaySummary(now: today);
    expect(after.labaKotor, before.labaKotor);
  });

  test('dailyStats: agregasi per hari zona toko', () async {
    final rows = await service.dailyStats(
      from: DateTime(2026, 12, 20),
      to: DateTime(2026, 12, 23),
    );
    final byDate = {for (final r in rows) r.date.toIso8601String().substring(0, 10): r};

    expect(byDate['2026-12-20']?.omzet, 45045);
    expect(byDate['2026-12-21']?.omzet, 30000);
    expect(byDate['2026-12-23']?.omzet, 30000);
  });

  test('refund mengurangi omzet dan HPP hanya bila terima_barang', () async {
    final summary = await service.todaySummary(now: DateTime.utc(2026, 12, 22, 5));
    // 22/12: t4 (52.200 − 19.800) + t6 (30.000)
    expect(summary.omzet, 62400);
    // HPP: (23.000 − 9.000) + 5.000
    expect(summary.labaKotor, 43400);
  });

  test('topProducts order qty', () async {
    final rows = await service.topProducts(
      from: DateTime(2026, 12, 20),
      to: DateTime(2026, 12, 23),
      orderBy: 'qty',
    );
    expect(rows.first.productId, 'p1');
    expect(rows.first.qty, 6);
  });

  test('topProducts order omzet dan limit', () async {
    final rows = await service.topProducts(
      from: DateTime(2026, 12, 20),
      to: DateTime(2026, 12, 23),
      orderBy: 'omzet',
      limit: 1,
    );
    expect(rows.length, 1);
    expect(rows.first.productId, 'p1');
  });

  test('salesReport filter kasir', () async {
    final report = await service.salesReport(
      from: DateTime(2026, 12, 20),
      to: DateTime(2026, 12, 23),
      kasirId: 'u2',
    );
    expect(report.transaksiCount, 1);
    expect(report.omzetTotal, 30000);
  });

  test('salesReport filter metode bayar', () async {
    final report = await service.salesReport(
      from: DateTime(2026, 12, 20),
      to: DateTime(2026, 12, 23),
      metodeBayar: 'qris',
    );
    expect(report.transaksiCount, 1);
    expect(report.omzetTotal, 30000);
  });

  test('salesReport filter sumber order', () async {
    final report = await service.salesReport(
      from: DateTime(2026, 12, 20),
      to: DateTime(2026, 12, 23),
      sumberOrder: 'gofood',
    );
    expect(report.transaksiCount, 1);
    expect(report.omzetTotal, 10000);
  });

  test('salesReport groupBy minggu dan bulan', () async {
    final harian = await service.salesReport(
      from: DateTime(2026, 12, 20),
      to: DateTime(2026, 12, 23),
      groupBy: 'hari',
    );
    final mingguan = await service.salesReport(
      from: DateTime(2026, 12, 20),
      to: DateTime(2026, 12, 23),
      groupBy: 'minggu',
    );
    final bulanan = await service.salesReport(
      from: DateTime(2026, 12, 20),
      to: DateTime(2026, 12, 23),
      groupBy: 'bulan',
    );

    expect(mingguan.rows.length, lessThan(harian.rows.length));
    expect(mingguan.rows.every((r) => r.periode.weekday == DateTime.monday), isTrue);
    expect(bulanan.rows.length, 1);
  });

  test('lowStockProducts hanya track_stock dan stok <= minimum', () async {
    await db.into(db.stockMovements).insert(
          StockMovementsCompanion.insert(
            productId: 'p2',
            tipe: 'pembelian',
            qty: 100,
            qtySebelum: 0,
            qtySesudah: 100,
          ),
        );

    final rows = await service.lowStockProducts();
    expect(rows.map((r) => r.productId), contains('p1'));
    expect(rows.map((r) => r.productId), isNot(contains('p2')));
  });

  test('performa: 10.000 transaksi, laporan 30 hari < 2 detik', () async {
    final seedWatch = Stopwatch()..start();
    await db.batch((batch) {
      for (var i = 0; i < 10000; i++) {
        batch.insert(
          db.transactions,
          TransactionsCompanion.insert(
            id: Value('perf-$i'),
            nomor: 'PERF-$i',
            kasirId: 'u1',
            status: const Value('paid'),
            subtotal: const Value(1000),
            total: const Value(1000),
            pajak: const Value(100),
            createdAt: Value(DateTime.utc(2026, 12, 1).add(Duration(minutes: i)).toIso8601String()),
          ),
        );
      }
    });
    seedWatch.stop();

    final stopwatch = Stopwatch()..start();
    await service.salesReport(
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 30),
    );
    stopwatch.stop();

    // ignore: avoid_print
    print('PERF seeding=${seedWatch.elapsedMilliseconds}ms query=${stopwatch.elapsedMilliseconds}ms');
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 2)));
  });
}

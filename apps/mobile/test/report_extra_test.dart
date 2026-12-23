import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/features/reports/data/report_service.dart';

import 'helpers/db_helper.dart';

void main() {
  late AppDatabase db;
  late ReportService service;

  setUp(() async {
    db = createInMemoryDb();
    service = ReportService(db);

    await db.into(db.roles).insert(RolesCompanion.insert(nama: 'kasir'));
    final role = await db.select(db.roles).getSingle();
    await db.into(db.users).insert(
          UsersCompanion.insert(
            id: const Value('u1'),
            nama: 'Budi',
            username: 'budi',
            pinHash: 'hash',
            roleId: role.id,
          ),
        );
    await db.into(db.shifts).insert(
          ShiftsCompanion.insert(
            id: const Value('s1'),
            kasirId: 'u1',
            kasAwal: const Value(50000),
            dibukaAt: Value(DateTime.utc(2026, 12, 23, 1).toIso8601String()),
          ),
        );
    await db.into(db.products).insert(
          ProductsCompanion.insert(
            id: const Value('p1'),
            nama: 'Kopi',
            sku: 'K-1',
            hargaModal: const Value(1000),
            stokMinimum: const Value(1),
          ),
        );
    await db.into(db.products).insert(
          ProductsCompanion.insert(
            id: const Value('p2'),
            nama: 'Croissant',
            sku: 'C-1',
            hargaModal: const Value(2000),
          ),
        );
    await db.into(db.stockMovements).insert(
          StockMovementsCompanion.insert(
            productId: 'p1',
            tipe: 'pembelian',
            qty: 10,
            qtySebelum: 0,
            qtySesudah: 10,
            createdAt: Value(DateTime.utc(2026, 12, 23, 2).toIso8601String()),
          ),
        );
    await db.into(db.stockMovements).insert(
          StockMovementsCompanion.insert(
            productId: 'p2',
            tipe: 'pembelian',
            qty: 5,
            qtySebelum: 0,
            qtySesudah: 5,
            createdAt: Value(DateTime.utc(2026, 12, 23, 2).toIso8601String()),
          ),
        );

    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            id: const Value('t1'),
            nomor: 'TRX-1',
            kasirId: 'u1',
            shiftId: const Value('s1'),
            status: const Value('partial_refund'),
            subtotal: const Value(10000),
            diskonTransaksi: const Value(1000),
            pajak: const Value(990),
            total: const Value(9990),
            dibayar: const Value(9990),
            createdAt: Value(DateTime.utc(2026, 12, 23, 3).toIso8601String()),
          ),
        );
    await db.into(db.transactionItems).insert(
          TransactionItemsCompanion.insert(
            id: const Value('i1'),
            transactionId: 't1',
            productId: 'p1',
            namaSnapshot: 'Kopi',
            qty: const Value(2),
            hargaJual: 5000,
            hargaModal: 1000,
            subtotal: 10000,
            qtyRefund: const Value(2),
          ),
        );
    await db.into(db.payments).insert(
          PaymentsCompanion.insert(
            transactionId: 't1',
            metode: 'tunai',
            jumlah: 9990,
            status: const Value('sukses'),
          ),
        );

    await db.into(db.refunds).insert(
          RefundsCompanion.insert(
            id: const Value('r1'),
            transactionId: 't1',
            nomor: 'TRX-1-R1',
            totalRefund: 4000,
            metode: 'qris',
            terimaBarang: const Value(true),
            detail: jsonEncode([
              {'transaction_item_id': 'i1', 'qty': 1, 'harga_modal': 1000},
            ]),
            alasan: 'Barang kembali',
            userId: 'u1',
          ),
        );
    await db.into(db.refunds).insert(
          RefundsCompanion.insert(
            id: const Value('r2'),
            transactionId: 't1',
            nomor: 'TRX-1-R2',
            totalRefund: 1000,
            metode: 'qris',
            terimaBarang: const Value(false),
            detail: jsonEncode([
              {'transaction_item_id': 'i1', 'qty': 1, 'harga_modal': 1000},
            ]),
            alasan: 'Barang rusak tidak kembali',
            userId: 'u1',
          ),
        );

    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            id: const Value('t2'),
            nomor: 'TRX-2',
            kasirId: 'u1',
            shiftId: const Value('s1'),
            status: const Value('paid'),
            subtotal: const Value(20000),
            total: const Value(20000),
            dibayar: const Value(20000),
            metodeBayar: const Value('qris'),
            createdAt: Value(DateTime.utc(2026, 12, 23, 3, 30).toIso8601String()),
          ),
        );
    await db.into(db.transactionItems).insert(
          TransactionItemsCompanion.insert(
            id: const Value('i2'),
            transactionId: 't2',
            productId: 'p2',
            namaSnapshot: 'Croissant',
            hargaJual: 20000,
            hargaModal: 2000,
            subtotal: 20000,
          ),
        );
    await db.into(db.payments).insert(
          PaymentsCompanion.insert(
            transactionId: 't2',
            metode: 'qris',
            jumlah: 20000,
            status: const Value('sukses'),
          ),
        );

    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            id: const Value('t3'),
            nomor: 'TRX-3',
            kasirId: 'u1',
            shiftId: const Value('s1'),
            status: const Value('void'),
            subtotal: const Value(30000),
            total: const Value(30000),
            createdAt: Value(DateTime.utc(2026, 12, 23, 4).toIso8601String()),
          ),
        );
  });

  tearDown(() => db.close());

  final from = DateTime(2026, 12, 23);
  final to = DateTime(2026, 12, 23);

  test('profitReport: HPP refund hanya dikurangi bila terima_barang', () async {
    final report = await service.profitReport(from: from, to: to);
    // base HPP 4.000; refund r1 (terima=true) 1.000; r2 (false) TIDAK dikurangi
    expect(report.hpp, 3000);
    expect(report.omzet, 20000);
    expect(report.labaKotor, 17000);
  });

  test('stockReport: valuasi = stok × HPP saat ini', () async {
    final report = await service.stockReport(from: from, to: to);
    expect(report.nilaiStokTotal, 20000);
    expect(report.products.firstWhere((p) => p.productId == 'p1').stok, 10);
    expect(report.products.firstWhere((p) => p.productId == 'p1').isCritical, isFalse);
  });

  test('stockReport: mutasi dalam periode', () async {
    final report = await service.stockReport(from: from, to: to);
    expect(report.movements.length, 2);
  });

  test('cashReport: kas sistem dan isOpen', () async {
    final report = await service.cashReport(from: from, to: to);
    final row = report.shifts.single;
    expect(row.isOpen, isTrue);
    expect(row.totalTunai, 9990);
    expect(row.totalNonTunai, 20000);
    expect(row.kasSistem, 59990);
  });

  test('byCashier: void dihitung terpisah dan tidak masuk omzet', () async {
    final rows = await service.byCashier(from: from, to: to);
    final row = rows.single;
    expect(row.transaksi, 2);
    expect(row.omzet, 29000);
    expect(row.voidCount, 1);
    expect(row.refund, 1);
  });

  test('byPaymentMethod: agregasi per metode', () async {
    final rows = await service.byPaymentMethod(from: from, to: to);
    expect(rows.firstWhere((r) => r.metode == 'tunai').total, 9990);
    expect(rows.firstWhere((r) => r.metode == 'qris').total, 20000);
  });

  test('byCategory: termasuk Tanpa Kategori', () async {
    final rows = await service.byCategory(from: from, to: to);
    final row = rows.single;
    expect(row.nama, 'Tanpa Kategori');
    expect(row.categoryId, equals(null));
    expect(row.omzet, 30000);
  });

  test('byHour: 24 jam dan batas hari WIB', () async {
    final rows = await service.byHour(from: from, to: to);
    expect(rows.length, 24);
    // 03:00Z = 10:00 WIB
    expect(rows[10].transaksi, 2);
    expect(rows[10].omzet, 29000);
  });
}

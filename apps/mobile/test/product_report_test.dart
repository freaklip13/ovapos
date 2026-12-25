import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/features/reports/data/report_service.dart';

import 'helpers/db_helper.dart';

void main() {
  late AppDatabase db;
  late ReportService service;

  final from = DateTime(2026, 12, 23);
  final to = DateTime(2026, 12, 23);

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

    Future<void> addProduct(
      String id,
      String nama,
      String sku, {
      String tipe = 'retail',
      bool isBahanBaku = false,
      int hargaModal = 0,
      bool isActive = true,
      String? deletedAt,
    }) {
      return db.into(db.products).insert(
            ProductsCompanion.insert(
              id: Value(id),
              nama: nama,
              sku: sku,
              tipe: Value(tipe),
              isBahanBaku: Value(isBahanBaku),
              hargaModal: Value(hargaModal),
              isActive: Value(isActive),
              deletedAt: Value(deletedAt),
            ),
          );
    }

    await addProduct('p1', 'Kopi', 'K-1', hargaModal: 10000);
    await addProduct('p2', 'Croissant', 'C-1', hargaModal: 2000);
    await addProduct('p3', 'Roti', 'R-1', hargaModal: 3000);
    await addProduct('p4', 'Susu', 'B-1', tipe: 'bahan', isBahanBaku: true, hargaModal: 500);
    await addProduct('p5', 'Nonaktif', 'N-1', isActive: false);
    await addProduct('p6', 'Dihapus', 'D-1', deletedAt: '2026-12-20T00:00:00.000Z');
    await addProduct('p7', 'Gula', 'B-2', tipe: 'bahan', hargaModal: 200);

    // Stok Roti 5 × 3000 = 15000.
    await db.into(db.stockMovements).insert(
          StockMovementsCompanion.insert(
            productId: 'p3',
            tipe: 'pembelian',
            qty: 5,
            qtySebelum: 0,
            qtySesudah: 5,
          ),
        );
    await db.into(db.stockMovements).insert(
          StockMovementsCompanion.insert(
            productId: 'p1',
            tipe: 'pembelian',
            qty: 10,
            qtySebelum: 0,
            qtySesudah: 10,
          ),
        );

    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            id: const Value('t1'),
            nomor: 'TRX-1',
            kasirId: 'u1',
            status: const Value('paid'),
            subtotal: const Value(55000),
            total: const Value(55000),
            dibayar: const Value(55000),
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
            hargaJual: 20000,
            hargaModal: 10000,
            subtotal: 40000,
          ),
        );
    await db.into(db.transactionItems).insert(
          TransactionItemsCompanion.insert(
            id: const Value('i2'),
            transactionId: 't1',
            productId: 'p2',
            namaSnapshot: 'Croissant',
            qty: const Value(1),
            hargaJual: 15000,
            hargaModal: 2000,
            subtotal: 15000,
          ),
        );

    // Transaksi void tidak membuat Roti dianggap terjual.
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            id: const Value('t2'),
            nomor: 'TRX-2',
            kasirId: 'u1',
            status: const Value('void'),
            subtotal: const Value(10000),
            total: const Value(10000),
            createdAt: Value(DateTime.utc(2026, 12, 23, 4).toIso8601String()),
          ),
        );
    await db.into(db.transactionItems).insert(
          TransactionItemsCompanion.insert(
            id: const Value('i3'),
            transactionId: 't2',
            productId: 'p3',
            namaSnapshot: 'Roti',
            qty: const Value(1),
            hargaJual: 10000,
            hargaModal: 3000,
            subtotal: 10000,
          ),
        );
  });

  tearDown(() => db.close());

  test('top produk memakai hasil topProducts yang sama', () async {
    final report = await service.productReport(from: from, to: to, topLimit: 10);
    final expected = await service.topProducts(from: from, to: to, limit: 10);

    expect(report.topProducts.map((p) => p.productId).toList(), ['p1', 'p2']);
    expect(report.topProducts.map((p) => p.productId).toList(), expected.map((p) => p.productId).toList());
    expect(report.topProducts.first.qty, 2);
    expect(report.productTerjualCount, 2);
  });

  test('dead stock berisi produk aktif yang tidak terjual di periode', () async {
    final report = await service.productReport(from: from, to: to, topLimit: 10);

    expect(report.deadStock.map((p) => p.productId).toList(), ['p3']);
    final roti = report.deadStock.single;
    expect(roti.nama, 'Roti');
    expect(roti.sku, 'R-1');
    expect(roti.stok, 5);
    expect(roti.hargaModal, 3000);
    expect(roti.nilaiStok, 15000);
    expect(report.deadStockCount, 1);
    expect(report.deadStockValue, 15000);
  });

  test('dead stock mengecualikan bahan baku (tipe != bahan)', () async {
    final report = await service.productReport(from: from, to: to, topLimit: 10);
    final ids = report.deadStock.map((p) => p.productId).toList();
    expect(ids, isNot(contains('p4')));
    expect(ids, isNot(contains('p7')));
    expect(ids, isNot(contains('p5')));
    expect(ids, isNot(contains('p6')));
  });
}

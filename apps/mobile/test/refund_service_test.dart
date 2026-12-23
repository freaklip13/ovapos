import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/features/products/data/product_repository.dart';
import 'package:ovapos/features/transactions/data/refund_service.dart';

import 'helpers/db_helper.dart';

void main() {
  late AppDatabase db;
  late RefundService service;
  late ProductRepository products;

  setUp(() async {
    db = createInMemoryDb();
    service = RefundService(db);
    products = ProductRepository(db);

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
          ShiftsCompanion.insert(id: const Value('s1'), kasirId: 'u1'),
        );
    await db.into(db.products).insert(
          ProductsCompanion.insert(id: const Value('p1'), nama: 'Kopi', sku: 'K-1'),
        );
    await db.into(db.products).insert(
          ProductsCompanion.insert(id: const Value('p2'), nama: 'Croissant', sku: 'C-1'),
        );

    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            id: const Value('t1'),
            nomor: 'TRX-20261223-0001',
            kasirId: 'u1',
            shiftId: const Value('s1'),
            status: const Value('paid'),
            subtotal: const Value(58000),
            diskonTransaksi: const Value(5800),
            pajak: const Value(5742),
            pembulatan: const Value(58),
            total: const Value(58000),
            dibayar: const Value(58000),
          ),
        );
    await db.into(db.transactionItems).insert(
          TransactionItemsCompanion.insert(
            id: const Value('i1'),
            transactionId: 't1',
            productId: 'p1',
            namaSnapshot: 'Kopi Susu',
            qty: const Value(2),
            hargaJual: 18000,
            hargaModal: 7000,
            subtotal: 36000,
          ),
        );
    await db.into(db.transactionItems).insert(
          TransactionItemsCompanion.insert(
            id: const Value('i2'),
            transactionId: 't1',
            productId: 'p2',
            namaSnapshot: 'Croissant',
            qty: const Value(1),
            hargaJual: 22000,
            hargaModal: 9000,
            subtotal: 22000,
          ),
        );
  });

  tearDown(() => db.close());

  test('refund Croissant = 21.978 (contoh 07)', () async {
    final refund = await service.refund(
      transactionId: 't1',
      items: const [RefundItemInput(transactionItemId: 'i2', qty: 1, terimaBarang: true)],
      metode: 'qris',
      alasan: 'Pelanggan mengembalikan barang',
      userId: 'u1',
    );

    expect(refund.totalRefund, 21978);
    final tx = await db.select(db.transactions).getSingle();
    expect(tx.status, 'partial_refund');
    expect((await db.select(db.transactionItems).get()).firstWhere((i) => i.id == 'i2').qtyRefund, 1);
  });

  test('refund semua item menjadi status refund', () async {
    final refund = await service.refund(
      transactionId: 't1',
      items: const [
        RefundItemInput(transactionItemId: 'i1', qty: 2, terimaBarang: true),
        RefundItemInput(transactionItemId: 'i2', qty: 1, terimaBarang: true),
      ],
      metode: 'qris',
      alasan: 'Seluruh pesanan dikembalikan',
      userId: 'u1',
    );

    expect(refund.totalRefund, 58000);
    expect((await db.select(db.transactions).getSingle()).status, 'refund');
  });

  test('qty refund melebihi sisa ditolak', () async {
    expect(
      () => service.refund(
        transactionId: 't1',
        items: const [RefundItemInput(transactionItemId: 'i1', qty: 3, terimaBarang: true)],
        metode: 'qris',
        alasan: 'Pelanggan mengembalikan barang',
        userId: 'u1',
      ),
      throwsA(isA<RefundException>()),
    );
  });

  test('refund kedua melebihi sisa ditolak', () async {
    await service.refund(
      transactionId: 't1',
      items: const [RefundItemInput(transactionItemId: 'i1', qty: 1, terimaBarang: true)],
      metode: 'qris',
      alasan: 'Refund sebagian pertama',
      userId: 'u1',
    );

    expect(
      () => service.refund(
        transactionId: 't1',
        items: const [RefundItemInput(transactionItemId: 'i1', qty: 2, terimaBarang: true)],
        metode: 'qris',
        alasan: 'Refund melebihi sisa item',
        userId: 'u1',
      ),
      throwsA(isA<RefundException>()),
    );
  });

  test('refund terima_barang=true mengembalikan stok', () async {
    await products.recordInitialStock('p2', 5);

    await service.refund(
      transactionId: 't1',
      items: const [RefundItemInput(transactionItemId: 'i2', qty: 1, terimaBarang: true)],
      metode: 'qris',
      alasan: 'Barang kembali ke toko',
      userId: 'u1',
    );

    expect(await products.currentStock('p2'), 6);
  });

  test('refund terima_barang=false tidak mengubah stok', () async {
    await products.recordInitialStock('p2', 5);

    await service.refund(
      transactionId: 't1',
      items: const [RefundItemInput(transactionItemId: 'i2', qty: 1, terimaBarang: false)],
      metode: 'qris',
      alasan: 'Barang rusak tidak dikembalikan',
      userId: 'u1',
    );

    expect(await products.currentStock('p2'), 5);
  });

  test('refund tunai membuat cash movement keluar', () async {
    await service.refund(
      transactionId: 't1',
      items: const [RefundItemInput(transactionItemId: 'i2', qty: 1, terimaBarang: false)],
      metode: 'tunai',
      alasan: 'Uang dikembalikan tunai',
      userId: 'u1',
    );

    final cash = await db.select(db.cashMovements).get();
    expect(cash.single.tipe, 'keluar');
    expect(cash.single.jumlah, 21978);
  });

  test('mixed terima_barang ditolak', () async {
    expect(
      () => service.refund(
        transactionId: 't1',
        items: const [
          RefundItemInput(transactionItemId: 'i1', qty: 1, terimaBarang: true),
          RefundItemInput(transactionItemId: 'i2', qty: 1, terimaBarang: false),
        ],
        metode: 'qris',
        alasan: 'Campur barang kembali dan tidak',
        userId: 'u1',
      ),
      throwsA(isA<RefundException>()),
    );
  });
}

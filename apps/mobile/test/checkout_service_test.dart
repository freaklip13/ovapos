import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/features/products/data/product_repository.dart';
import 'package:ovapos/features/sales/data/checkout_service.dart';
import 'package:ovapos/features/sales/state/cart_state.dart';
import 'package:ovapos/features/transactions/data/transaction_number.dart';

import 'helpers/db_helper.dart';

void main() {
  late AppDatabase db;
  late CheckoutService service;

  setUp(() async {
    db = createInMemoryDb();
    service = CheckoutService(db, const TransactionNumberService());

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
  });

  tearDown(() => db.close());

  Future<void> insertProduct(String id, {bool trackStock = true}) async {
    await db.into(db.products).insert(
          ProductsCompanion.insert(
            id: Value(id),
            nama: 'Produk $id',
            sku: 'SKU-$id',
            hargaJual: const Value(18000),
            hargaModal: const Value(7000),
            trackStock: Value(trackStock),
          ),
        );
  }

  CartItem item(String productId, {int qty = 1, bool trackStock = true}) {
    return CartItem(
      productId: productId,
      namaSnapshot: 'Produk $productId',
      skuSnapshot: 'SKU-$productId',
      hargaJual: 18000,
      hargaModal: 7000,
      qty: qty,
      trackStock: trackStock,
    );
  }

  CartState cart(List<CartItem> items, {String tipe = 'retail', String? meja}) {
    return CartState(items: items, tipeOrder: tipe, mejaId: meja);
  }

  test('checkout normal menyimpan transaksi, item, payment, dan mutasi stok', () async {
    await insertProduct('p1');
    await insertProduct('p2');
    await ProductRepository(db).recordInitialStock('p1', 10);
    await ProductRepository(db).recordInitialStock('p2', 10);

    final tx = await service.checkoutTunai(
      cart: cart([item('p1', qty: 2), item('p2')]),
      dibayar: 60000,
      kasirId: 'u1',
      shiftId: 's1',
    );

    expect(tx.status, 'paid');
    expect(tx.total, 54000);
    expect(tx.kembalian, 6000);
    expect(tx.metodeBayar, 'tunai');
    expect((await db.select(db.transactionItems).get()).length, 2);
    expect((await db.select(db.payments).get()).length, 1);
    expect((await db.select(db.stockMovements).get()).length, 4); // 2 awal + 2 penjualan

    final repo = ProductRepository(db);
    expect(await repo.currentStock('p1'), 8);
    expect(await repo.currentStock('p2'), 9);
  });

  test('track_stock=false tidak membuat mutasi stok', () async {
    await insertProduct('p1', trackStock: false);

    await service.checkoutTunai(
      cart: cart([item('p1', trackStock: false)]),
      dibayar: 20000,
      kasirId: 'u1',
      shiftId: 's1',
    );

    expect(await db.select(db.stockMovements).get(), isEmpty);
  });

  test('dibayar kurang dari total ditolak tanpa perubahan DB', () async {
    await insertProduct('p1');

    await expectLater(
      service.checkoutTunai(
        cart: cart([item('p1')]),
        dibayar: 10000,
        kasirId: 'u1',
        shiftId: 's1',
      ),
      throwsA(isA<CheckoutException>()),
    );
    expect(await db.select(db.transactions).get(), isEmpty);
  });

  test('dine_in tanpa meja ditolak', () async {
    await insertProduct('p1');

    await expectLater(
      service.checkoutTunai(
        cart: cart([item('p1')], tipe: 'dine_in'),
        dibayar: 20000,
        kasirId: 'u1',
        shiftId: 's1',
      ),
      throwsA(isA<CheckoutException>()),
    );
    expect(await db.select(db.transactions).get(), isEmpty);
  });

  test('gagal di tengah transaksi → rollback semua', () async {
    await expectLater(
      service.checkoutTunai(
        cart: cart([item('produk-tidak-ada', trackStock: false)]),
        dibayar: 20000,
        kasirId: 'u1',
        shiftId: 's1',
      ),
      throwsA(anything),
    );

    expect(await db.select(db.transactions).get(), isEmpty);
    final counter = await (db.select(db.settings)
          ..where((t) => t.key.equals('transaction.counter_date')))
        .getSingleOrNull();
    expect(counter, equals(null));
  });

  test('subtotal item = harga jual × qty dengan snapshot modal', () async {
    await insertProduct('p1');

    await service.checkoutTunai(
      cart: cart([item('p1', qty: 3)]),
      dibayar: 60000,
      kasirId: 'u1',
      shiftId: 's1',
    );

    final row = await db.select(db.transactionItems).getSingle();
    expect(row.subtotal, 54000);
    expect(row.hargaModal, 7000);
    expect(row.namaSnapshot, 'Produk p1');
  });

  test('nomor transaksi berurutan per hari', () async {
    await insertProduct('p1');

    final tx1 = await service.checkoutTunai(
      cart: cart([item('p1')]),
      dibayar: 20000,
      kasirId: 'u1',
      shiftId: 's1',
    );
    final tx2 = await service.checkoutTunai(
      cart: cart([item('p1')]),
      dibayar: 20000,
      kasirId: 'u1',
      shiftId: 's1',
    );

    expect(tx1.nomor.endsWith('-0001'), isTrue);
    expect(tx2.nomor.endsWith('-0002'), isTrue);
  });

  test('checkout dine_in menandai meja terisi', () async {
    await insertProduct('p1');
    await db.into(db.diningTables).insert(
          DiningTablesCompanion.insert(id: const Value('m1'), nama: 'A1'),
        );

    await service.checkoutTunai(
      cart: cart([item('p1')], tipe: 'dine_in', meja: 'm1'),
      dibayar: 20000,
      kasirId: 'u1',
      shiftId: 's1',
    );

    final table = await db.select(db.diningTables).getSingle();
    expect(table.status, 'terisi');
  });
}

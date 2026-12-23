import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/features/products/data/product_repository.dart';
import 'package:ovapos/features/sales/data/checkout_service.dart';
import 'package:ovapos/features/sales/data/calculation_service.dart';
import 'package:ovapos/features/sales/data/payment_method.dart';
import 'package:ovapos/features/sales/state/cart_state.dart';
import 'package:ovapos/features/transactions/data/transaction_number.dart';
import 'package:ovapos/features/vouchers/data/voucher_repository.dart';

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

  CartItem item(String productId, {int qty = 1, bool trackStock = true, int harga = 18000}) {
    return CartItem(
      productId: productId,
      namaSnapshot: 'Produk $productId',
      skuSnapshot: 'SKU-$productId',
      hargaJual: harga,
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

  test('diskon transaksi tersimpan di header', () async {
    await insertProduct('p1');

    final tx = await service.checkoutTunai(
      cart: CartState(items: [item('p1')], diskonManualPersen: 1000),
      dibayar: 20000,
      kasirId: 'u1',
      shiftId: 's1',
      allowDiscountAboveLimit: true,
    );

    expect(tx.diskonTransaksi, 1800);
    expect(tx.total, 16200);
  });

  test('voucher tersimpan di diskon_detail dan counter bertambah', () async {
    await insertProduct('p1');
    final voucherRepo = VoucherRepository(db);
    await voucherRepo.save(kode: 'HEMAT', nama: 'Hemat', tipe: 'nominal', nilai: 5000);

    final tx = await service.checkoutTunai(
      cart: CartState(items: [item('p1')], voucherKode: 'HEMAT', voucherDiskon: 5000),
      dibayar: 20000,
      kasirId: 'u1',
      shiftId: 's1',
    );

    expect(tx.diskonDetail, contains('voucher'));
    expect((await voucherRepo.getByKode('HEMAT'))?.voucher.terpakai, 1);
  });

  test('pajak exclusive tersimpan di header', () async {
    await insertProduct('p1');

    final tx = await service.checkoutTunai(
      cart: cart([item('p1', qty: 2)]),
      dibayar: 40000,
      kasirId: 'u1',
      shiftId: 's1',
      config: const CalculationConfig(tax: TaxConfig(enabled: true, persen: 1100)),
    );

    expect(tx.pajak, 3960);
    expect(tx.total, 39960);
  });

  test('pajak inclusive diekstrak, total tidak ditambah', () async {
    await insertProduct('p1');

    final tx = await service.checkoutTunai(
      cart: cart([item('p1', harga: 55500)]),
      dibayar: 60000,
      kasirId: 'u1',
      shiftId: 's1',
      config: const CalculationConfig(
        tax: TaxConfig(enabled: true, persen: 1100, tipe: 'inclusive'),
      ),
    );

    expect(tx.pajak, 5500);
    expect(tx.total, 55500);
  });

  test('pembulatan up_100 tersimpan', () async {
    await insertProduct('p1');

    final tx = await service.checkoutTunai(
      cart: cart([item('p1', harga: 57942)]),
      dibayar: 60000,
      kasirId: 'u1',
      shiftId: 's1',
      config: const CalculationConfig(rounding: RoundingConfig(mode: 'up_100')),
    );

    expect(tx.total, 58000);
    expect(tx.pembulatan, 58);
  });

  test('diskon di atas batas kasir diblokir, manager boleh bypass', () async {
    await insertProduct('p1');
    const config = CalculationConfig(discountLimitPersen: 1000);
    final overCart = CartState(items: [item('p1')], diskonManualPersen: 1500);

    await expectLater(
      service.checkoutTunai(
        cart: overCart,
        dibayar: 20000,
        kasirId: 'u1',
        shiftId: 's1',
        config: config,
      ),
      throwsA(isA<CheckoutException>()),
    );

    final tx = await service.checkoutTunai(
      cart: overCart,
      dibayar: 20000,
      kasirId: 'u1',
      shiftId: 's1',
      config: config,
      allowDiscountAboveLimit: true,
    );
    expect(tx.diskonTransaksi, 1800);
  });

  test('split 2 metode: tunai 50.000 + QRIS 2.200', () async {
    await insertProduct('p1');
    final tx = await service.checkout(
      cart: CartState(items: [item('p1', harga: 52200)]),
      payments: const [
        PaymentInput(method: PaymentMethod.tunai, jumlah: 50000),
        PaymentInput(method: PaymentMethod.qris, jumlah: 2200),
      ],
      kasirId: 'u1',
      shiftId: 's1',
    );

    expect(tx.metodeBayar, 'campuran');
    expect(tx.dibayar, 52200);
    expect(tx.kembalian, 0);
    expect((await db.select(db.payments).get()).length, 2);
  });

  test('tunai overpay menghasilkan kembalian', () async {
    await insertProduct('p1');
    final tx = await service.checkout(
      cart: CartState(items: [item('p1', harga: 52200)]),
      payments: const [PaymentInput(method: PaymentMethod.tunai, jumlah: 60000)],
      kasirId: 'u1',
      shiftId: 's1',
    );

    expect(tx.kembalian, 7800);
  });

  test('QRIS pas', () async {
    await insertProduct('p1');
    final tx = await service.checkout(
      cart: CartState(items: [item('p1', harga: 52200)]),
      payments: const [PaymentInput(method: PaymentMethod.qris, jumlah: 52200)],
      kasirId: 'u1',
      shiftId: 's1',
    );

    expect(tx.metodeBayar, 'qris');
    expect(tx.kembalian, 0);
  });

  test('QRIS overpay ditolak', () async {
    await insertProduct('p1');
    await expectLater(
      service.checkout(
        cart: CartState(items: [item('p1', harga: 52200)]),
        payments: const [PaymentInput(method: PaymentMethod.qris, jumlah: 60000)],
        kasirId: 'u1',
        shiftId: 's1',
      ),
      throwsA(isA<CheckoutException>()),
    );
  });

  test('split 3 metode valid', () async {
    await insertProduct('p1');
    final tx = await service.checkout(
      cart: CartState(items: [item('p1', harga: 52200)]),
      payments: const [
        PaymentInput(method: PaymentMethod.tunai, jumlah: 20000),
        PaymentInput(method: PaymentMethod.qris, jumlah: 30000),
        PaymentInput(method: PaymentMethod.kartu, jumlah: 2200),
      ],
      kasirId: 'u1',
      shiftId: 's1',
    );

    expect(tx.metodeBayar, 'campuran');
    expect((await db.select(db.payments).get()).length, 3);
  });

  test('split 4 metode ditolak', () async {
    await insertProduct('p1');
    await expectLater(
      service.checkout(
        cart: CartState(items: [item('p1', harga: 52200)]),
        payments: const [
          PaymentInput(method: PaymentMethod.tunai, jumlah: 10000),
          PaymentInput(method: PaymentMethod.qris, jumlah: 10000),
          PaymentInput(method: PaymentMethod.transfer, jumlah: 10000),
          PaymentInput(method: PaymentMethod.kartu, jumlah: 22200),
        ],
        kasirId: 'u1',
        shiftId: 's1',
      ),
      throwsA(isA<CheckoutException>()),
    );
  });

  test('split 2 non-tunai yang melebihi tagihan ditolak', () async {
    await insertProduct('p1');
    await expectLater(
      service.checkout(
        cart: CartState(items: [item('p1', harga: 52200)]),
        payments: const [
          PaymentInput(method: PaymentMethod.qris, jumlah: 30000),
          PaymentInput(method: PaymentMethod.transfer, jumlah: 30000),
        ],
        kasirId: 'u1',
        shiftId: 's1',
      ),
      throwsA(isA<CheckoutException>()),
    );
  });
}

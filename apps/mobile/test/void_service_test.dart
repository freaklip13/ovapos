import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/features/products/data/product_repository.dart';
import 'package:ovapos/features/sales/data/checkout_service.dart';
import 'package:ovapos/features/sales/data/payment_method.dart';
import 'package:ovapos/features/sales/state/cart_state.dart';
import 'package:ovapos/features/shift/data/shift_repository.dart';
import 'package:ovapos/features/transactions/data/transaction_number.dart';
import 'package:ovapos/features/transactions/data/void_service.dart';
import 'package:ovapos/features/vouchers/data/voucher_repository.dart';

import 'helpers/db_helper.dart';

void main() {
  late AppDatabase db;
  late VoidService service;
  late CheckoutService checkout;
  late ProductRepository products;
  late ShiftRepository shifts;

  setUp(() async {
    db = createInMemoryDb();
    service = VoidService(db);
    checkout = CheckoutService(db, const TransactionNumberService());
    products = ProductRepository(db);
    shifts = ShiftRepository(db);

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
          ProductsCompanion.insert(
            id: const Value('p1'),
            nama: 'Kopi',
            sku: 'K-1',
            hargaJual: const Value(18000),
            hargaModal: const Value(7000),
          ),
        );
    await products.recordInitialStock('p1', 10);
  });

  tearDown(() => db.close());

  CartItem item({int qty = 2}) => CartItem(
        productId: 'p1',
        namaSnapshot: 'Kopi',
        skuSnapshot: 'K-1',
        hargaJual: 18000,
        hargaModal: 7000,
        qty: qty,
        trackStock: true,
      );

  Future<Transaction> sellCash({int qty = 2, int dibayar = 40000}) {
    return checkout.checkoutTunai(
      cart: CartState(items: [item(qty: qty)]),
      dibayar: dibayar,
      kasirId: 'u1',
      shiftId: 's1',
    );
  }

  test('void transaksi paid: status void, stok kembali, audit, kas keluar', () async {
    final tx = await sellCash();
    expect(await products.currentStock('p1'), 8);

    final voided = await service.voidTransaction(
      transactionId: tx.id,
      alasan: 'Salah input pelanggan',
      userId: 'u1',
    );

    expect(voided.status, 'void');
    expect(await products.currentStock('p1'), 10);
    expect((await db.select(db.auditLogs).get()).length, 1);
    final cash = await db.select(db.cashMovements).get();
    expect(cash.length, 1);
    expect(cash.single.jumlah, 40000);
    expect(cash.single.catatan, contains('void_refund'));
  });

  test('alasan kurang dari 10 karakter ditolak', () async {
    final tx = await sellCash();
    expect(
      () => service.voidTransaction(transactionId: tx.id, alasan: 'salah', userId: 'u1'),
      throwsA(isA<VoidException>()),
    );
  });

  test('transaksi yang sudah void tidak bisa di-void lagi', () async {
    final tx = await sellCash();
    await service.voidTransaction(transactionId: tx.id, alasan: 'Salah input pelanggan', userId: 'u1');
    expect(
      () => service.voidTransaction(transactionId: tx.id, alasan: 'Salah input pelanggan', userId: 'u1'),
      throwsA(isA<VoidException>()),
    );
  });

  test('transaksi dari shift tertutup ditolak', () async {
    final tx = await sellCash();
    final sistem = await shifts.computeKasSistem('s1');
    await shifts.closeShift(shiftId: 's1', kasAkhir: sistem, approved: true);

    expect(
      () => service.voidTransaction(transactionId: tx.id, alasan: 'Salah input pelanggan', userId: 'u1'),
      throwsA(isA<VoidException>()),
    );
  });

  test('void non-tunai tidak membuat cash movement', () async {
    final tx = await checkout.checkout(
      cart: CartState(items: [item(qty: 1)]),
      payments: const [PaymentInput(method: PaymentMethod.qris, jumlah: 18000)],
      kasirId: 'u1',
      shiftId: 's1',
    );

    await service.voidTransaction(transactionId: tx.id, alasan: 'Pelanggan batal bayar', userId: 'u1');
    expect(await db.select(db.cashMovements).get(), isEmpty);
  });

  test('void split payment: cash movement hanya porsi tunai', () async {
    final tx = await checkout.checkout(
      cart: CartState(items: [item(qty: 1)]),
      payments: const [
        PaymentInput(method: PaymentMethod.tunai, jumlah: 10000),
        PaymentInput(method: PaymentMethod.qris, jumlah: 8000),
      ],
      kasirId: 'u1',
      shiftId: 's1',
    );

    await service.voidTransaction(transactionId: tx.id, alasan: 'Pesanan dibatalkan', userId: 'u1');
    final cash = await db.select(db.cashMovements).get();
    expect(cash.single.jumlah, 10000);
  });

  test('void mengembalikan kuota voucher', () async {
    final voucherRepo = VoucherRepository(db);
    await voucherRepo.save(kode: 'HEMAT', nama: 'Hemat', tipe: 'nominal', nilai: 5000);

    final tx = await checkout.checkoutTunai(
      cart: CartState(
        items: [item(qty: 1)],
        voucherKode: 'HEMAT',
        voucherDiskon: 5000,
      ),
      dibayar: 20000,
      kasirId: 'u1',
      shiftId: 's1',
    );
    expect((await voucherRepo.getByKode('HEMAT'))?.voucher.terpakai, 1);

    await service.voidTransaction(transactionId: tx.id, alasan: 'Pesanan dibatalkan', userId: 'u1');
    expect((await voucherRepo.getByKode('HEMAT'))?.voucher.terpakai, 0);
  });

  test('void transaksi dine_in membebaskan meja', () async {
    await db.into(db.diningTables).insert(
          DiningTablesCompanion.insert(id: const Value('m1'), nama: 'A1'),
        );
    final tx = await checkout.checkoutTunai(
      cart: CartState(items: [item(qty: 1)], tipeOrder: 'dine_in', mejaId: 'm1'),
      dibayar: 20000,
      kasirId: 'u1',
      shiftId: 's1',
    );
    expect((await db.select(db.diningTables).getSingle()).status, 'terisi');

    await service.voidTransaction(transactionId: tx.id, alasan: 'Pesanan dibatalkan', userId: 'u1');
    expect((await db.select(db.diningTables).getSingle()).status, 'kosong');
  });
}

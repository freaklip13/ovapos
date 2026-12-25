import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/features/products/data/bom_service.dart';
import 'package:ovapos/features/products/data/product_repository.dart';
import 'package:ovapos/features/sales/data/checkout_service.dart';
import 'package:ovapos/features/sales/data/payment_method.dart';
import 'package:ovapos/features/sales/state/cart_state.dart';
import 'package:ovapos/features/transactions/data/refund_service.dart';
import 'package:ovapos/features/transactions/data/transaction_number.dart';
import 'package:ovapos/features/transactions/data/void_service.dart';

import 'helpers/db_helper.dart';

void main() {
  late AppDatabase db;
  late BomService bom;
  late ProductRepository products;
  late CheckoutService checkout;

  setUp(() async {
    db = createInMemoryDb();
    bom = BomService(db);
    products = ProductRepository(db);
    checkout = CheckoutService(db, const TransactionNumberService());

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

    // Produk jadi: Kopi Susu
    await db.into(db.products).insert(
          ProductsCompanion.insert(
            id: const Value('kopi'),
            nama: 'Kopi Susu',
            sku: 'KS-1',
            tipe: const Value('fnb'),
            hargaJual: const Value(18000),
            hargaModal: const Value(5000),
          ),
        );
    // Bahan baku: Susu (ml)
    await db.into(db.products).insert(
          ProductsCompanion.insert(
            id: const Value('susu'),
            nama: 'Susu',
            sku: 'BH-SUSU',
            tipe: const Value('bahan'),
            satuan: const Value('ml'),
            hargaModal: const Value(20),
            isBahanBaku: const Value(true),
          ),
        );
    // Bahan baku: Gula (gram)
    await db.into(db.products).insert(
          ProductsCompanion.insert(
            id: const Value('gula'),
            nama: 'Gula',
            sku: 'BH-GULA',
            tipe: const Value('bahan'),
            satuan: const Value('gram'),
            hargaModal: const Value(10),
            isBahanBaku: const Value(true),
          ),
        );
    await db.into(db.products).insert(
          ProductsCompanion.insert(
            id: const Value('roti'),
            nama: 'Roti',
            sku: 'RT-1',
            hargaJual: const Value(10000),
            hargaModal: const Value(4000),
          ),
        );
    await products.recordInitialStock('susu', 1000);
    await products.recordInitialStock('gula', 500);
  });

  tearDown(() => db.close());

  Future<void> resepKopi({int susuQty = 150, int gulaQty = 10}) {
    return bom.replaceRecipes('kopi', [
      RecipeInput(bahanId: 'susu', qty: susuQty),
      RecipeInput(bahanId: 'gula', qty: gulaQty),
    ]);
  }

  CartItem itemKopi({int qty = 1}) => CartItem(
        productId: 'kopi',
        namaSnapshot: 'Kopi Susu',
        skuSnapshot: 'KS-1',
        hargaJual: 18000,
        hargaModal: 5000,
        qty: qty,
      );

  Future<Transaction> sellKopi({int qty = 1, bool allowInsufficientBahan = false}) {
    final total = 18000 * qty;
    return checkout.checkout(
      cart: CartState(items: [itemKopi(qty: qty)], tipeOrder: 'retail'),
      payments: [PaymentInput(method: PaymentMethod.tunai, jumlah: total)],
      kasirId: 'u1',
      shiftId: 's1',
      allowInsufficientBahan: allowInsufficientBahan,
    );
  }

  test('replaceRecipes menyimpan baris resep dan menghitung HPP', () async {
    await resepKopi();
    final lines = await bom.getRecipeLines('kopi');
    expect(lines.length, 2);
    expect(lines.firstWhere((l) => l.bahanId == 'susu').qty, 150);
    expect(lines.firstWhere((l) => l.bahanId == 'susu').satuan, 'ml');
    // 150 * 20 + 10 * 10 = 3100
    expect(await bom.recipeHpp('kopi'), 3100);

    // Ganti resep → baris lama terhapus.
    await bom.replaceRecipes('kopi', [const RecipeInput(bahanId: 'susu', qty: 200)]);
    final replaced = await bom.getRecipeLines('kopi');
    expect(replaced.length, 1);
    expect(replaced.single.qty, 200);
  });

  test('replaceRecipes menolak non-bahan, qty <= 0, duplikat', () async {
    await expectLater(
      bom.replaceRecipes('kopi', [const RecipeInput(bahanId: 'susu', qty: 0)]),
      throwsA(isA<BomException>()),
    );
    await expectLater(
      bom.replaceRecipes('kopi', [const RecipeInput(bahanId: 'roti', qty: 5)]),
      throwsA(isA<BomException>()),
    );
    await expectLater(
      bom.replaceRecipes('kopi', [
        const RecipeInput(bahanId: 'susu', qty: 10),
        const RecipeInput(bahanId: 'susu', qty: 20),
      ]),
      throwsA(isA<BomException>()),
    );
  });

  test('bahan baku tidak boleh memiliki resep', () async {
    await expectLater(
      bom.replaceRecipes('susu', [const RecipeInput(bahanId: 'gula', qty: 5)]),
      throwsA(isA<BomException>()),
    );
  });

  test('list(excludeBahan: true) tidak menyertakan bahan baku', () async {
    final semua = await products.list();
    expect(semua.length, 4);
    final dijual = await products.list(excludeBahan: true);
    expect(dijual.map((p) => p.id).toSet(), {'kopi', 'roti'});
  });

  test('checkout memotong stok bahan baku sesuai resep secara atomik', () async {
    await resepKopi();
    final tx = await sellKopi(qty: 2);

    // 1000 - (150*2) = 700 ; 500 - (10*2) = 480
    expect(await products.currentStock('susu'), 700);
    expect(await products.currentStock('gula'), 480);

    final movements = await (db.select(db.stockMovements)
          ..where((m) => m.tipe.equals('bahan_baku_terpakai')))
        .get();
    expect(movements.length, 2);
    final susu = movements.firstWhere((m) => m.productId == 'susu');
    expect(susu.qty, -300);
    expect(susu.qtySebelum, 1000);
    expect(susu.qtySesudah, 700);
    expect(susu.referensiTipe, 'transaction');
    expect(susu.referensiId, tx.id);
  });

  test('checkout ditolak jika bahan kurang (kebijakan tolak default)', () async {
    await resepKopi(susuQty: 600);
    // Qty 2 → butuh 1200 ml, sisa 1000 ml.
    await expectLater(
      sellKopi(qty: 2),
      throwsA(
        isA<CheckoutException>()
            .having((e) => e.code, 'code', 'bahan_insufficient')
            .having((e) => e.message, 'message', contains('Bahan habis: Susu (butuh 1200 ml, sisa 1000 ml)')),
      ),
    );
    expect((await db.select(db.transactions).get()).length, 0);
    expect(await products.currentStock('susu'), 1000);
  });

  test('policy peringatan minta konfirmasi lalu lanjut bila diizinkan', () async {
    await resepKopi(susuQty: 600);
    await db.into(db.settings).insert(
          SettingsCompanion.insert(key: 'bom.insufficient_policy', value: 'peringatan'),
        );

    await expectLater(
      sellKopi(qty: 2),
      throwsA(isA<CheckoutException>().having((e) => e.code, 'code', 'bahan_insufficient_warning')),
    );
    expect((await db.select(db.transactions).get()).length, 0);

    final tx = await sellKopi(qty: 2, allowInsufficientBahan: true);
    expect(tx.status, 'paid');
    expect(await products.currentStock('susu'), -200);
    final audit = await (db.select(db.auditLogs)
          ..where((a) => a.aksi.equals('bom.insufficient_override')))
        .get();
    expect(audit.length, 1);
  });

  test('void mengembalikan stok bahan baku yang terpakai', () async {
    await resepKopi();
    final tx = await sellKopi(qty: 2);
    expect(await products.currentStock('susu'), 700);

    await VoidService(db).voidTransaction(
      transactionId: tx.id,
      alasan: 'Salah input pesanan pelanggan',
      userId: 'u1',
    );

    expect(await products.currentStock('susu'), 1000);
    expect(await products.currentStock('gula'), 500);
    final voidMovements = await (db.select(db.stockMovements)
          ..where((m) => m.tipe.equals('void') & m.referensiId.equals(tx.id)))
        .get();
    expect(voidMovements.map((m) => m.productId).toSet(), {'susu', 'gula', 'kopi'});
    expect(voidMovements.firstWhere((m) => m.productId == 'susu').qty, 300);
  });

  test('refund terima barang mengembalikan bahan proporsional; tidak terima tidak', () async {
    await resepKopi();
    final tx = await sellKopi(qty: 2);
    final txItem = await (db.select(db.transactionItems)
          ..where((t) => t.transactionId.equals(tx.id)))
        .getSingle();

    final refundService = RefundService(db);
    await refundService.refund(
      transactionId: tx.id,
      items: [RefundItemInput(transactionItemId: txItem.id, qty: 1, terimaBarang: true)],
      metode: 'qris',
      alasan: 'Pelanggan mengembalikan minuman',
      userId: 'u1',
    );
    // 700 + 150 = 850 ; 480 + 10 = 490
    expect(await products.currentStock('susu'), 850);
    expect(await products.currentStock('gula'), 490);
    final retur = await (db.select(db.stockMovements)
          ..where((m) => m.tipe.equals('retur_pelanggan') & m.productId.equals('susu')))
        .get();
    expect(retur.single.qty, 150);

    // Sisa 1 item, terima barang = false → bahan tidak dikembalikan.
    await refundService.refund(
      transactionId: tx.id,
      items: [RefundItemInput(transactionItemId: txItem.id, qty: 1, terimaBarang: false)],
      metode: 'qris',
      alasan: 'Produk tumpah tidak dikembalikan',
      userId: 'u1',
    );
    expect(await products.currentStock('susu'), 850);
  });
}

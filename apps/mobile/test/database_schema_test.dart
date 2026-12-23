import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';

import 'helpers/db_helper.dart';

void main() {
  late final db = createInMemoryDb();

  tearDownAll(db.close);

  test('semua 34 tabel ada', () async {
    final rows = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'")
        .get();
    final names = rows.map((r) => r.data['name'] as String).toSet();

    expect(
      names,
      containsAll([
        'users', 'roles', 'permissions',
        'products', 'product_variants', 'categories', 'modifiers',
        'modifier_groups', 'product_modifiers', 'product_combos',
        'combo_items', 'product_recipes', 'tables',
        'customers', 'customer_tiers', 'suppliers',
        'transactions', 'transaction_items', 'transaction_item_modifiers',
        'payments', 'refunds', 'discounts', 'vouchers', 'taxes',
        'stock_movements', 'purchase_orders', 'purchase_order_items',
        'shifts', 'cash_movements',
        'audit_logs', 'settings', 'backups', 'sync_queue', 'print_jobs',
      ]),
    );
    expect(names.length, greaterThanOrEqualTo(34));
  });

  test('PRAGMA foreign_keys aktif', () async {
    final row = await db.customSelect('PRAGMA foreign_keys').getSingle();
    expect(row.data['foreign_keys'], 1);
  });

  test('insert dan baca 5 tabel kunci', () async {
    await db.into(db.settings).insert(SettingsCompanion.insert(key: 'test', value: '1'));

    const categoryId = 'cat-1';
    await db.into(db.categories).insert(
          CategoriesCompanion.insert(id: const Value(categoryId), nama: 'Makanan'),
        );

    const productId = 'prod-1';
    await db.into(db.products).insert(
          ProductsCompanion.insert(
            id: const Value(productId),
            nama: 'Kopi Susu',
            sku: 'KS-001',
            categoryId: const Value(categoryId),
            hargaJual: const Value(18000),
            hargaModal: const Value(7000),
          ),
        );

    const roleId = 'role-1';
    await db.into(db.roles).insert(RolesCompanion.insert(id: const Value(roleId), nama: 'kasir'));

    const userId = 'user-1';
    await db.into(db.users).insert(
          UsersCompanion.insert(
            id: const Value(userId),
            nama: 'Budi',
            username: 'budi',
            pinHash: 'hash',
            roleId: roleId,
          ),
        );

    const transactionId = 'trx-1';
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            id: const Value(transactionId),
            nomor: 'TRX-20261223-0001',
            kasirId: userId,
            subtotal: const Value(18000),
            total: const Value(18000),
          ),
        );

    await db.into(db.transactionItems).insert(
          TransactionItemsCompanion.insert(
            transactionId: transactionId,
            productId: productId,
            namaSnapshot: 'Kopi Susu',
            hargaJual: 18000,
            hargaModal: 7000,
            subtotal: 18000,
          ),
        );

    expect((await db.select(db.settings).getSingle()).value, '1');
    expect((await db.select(db.categories).getSingle()).nama, 'Makanan');
    expect((await db.select(db.products).getSingle()).sku, 'KS-001');
    expect((await db.select(db.transactions).getSingle()).nomor, 'TRX-20261223-0001');
    expect((await db.select(db.transactionItems).getSingle()).qty, 1);
  });

  test('FK menolak transaction_item dengan transaksi tidak ada', () async {
    const productId = 'prod-fk';
    await db.into(db.products).insert(
          ProductsCompanion.insert(id: const Value(productId), nama: 'Teh', sku: 'TH-001'),
        );

    await expectLater(
      db.into(db.transactionItems).insert(
            TransactionItemsCompanion.insert(
              transactionId: 'tidak-ada',
              productId: productId,
              namaSnapshot: 'Teh',
              hargaJual: 5000,
              hargaModal: 2000,
              subtotal: 5000,
            ),
          ),
      throwsA(isA<Exception>()),
    );
  });

  test('barcode unik hanya bila tidak null', () async {
    await db.into(db.products).insert(
          ProductsCompanion.insert(id: const Value('p-null-1'), nama: 'A', sku: 'A-1'),
        );
    await db.into(db.products).insert(
          ProductsCompanion.insert(id: const Value('p-null-2'), nama: 'B', sku: 'B-1'),
        );

    await db.into(db.products).insert(
          ProductsCompanion.insert(
            id: const Value('p-bar-1'),
            nama: 'C',
            sku: 'C-1',
            barcode: const Value('8991234567890'),
          ),
        );

    await expectLater(
      db.into(db.products).insert(
            ProductsCompanion.insert(
              id: const Value('p-bar-2'),
              nama: 'D',
              sku: 'D-1',
              barcode: const Value('8991234567890'),
            ),
          ),
      throwsA(isA<Exception>()),
    );
  });
}

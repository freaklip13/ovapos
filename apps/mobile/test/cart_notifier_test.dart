import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/core/di/providers.dart';
import 'package:ovapos/features/sales/state/cart_notifier.dart';
import 'package:ovapos/features/sales/state/cart_state.dart';

import 'helpers/db_helper.dart';
import 'helpers/test_database_notifier.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    db = createInMemoryDb();
    container = ProviderContainer(overrides: [databaseProvider.overrideWith(() => TestDatabaseNotifier(db))]);
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<Product> insertProduct(String id, {bool trackStock = false, int harga = 18000}) async {
    await db.into(db.products).insert(
          ProductsCompanion.insert(
            id: Value(id),
            nama: 'Produk $id',
            sku: 'SKU-$id',
            hargaJual: Value(harga),
            trackStock: Value(trackStock),
          ),
        );
    return (db.select(db.products)..where((t) => t.id.equals(id))).getSingle();
  }

  test('addProduct menambah 1 item', () async {
    final product = await insertProduct('p1');
    final notifier = container.read(cartProvider.notifier);

    expect(await notifier.addProduct(product), CartAddResult.added);
    expect(container.read(cartProvider).items.length, 1);
  });

  test('addProduct produk sama menaikkan qty', () async {
    final product = await insertProduct('p1');
    final notifier = container.read(cartProvider.notifier);
    await notifier.addProduct(product);
    await notifier.addProduct(product, qty: 2);

    final cart = container.read(cartProvider);
    expect(cart.items.length, 1);
    expect(cart.items.single.qty, 3);
  });

  test('updateQty 0 menghapus item', () async {
    final product = await insertProduct('p1');
    final notifier = container.read(cartProvider.notifier);
    await notifier.addProduct(product);
    notifier.updateQty('p1', 0);

    expect(container.read(cartProvider).isEmpty, isTrue);
  });

  test('clear mereset semua state', () async {
    final product = await insertProduct('p1');
    final notifier = container.read(cartProvider.notifier);
    await notifier.addProduct(product);
    notifier.setMejaId('m1');
    notifier.setTipeOrder('dine_in');
    notifier.clear();

    final cart = container.read(cartProvider);
    expect(cart.isEmpty, isTrue);
    expect(cart.mejaId, equals(null));
    expect(cart.tipeOrder, 'retail');
  });

  test('ganti tipe order dari dine_in mereset meja', () async {
    final notifier = container.read(cartProvider.notifier);
    notifier.setTipeOrder('dine_in');
    notifier.setMejaId('m1');
    notifier.setTipeOrder('take_away');

    expect(container.read(cartProvider).mejaId, equals(null));
  });

  test('subtotal menjumlahkan semua item', () async {
    final p1 = await insertProduct('p1', harga: 10000);
    final p2 = await insertProduct('p2', harga: 5000);
    final notifier = container.read(cartProvider.notifier);
    await notifier.addProduct(p1, qty: 2);
    await notifier.addProduct(p2);

    expect(container.read(cartProvider).subtotal, 25000);
  });

  test('stok 0 ditolak bila allow_negative=false', () async {
    final product = await insertProduct('p1', trackStock: true);
    final notifier = container.read(cartProvider.notifier);

    expect(await notifier.addProduct(product), CartAddResult.outOfStock);
    expect(container.read(cartProvider).isEmpty, isTrue);
  });

  test('stok 0 minta konfirmasi bila allow_negative=true', () async {
    await container.read(settingsRepositoryProvider).set('stock.allow_negative', 'true');
    final product = await insertProduct('p1', trackStock: true);
    final notifier = container.read(cartProvider.notifier);

    expect(await notifier.addProduct(product), CartAddResult.requiresConfirmation);
    expect(await notifier.addProduct(product, force: true), CartAddResult.added);
    expect(container.read(cartProvider).items.length, 1);
  });
}

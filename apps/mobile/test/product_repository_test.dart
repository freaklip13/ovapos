import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/features/products/data/product_repository.dart';

import 'helpers/db_helper.dart';

Future<void> seed(AppDatabase db) async {
  await db.into(db.categories).insert(
        CategoriesCompanion.insert(id: const Value('cat1'), nama: 'Minuman'),
      );
  await db.into(db.categories).insert(
        CategoriesCompanion.insert(id: const Value('cat2'), nama: 'Makanan'),
      );
  await db.into(db.products).insert(
        ProductsCompanion.insert(
          id: const Value('p1'),
          nama: 'Kopi Susu',
          sku: 'KS-1',
          barcode: const Value('bar1'),
          categoryId: const Value('cat1'),
        ),
      );
  await db.into(db.products).insert(
        ProductsCompanion.insert(
          id: const Value('p2'),
          nama: 'Teh Manis',
          sku: 'TH-1',
          barcode: const Value('bar2'),
          categoryId: const Value('cat2'),
        ),
      );
  await db.into(db.products).insert(
        ProductsCompanion.insert(
          id: const Value('p3'),
          nama: 'Kopi Hitam',
          sku: 'KH-1',
          categoryId: const Value('cat1'),
        ),
      );
}

void main() {
  late AppDatabase db;
  late ProductRepository repo;

  setUp(() async {
    db = createInMemoryDb();
    repo = ProductRepository(db);
    await seed(db);
  });

  tearDown(() => db.close());

  test('list mengembalikan semua produk aktif', () async {
    expect((await repo.list()).length, 3);
  });

  test('search mencocokkan nama, sku, atau barcode', () async {
    expect((await repo.list(search: 'kopi')).length, 2);
    expect((await repo.list(search: 'TH-1')).single.id, 'p2');
    expect((await repo.list(search: 'bar1')).single.id, 'p1');
  });

  test('filter categoryId', () async {
    final rows = await repo.list(categoryId: 'cat1');
    expect(rows.map((r) => r.id).toSet(), {'p1', 'p3'});
  });

  test('getByBarcode hanya produk tidak terhapus', () async {
    expect((await repo.getByBarcode('bar1'))?.id, 'p1');
    await repo.softDelete('p1');
    expect(await repo.getByBarcode('bar1'), equals(null));
  });

  test('softDelete menyembunyikan dari list tetapi tetap ada di getById', () async {
    await repo.softDelete('p1');
    expect((await repo.list()).any((r) => r.id == 'p1'), isFalse);
    expect((await repo.getById('p1'))?.deletedAt, isA<String>());
  });

  test('save dengan id sama melakukan update, bukan duplikasi', () async {
    final before = await repo.getById('p2');
    await repo.save(before!.copyWith(nama: 'Teh Manis Baru'));

    final rows = await (db.select(db.products)..where((t) => t.id.equals('p2'))).get();
    expect(rows.length, 1);
    expect(rows.single.nama, 'Teh Manis Baru');
  });

  test('list activeOnly false menyertakan yang soft-deleted', () async {
    await repo.softDelete('p1');
    expect((await repo.list()).length, 2);
    expect((await repo.list(activeOnly: false)).length, 3);
  });

  test('isSkuTaken case-insensitive dan excludeId', () async {
    expect(await repo.isSkuTaken('ks-1'), isTrue);
    expect(await repo.isSkuTaken('KS-1'), isTrue);
    expect(await repo.isSkuTaken('KS-1', excludeId: 'p1'), isFalse);
    expect(await repo.isSkuTaken('TIDAK-ADA'), isFalse);
  });

  test('isBarcodeTaken null/empty false, duplikat true', () async {
    expect(await repo.isBarcodeTaken(null), isFalse);
    expect(await repo.isBarcodeTaken(''), isFalse);
    expect(await repo.isBarcodeTaken('bar1'), isTrue);
    expect(await repo.isBarcodeTaken('BAR1', excludeId: 'p1'), isFalse);
  });

  test('recordInitialStock membuat mutasi dan currentStock menjumlahkannya', () async {
    await repo.recordInitialStock('p1', 12);
    await repo.recordInitialStock('p1', 0);

    expect(await repo.currentStock('p1'), 12);
    final rows = await (db.select(db.stockMovements)..where((t) => t.productId.equals('p1'))).get();
    expect(rows.length, 1);
    expect(rows.single.referensiTipe, 'product_initial');
  });

  test('hasTransactions mendeteksi produk yang pernah terjual', () async {
    expect(await repo.hasTransactions('p1'), isFalse);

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
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(nomor: 'TRX-1', kasirId: 'u1'),
        );
    final tx = await db.select(db.transactions).getSingle();
    await db.into(db.transactionItems).insert(
          TransactionItemsCompanion.insert(
            transactionId: tx.id,
            productId: 'p1',
            namaSnapshot: 'Kopi Susu',
            hargaJual: 18000,
            hargaModal: 7000,
            subtotal: 18000,
          ),
        );

    expect(await repo.hasTransactions('p1'), isTrue);
    expect(await repo.hasTransactions('p2'), isFalse);
  });
}

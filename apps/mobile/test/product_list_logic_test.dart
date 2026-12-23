import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/features/products/data/product_repository.dart';

import 'helpers/db_helper.dart';

void main() {
  late AppDatabase db;
  late ProductRepository repo;

  setUp(() {
    db = createInMemoryDb();
    repo = ProductRepository(db);
  });

  tearDown(() => db.close());

  test('filter noCategory hanya produk tanpa kategori', () async {
    await db.into(db.categories).insert(
          CategoriesCompanion.insert(id: const Value('cat1'), nama: 'Minuman'),
        );
    await db.into(db.products).insert(
          ProductsCompanion.insert(
            id: const Value('p1'),
            nama: 'Kopi',
            sku: 'K-1',
            categoryId: const Value('cat1'),
          ),
        );
    await db.into(db.products).insert(
          ProductsCompanion.insert(id: const Value('p2'), nama: 'Teh', sku: 'T-1'),
        );

    final rows = await repo.list(noCategory: true);
    expect(rows.map((r) => r.id), ['p2']);
  });

  test('stockByProduct menjumlahkan mutasi per produk', () async {
    await db.into(db.products).insert(
          ProductsCompanion.insert(id: const Value('p1'), nama: 'Kopi', sku: 'K-1'),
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
    await db.into(db.stockMovements).insert(
          StockMovementsCompanion.insert(
            productId: 'p1',
            tipe: 'penjualan',
            qty: -3,
            qtySebelum: 10,
            qtySesudah: 7,
          ),
        );

    final stock = await repo.stockByProduct();
    expect(stock['p1'], 7);
  });
}

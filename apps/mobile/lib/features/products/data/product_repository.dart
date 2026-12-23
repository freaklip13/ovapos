import 'package:drift/drift.dart';

import '../../../core/db/database.dart';
import '../../../core/utils/id.dart';

/// Akses master produk. `activeOnly` berarti exclude soft-deleted
/// (`deleted_at IS NULL`); status `is_active` difilter terpisah bila perlu.
class ProductRepository {
  ProductRepository(this._db);

  final AppDatabase _db;

  Future<List<Product>> list({
    bool activeOnly = true,
    String? search,
    String? categoryId,
    bool noCategory = false,
  }) {
    final query = _db.select(_db.products);
    if (activeOnly) {
      query.where((t) => t.deletedAt.isNull());
    }
    final keyword = search?.trim();
    if (keyword != null && keyword.isNotEmpty) {
      final pattern = '%$keyword%';
      query.where((t) => t.nama.like(pattern) | t.sku.like(pattern) | t.barcode.like(pattern));
    }
    if (noCategory) {
      query.where((t) => t.categoryId.isNull());
    } else if (categoryId != null) {
      query.where((t) => t.categoryId.equals(categoryId));
    }
    query.orderBy([(t) => OrderingTerm.asc(t.nama)]);
    return query.get();
  }

  Future<Product?> getById(String id) {
    return (_db.select(_db.products)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<Product?> getByBarcode(String barcode) {
    return (_db.select(_db.products)
          ..where((t) => t.barcode.equals(barcode) & t.deletedAt.isNull()))
        .getSingleOrNull();
  }

  Future<void> save(Product product) async {
    final id = product.id.isEmpty ? newId() : product.id;
    final updated = product.copyWith(
      id: id,
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );
    await _db.into(_db.products).insertOnConflictUpdate(updated.toCompanion(true));
  }

  Future<void> softDelete(String id) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await (_db.update(_db.products)..where((t) => t.id.equals(id))).write(
      ProductsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }

  Future<void> restore(String id) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await (_db.update(_db.products)..where((t) => t.id.equals(id))).write(
      ProductsCompanion(deletedAt: const Value(null), updatedAt: Value(now)),
    );
  }

  /// Saldo stok per produk dari stock_movements (append-only, 02).
  Future<Map<String, int>> stockByProduct() async {
    final sum = _db.stockMovements.qty.sum();
    final query = _db.selectOnly(_db.stockMovements)
      ..addColumns([_db.stockMovements.productId, sum])
      ..groupBy([_db.stockMovements.productId]);
    final rows = await query.get();
    return {
      for (final row in rows) row.read(_db.stockMovements.productId)!: row.read(sum) ?? 0,
    };
  }
}

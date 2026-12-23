import 'package:drift/drift.dart';

import '../../../core/db/database.dart';
import '../../../core/utils/id.dart';

class CategoryRepository {
  CategoryRepository(this._db);

  final AppDatabase _db;

  Future<List<Category>> list({bool activeOnly = true}) {
    final query = _db.select(_db.categories);
    if (activeOnly) {
      query.where((t) => t.deletedAt.isNull());
    }
    query.orderBy([
      (t) => OrderingTerm.asc(t.urutan),
      (t) => OrderingTerm.asc(t.nama),
    ]);
    return query.get();
  }

  Future<Category?> getById(String id) {
    return (_db.select(_db.categories)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<void> save(Category category) async {
    final updated = category.copyWith(updatedAt: DateTime.now().toUtc().toIso8601String());
    await _db.into(_db.categories).insertOnConflictUpdate(updated.toCompanion(true));
  }

  Future<String> create({
    required String nama,
    int urutan = 0,
    String? warnaLabel,
    bool isActive = true,
  }) async {
    final id = newId();
    final now = DateTime.now().toUtc().toIso8601String();
    await _db.into(_db.categories).insert(
          CategoriesCompanion.insert(
            id: Value(id),
            nama: nama,
            urutan: Value(urutan),
            warnaLabel: Value(warnaLabel),
            isActive: Value(isActive),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
    return id;
  }

  Future<void> update(
    String id, {
    required String nama,
    required int urutan,
    String? warnaLabel,
    required bool isActive,
  }) async {
    await (_db.update(_db.categories)..where((t) => t.id.equals(id))).write(
      CategoriesCompanion(
        nama: Value(nama),
        urutan: Value(urutan),
        warnaLabel: Value(warnaLabel),
        isActive: Value(isActive),
        updatedAt: Value(DateTime.now().toUtc().toIso8601String()),
      ),
    );
  }

  Future<void> softDelete(String id) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await (_db.update(_db.categories)..where((t) => t.id.equals(id))).write(
      CategoriesCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }

  Future<void> restore(String id) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await (_db.update(_db.categories)..where((t) => t.id.equals(id))).write(
      CategoriesCompanion(deletedAt: const Value(null), updatedAt: Value(now)),
    );
  }

  Future<bool> isNameTaken(String nama, {String? excludeId}) async {
    final target = nama.trim().toLowerCase();
    final rows = await _db.select(_db.categories).get();
    return rows.any((c) => c.nama.toLowerCase() == target && c.id != excludeId);
  }

  Future<int> productCount(String categoryId) async {
    final count = _db.products.id.count();
    final query = _db.selectOnly(_db.products)
      ..addColumns([count])
      ..where(_db.products.categoryId.equals(categoryId) & _db.products.deletedAt.isNull());
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }
}
